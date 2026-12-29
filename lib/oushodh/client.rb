# frozen_string_literal: true

require "json"
require "uri"

module Oushodh
  # The Oushodh API client.
  #
  # `api_key` defaults to the OUSHODH_API_KEY environment variable. Pass `transport:` to send requests your own
  # way, for example a fake one in tests.
  class Client
    DEFAULT_BASE_URL = "https://api.oushodh.dev"
    DEFAULT_TIMEOUT = 30
    DEFAULT_MAX_RETRIES = 2

    ERRORS = {
      400 => BadRequestError,
      401 => AuthenticationError,
      403 => PermissionDeniedError,
      404 => NotFoundError
    }.freeze

    attr_reader :base_url, :timeout, :max_retries

    def initialize(api_key: nil, base_url: DEFAULT_BASE_URL, timeout: DEFAULT_TIMEOUT,
                   max_retries: DEFAULT_MAX_RETRIES, transport: Transport.new)
      key = api_key || ENV.fetch("OUSHODH_API_KEY", nil)

      if key.nil? || key.empty?
        raise Error, "No API key: pass api_key: or set the OUSHODH_API_KEY environment variable"
      end

      @api_key = key
      @base_url = base_url.chomp("/")
      @timeout = timeout
      @max_retries = max_retries
      @transport = transport
    end

    def inspect
      "#<#{self.class.name} base_url=#{@base_url.inspect}>"
    end

    alias to_s inspect

    def meta
      Meta.new(get_json("/v1/meta"))
    end

    # Short records, or whole ones with `view: "full"` on a paid plan. `expand: "manufacturer"` puts each medicine's
    # whole manufacturer in it, on a paid plan too.
    #
    # `generic:` and `form:` keep the medicines with that generic name or dosage form. `manufacturer:` is a
    # manufacturer's ID. `type:` is a register (`"allopathic"`, `"homoeopathic"`, `"herbal"`, `"ayurvedic"` or
    # `"unani"`, a String or a Symbol). `dgda_listed:` is true for medicines on a DGDA register, false for the rest.
    def list_medicines(limit: nil, cursor: nil, updated_since: nil, q: nil, generic: nil, form: nil,
                       manufacturer: nil, type: nil, dgda_listed: nil, view: nil, expand: nil)
      params = { limit: limit, cursor: cursor, updated_since: format_since(updated_since), q: q,
                 generic: generic, form: form, manufacturer: manufacturer, type: type, dgda_listed: dgda_listed,
                 view: view, expand: expand }

      (full?(view) ? FullPage : Page).new(get_json("/v1/medicines", params))
    end

    # Every medicine, page after page to the end. Without a block it returns an Enumerator that fetches each
    # page only when it is needed.
    def medicines(limit: nil, updated_since: nil, q: nil, generic: nil, form: nil, manufacturer: nil, type: nil,
                  dgda_listed: nil, view: nil, expand: nil, &block)
      unless block_given?
        return enum_for(:medicines, limit: limit, updated_since: updated_since, q: q, generic: generic,
                                    form: form, manufacturer: manufacturer, type: type, dgda_listed: dgda_listed,
                                    view: view, expand: expand)
      end

      cursor = nil

      loop do
        page = list_medicines(limit: limit, cursor: cursor, updated_since: updated_since, q: q, generic: generic,
                              form: form, manufacturer: manufacturer, type: type, dgda_listed: dgda_listed,
                              view: view, expand: expand)

        page.items.each(&block)
        cursor = page.next

        if cursor.nil?
          break
        end
      end
    end

    # `offset:` skips that many matches, to page through them. The filters, `view:` and `expand:` work as in
    # `list_medicines`.
    def search(query, limit: nil, offset: nil, form: nil, manufacturer: nil, type: nil, dgda_listed: nil, view: nil,
               expand: nil)
      params = { q: query, limit: limit, offset: offset, form: form, manufacturer: manufacturer, type: type,
                 dgda_listed: dgda_listed, view: view, expand: expand }

      (full?(view) ? FullSearchResult : SearchResult).new(get_json("/v1/medicines/search", params))
    end

    # Exact GTIN lookup. The API validates the check digit and returns reviewed package matches only, as whole
    # records.
    def search_by_barcode(code, limit: nil, offset: nil, expand: nil)
      params = { code: code, limit: limit, offset: offset, expand: expand }

      FullSearchResult.new(get_json("/v1/medicines/barcode", params))
    end

    # `expand:` works as in `list_medicines`.
    def get_medicine(ref, expand: nil)
      MedicineDetail.new(get_json("/v1/medicines/#{escape(ref)}", { expand: expand }))
    end

    # Up to 10 medicines by ID, old ID or UUID in one call. Each ref counts as one request against your minute
    # and month limits. The items come back in the order of `refs`, each with a `medicine` or an `error`.
    # `expand:` works as in `list_medicines`.
    def lookup_medicines(refs, expand: nil)
      LookupResult.new(get_json("/v1/medicines/lookup", { expand: expand }, body: JSON.generate({ refs: refs })))
    end

    # Short records, or whole ones with `view: "full"` on a paid plan.
    def list_manufacturers(limit: nil, cursor: nil, updated_since: nil, view: nil)
      params = { limit: limit, cursor: cursor, updated_since: format_since(updated_since), view: view }

      (full?(view) ? FullManufacturerPage : ManufacturerPage).new(get_json("/v1/manufacturers", params))
    end

    # Every manufacturer, page after page to the end. Without a block it returns an Enumerator that fetches
    # each page only when it is needed.
    def manufacturers(limit: nil, updated_since: nil, view: nil, &block)
      unless block_given?
        return enum_for(:manufacturers, limit: limit, updated_since: updated_since, view: view)
      end

      cursor = nil

      loop do
        page = list_manufacturers(limit: limit, cursor: cursor, updated_since: updated_since, view: view)

        page.items.each(&block)
        cursor = page.next

        if cursor.nil?
          break
        end
      end
    end

    def get_manufacturer(id)
      Manufacturer.new(get_json("/v1/manufacturers/#{escape(id)}"))
    end

    # The address of a picture, as `product_image` gives it. It needs no key.
    def image_url(file)
      "#{@base_url}/v1/images/#{escape(file)}"
    end

    # The picture's bytes, as a binary String. It sends no key.
    def get_image(file)
      request("/v1/images/#{escape(file)}", {}, auth: false).body
    end

    private

    def full?(view)
      view.to_s == "full"
    end

    def get_json(path, params = {}, body: nil)
      JSON.parse(request(path, params, auth: true, body: body).body)
    end

    def request(path, params, auth:, body: nil)
      uri = URI("#{@base_url}#{path}")
      query = params.compact

      unless query.empty?
        uri.query = URI.encode_www_form(query)
      end

      attempt = 0

      loop do
        error = nil

        begin
          response = send_once(uri, auth, body)
        rescue ConnectionError => e
          error = e
        else
          if response.status.between?(200, 299)
            return response
          end

          error = api_error(response)
        end

        delay = Retry.delay(error, attempt, @max_retries)

        if delay.nil?
          raise error
        end

        sleep(delay)
        attempt += 1
      end
    end

    def send_once(uri, auth, body)
      if body.nil?
        return @transport.get(uri, headers: headers(auth), timeout: @timeout)
      end

      @transport.post(uri, headers: headers(auth).merge("Content-Type" => "application/json"), body: body,
                           timeout: @timeout)
    end

    def headers(auth)
      headers = { "User-Agent" => "oushodh-ruby/#{VERSION}" }

      if auth
        headers["Authorization"] = "Bearer #{@api_key}"
        headers["Accept"] = "application/json"
      end

      headers
    end

    def api_error(response)
      status = response.status
      code, message = error_detail(response.body)
      message ||= "HTTP #{status}"

      if status == 429
        return RateLimitError.new(message, status: status, code: code, retry_after: retry_after(response))
      end

      kind = ERRORS.fetch(status) { status >= 500 ? InternalServerError : Error }

      kind.new(message, status: status, code: code)
    end

    def error_detail(body)
      detail = JSON.parse(body)["error"]

      unless detail.is_a?(Hash)
        return [nil, nil]
      end

      code = detail["code"].is_a?(String) ? detail["code"] : nil
      message = detail["message"].is_a?(String) ? detail["message"] : nil

      [code, message]
    rescue JSON::ParserError, TypeError, NoMethodError
      [nil, nil]
    end

    def retry_after(response)
      Float(response.headers["retry-after"], exception: false)
    end

    def format_since(value)
      if value.nil? || value.is_a?(String)
        return value
      end

      value.to_time.getutc.strftime("%Y-%m-%dT%H:%M:%SZ")
    end

    def escape(part)
      part.to_s.b.gsub(/[^A-Za-z0-9\-._~]/n) { |char| format("%%%02X", char.ord) }
    end
  end
end
