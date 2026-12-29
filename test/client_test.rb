# frozen_string_literal: true

require_relative "test_helper"

class ClientTest < Minitest::Test
  KEY = "oush_test_123"

  MANUFACTURER = {
    "id" => 7,
    "name" => "Beximco Pharmaceuticals PLC.",
    "names" => [{ "name" => "Beximco Pharma", "role" => "division" }],
    "dgda_listed" => true,
    "address" => nil,
    "licence" => "123",
    "licence_bio" => nil,
    "licence_non_bio" => nil,
    "licence_valid_until" => nil,
    "dgda_status" => nil,
    "medicine_type" => "allopathic",
    "website" => "https://www.example.com",
    "about" => { "paragraphs" => ["One."], "reviewed" => false },
    "medicines" => 120,
    "updated_at" => "2026-11-09T15:27:34Z"
  }.freeze

  MEDICINE = {
    "id" => "MED-012933",
    "uuid" => "01a1ba6f-f4d6-7143-ac84-9376f520eef8",
    "brand" => "Napa",
    "display_brand" => "Napa",
    "category" => nil,
    "product_name" => "Napa 500 mg Tablet",
    "product_image" => nil,
    "images" => [],
    "unit" => "Strip",
    "size" => "10 Tablets",
    "price" => 12.0,
    "price_per" => "strip",
    "price_source" => "dgda_price",
    "unit_prices" => [{ "size" => "15 gm in Tube Pack", "price" => 110.0 }],
    "prices" => {
      "currency" => "BDT",
      "unit" => { "amount" => 1.2, "source" => "dgda_price" },
      "sizes" => [],
      "strip" => { "amount" => 12.0, "units" => 10, "source" => "dgda_price" },
      "packs" => [{ "amount" => 360.0, "units" => 300, "label" => "300's pack", "source" => "dgda_price" }]
    },
    "description_en" => nil,
    "description_bn" => nil,
    "dosage_form" => "Tablet",
    "strength" => "500 mg",
    "generic_name" => "Paracetamol",
    "manufacturer" => MANUFACTURER,
    "last_updated" => "2026-11-09T15:27:34Z",
    "dgda_listed" => true,
    "medicine_type" => "allopathic",
    "field_added_later" => "kept"
  }.freeze

  def setup
    @api = FakeAPI.new
    @slept = []
  end

  def teardown
    @api.stop
  end

  def client(**)
    client = Oushodh::Client.new(api_key: KEY, base_url: @api.url, **)
    slept = @slept

    client.define_singleton_method(:sleep) { |seconds| slept << seconds }

    client
  end

  def error_body(code, message = "Something")
    { "error" => { "code" => code, "message" => message } }
  end

  def test_meta_sends_the_key_and_user_agent
    @api.reply(200, { "client" => "acme", "id_profile" => "default", "medicines" => 58_937, "last_import" => nil })

    meta = client.meta
    request = @api.requests.first

    assert_equal "/v1/meta", request.path
    assert_equal ["Bearer #{KEY}"], request.headers["authorization"]
    assert_equal ["oushodh-ruby/#{Oushodh::VERSION}"], request.headers["user-agent"]
    assert_equal ["application/json"], request.headers["accept"]
    assert_equal "acme", meta.client
    assert_equal 58_937, meta.medicines
    assert_nil meta.last_import
  end

  def test_list_medicines_sends_every_parameter
    @api.reply(200, { "items" => [MEDICINE], "next" => "abc", "total" => 1 })

    since = Time.new(2026, 11, 8, 15, 30, 0.75, "+06:00")
    page = client.list_medicines(limit: 500, cursor: "c1", updated_since: since, q: "napa 500")
    request = @api.requests.first

    assert_equal "/v1/medicines", request.path
    assert_equal({ "limit" => "500", "cursor" => "c1", "updated_since" => "2026-11-08T09:30:00Z", "q" => "napa 500" },
                 request.query)
    assert_equal "abc", page.next
    assert_equal 1, page.total
  end

  def test_list_medicines_sends_no_empty_parameters
    @api.reply(200, { "items" => [], "next" => nil, "total" => 0 })

    client.list_medicines(updated_since: "2026-11-08T09:30:00Z")

    assert_equal({ "updated_since" => "2026-11-08T09:30:00Z" }, @api.requests.first.query)
  end

  def test_list_medicines_sends_the_filters_only_when_set
    @api.reply(200, { "items" => [], "next" => nil, "total" => 0 })
    @api.reply(200, { "items" => [], "next" => nil, "total" => 0 })

    client.list_medicines(generic: "Paracetamol", form: "Tablet", manufacturer: 7)
    client.list_medicines(limit: 5)

    assert_equal({ "generic" => "Paracetamol", "form" => "Tablet", "manufacturer" => "7" }, @api.requests[0].query)
    assert_equal({ "limit" => "5" }, @api.requests[1].query)
  end

  def test_medicines_passes_the_filters_on_every_page
    @api.reply(200, { "items" => [MEDICINE], "next" => "c2", "total" => 2 })
    @api.reply(200, { "items" => [MEDICINE], "next" => nil, "total" => 2 })

    client.medicines(generic: "Paracetamol", manufacturer: 7).to_a

    assert_equal(%w[Paracetamol Paracetamol], @api.requests.map { |request| request.query["generic"] })
    assert_equal(%w[7 7], @api.requests.map { |request| request.query["manufacturer"] })
  end

  def test_medicine_manufacturer_is_the_object
    @api.reply(200, { "items" => [MEDICINE], "next" => nil, "total" => 1 })

    manufacturer = client.list_medicines.items.first.manufacturer

    assert_instance_of Oushodh::Manufacturer, manufacturer
    assert_equal 7, manufacturer.id
    assert_equal "Beximco Pharmaceuticals PLC.", manufacturer.name
    assert_equal "Beximco Pharma", manufacturer.names.first.name
    assert_equal ["One."], manufacturer.about.paragraphs
  end

  def test_medicine_manufacturer_can_be_null
    @api.reply(200, { "items" => [MEDICINE.merge("manufacturer" => nil)], "next" => nil, "total" => 1 })

    assert_nil client.list_medicines.items.first.manufacturer
  end

  def test_lookup_medicines_posts_the_refs
    @api.reply(200, { "items" => [
                 { "ref" => "MED-012933", "medicine" => MEDICINE },
                 { "ref" => "MED-0", "medicine" => nil, "error" => { "code" => "not_found", "message" => "No" } }
               ] })

    result = client.lookup_medicines(%w[MED-012933 MED-0])
    request = @api.requests.first

    assert_equal "POST", request.verb
    assert_equal "/v1/medicines/lookup", request.path
    assert_equal({ "refs" => %w[MED-012933 MED-0] }, JSON.parse(request.body))
    assert_equal ["application/json"], request.headers["content-type"]
    assert_equal ["Bearer #{KEY}"], request.headers["authorization"]
    assert_equal "Napa 500 mg Tablet", result.items[0].medicine.product_name
    assert_nil result.items[0].error
    assert_nil result.items[1].medicine
    assert_equal "not_found", result.items[1].error.code
    assert_equal "MED-0", result.items[1].ref
  end

  def test_lookup_medicines_retries_like_a_get
    @api.reply(500, error_body("internal"))
    @api.reply(200, { "items" => [] })

    client.lookup_medicines(["MED-1"])

    assert_equal %w[POST POST], @api.requests.map(&:verb)
    assert_equal 1, @slept.size
  end

  def test_list_manufacturers
    @api.reply(200, { "items" => [MANUFACTURER], "next" => "c2", "total" => 2 })

    page = client.list_manufacturers(limit: 1, cursor: "c1", updated_since: "2026-11-08T09:30:00Z",
                                     view: "full")
    manufacturer = page.items.first

    assert_equal "/v1/manufacturers", @api.requests.first.path
    assert_equal({ "limit" => "1", "cursor" => "c1", "updated_since" => "2026-11-08T09:30:00Z",
                   "view" => "full" },
                 @api.requests.first.query)
    assert_equal "c2", page.next
    assert_equal 2, page.total
    assert_equal 7, manufacturer.id
    assert_equal "division", manufacturer.names.first.role
    assert_equal ["One."], manufacturer.about.paragraphs
    refute manufacturer.about.reviewed
    assert_nil manufacturer.address
  end

  def test_manufacturers_pages_to_the_end
    @api.reply(200, { "items" => [MANUFACTURER], "next" => "c2", "total" => 2 })
    @api.reply(200, { "items" => [MANUFACTURER], "next" => nil, "total" => 2 })

    assert_equal 2, client.manufacturers(limit: 1).to_a.size
    assert_equal "c2", @api.requests[1].query["cursor"]
  end

  def test_get_manufacturer
    @api.reply(200, MANUFACTURER.merge("about" => nil))

    manufacturer = client.get_manufacturer(7)

    assert_equal "/v1/manufacturers/7", @api.requests.first.path
    assert_equal "Beximco Pharmaceuticals PLC.", manufacturer.name
    assert_nil manufacturer.about
  end

  def test_get_manufacturer_not_found
    @api.reply(404, error_body("not_found"))

    assert_raises(Oushodh::NotFoundError) { client.get_manufacturer(999) }
  end

  def test_models_read_fields_and_keep_unknown_ones
    @api.reply(200, { "items" => [MEDICINE], "next" => nil, "total" => 1 })

    medicine = client.list_medicines(view: "full").items.first

    assert_instance_of Oushodh::Medicine, medicine
    assert_equal "Napa 500 mg Tablet", medicine.product_name
    assert_equal "allopathic", medicine.medicine_type
    assert medicine.dgda_listed
    assert_in_delta 1.2, medicine.prices.unit.amount
    assert_equal 10, medicine.prices.strip.units
    assert_equal "300's pack", medicine.prices.packs.first.label
    assert_empty medicine.prices.sizes
    assert_equal "15 gm in Tube Pack", medicine.unit_prices.first.size
    assert_equal "kept", medicine["field_added_later"]
    assert_equal "kept", medicine.to_h["field_added_later"]
    assert_equal "BDT", medicine.dig(:prices, "currency")
  end

  def test_medicines_pages_to_the_end
    @api.reply(200, { "items" => [MEDICINE, MEDICINE], "next" => "page2", "total" => 3 })
    @api.reply(200, { "items" => [MEDICINE], "next" => nil, "total" => 3 })

    medicines = client.medicines(limit: 2, q: "napa").to_a

    assert_equal 3, medicines.length
    assert_equal({ "limit" => "2", "q" => "napa" }, @api.requests[0].query)
    assert_equal({ "limit" => "2", "q" => "napa", "cursor" => "page2" }, @api.requests[1].query)
  end

  def test_medicines_fetches_a_page_only_when_needed
    @api.reply(200, { "items" => [MEDICINE, MEDICINE], "next" => "page2", "total" => 4 })

    medicines = client.medicines

    assert_instance_of Enumerator, medicines
    assert_empty @api.requests
    assert_equal 2, medicines.first(2).length
    assert_equal 1, @api.requests.length
  end

  def test_medicines_takes_a_block
    @api.reply(200, { "items" => [MEDICINE], "next" => nil, "total" => 1 })

    ids = []

    client.medicines { |medicine| ids << medicine.id }

    assert_equal ["MED-012933"], ids
  end

  def test_search
    @api.reply(200, { "items" => [MEDICINE], "total" => 42 })

    result = client.search("napa", limit: 5)
    request = @api.requests.first

    assert_equal "/v1/medicines/search", request.path
    assert_equal({ "q" => "napa", "limit" => "5" }, request.query)
    assert_equal 42, result.total
    assert_equal "Napa", result.items.first.brand
  end

  def test_search_sends_offset_and_filters_only_when_set
    2.times { @api.reply(200, { "items" => [], "total" => 0 }) }

    client.search("napa", limit: 10, offset: 20, form: "Tablet", manufacturer: 42, type: :allopathic,
                          dgda_listed: false)
    client.search("napa")

    assert_equal(
      { "q" => "napa", "limit" => "10", "offset" => "20", "form" => "Tablet", "manufacturer" => "42",
        "type" => "allopathic", "dgda_listed" => "false" },
      @api.requests[0].query
    )
    assert_equal({ "q" => "napa" }, @api.requests[1].query)
  end

  def test_list_medicines_sends_type_and_dgda_listed
    2.times { @api.reply(200, { "items" => [], "next" => nil, "total" => 0 }) }

    client.list_medicines(type: "herbal", dgda_listed: true)
    client.medicines(type: "unani", dgda_listed: false).to_a

    assert_equal({ "type" => "herbal", "dgda_listed" => "true" }, @api.requests[0].query)
    assert_equal({ "type" => "unani", "dgda_listed" => "false" }, @api.requests[1].query)
  end

  def test_display_brand_is_present_null_or_absent
    absent = MEDICINE.except("display_brand")
    items = [MEDICINE.merge("display_brand" => "Napa Extra"), MEDICINE.merge("display_brand" => nil), absent]
    @api.reply(200, { "items" => items, "total" => 3 })

    found = client.search("napa", view: :full).items

    assert_equal "Napa Extra", found[0].display_brand
    assert_nil found[1].display_brand
    assert_nil found[2].display_brand
  end

  CARD = {
    "id" => "MED-012933",
    "uuid" => "01a1ba6f-f4d6-7143-ac84-9376f520eef8",
    "product_name" => "Napa 500 mg Tablet",
    "brand" => "Napa",
    "strength" => "500 mg",
    "dosage_form" => "Tablet",
    "generic_name" => "Paracetamol",
    "manufacturer" => { "id" => 7, "name" => "Beximco Pharmaceuticals PLC." },
    "price" => 1.2,
    "price_per" => "unit",
    "product_image" => nil,
    "last_updated" => "2026-11-09T15:27:34Z"
  }.freeze

  def test_lists_and_search_give_cards
    2.times { @api.reply(200, { "items" => [CARD, MEDICINE], "next" => nil, "total" => 2 }) }

    listed = client.medicines.to_a
    found = client.search("napa").items.first

    assert_equal [Oushodh::MedicineCard], listed.map(&:class).uniq
    CARD.except("manufacturer", "product_image").each { |key, value| assert_equal value, found.public_send(key) }

    assert_nil found.product_image
    assert_equal 7, found.manufacturer.id
    assert_nil found.manufacturer.dgda_listed
    assert_nil found.manufacturer.medicines
    assert_nil found.manufacturer.names
    assert_empty @api.requests.first.query
  end

  def test_manufacturer_lists_give_cards
    card = MANUFACTURER.slice("id", "name", "medicine_type", "medicines", "updated_at")
    @api.reply(200, { "items" => [card, MANUFACTURER], "next" => nil, "total" => 2 })

    manufacturers = client.manufacturers.to_a

    assert_equal [Oushodh::ManufacturerCard], manufacturers.map(&:class).uniq
    assert_equal [120, 120], manufacturers.map(&:medicines)
  end

  def test_view_full_gives_whole_records
    2.times { @api.reply(200, { "items" => [MEDICINE], "next" => nil, "total" => 1 }) }
    @api.reply(200, { "items" => [MANUFACTURER], "next" => nil, "total" => 1 })

    medicine = client.medicines(view: "full", expand: "manufacturer").first

    assert_equal "BDT", medicine.prices.currency
    assert_instance_of Oushodh::Medicine, client.search("napa", view: :full, expand: "manufacturer").items.first
    assert_equal "123", client.manufacturers(view: "full").first.licence
    assert_equal({ "view" => "full", "expand" => "manufacturer" }, @api.requests[0].query)
    assert_equal({ "q" => "napa", "view" => "full", "expand" => "manufacturer" }, @api.requests[1].query)
    assert_equal({ "view" => "full" }, @api.requests[2].query)
  end

  def test_get_and_lookup_send_expand
    @api.reply(200, MEDICINE)
    @api.reply(200, { "items" => [] })

    client.get_medicine("MED-012933", expand: "manufacturer")
    client.lookup_medicines(["MED-012933"], expand: "manufacturer")

    assert_equal({ "expand" => "manufacturer" }, @api.requests[0].query)
    assert_equal "/v1/medicines/lookup", @api.requests[1].path
    assert_equal "expand=manufacturer", @api.requests[1].query_string
    assert_equal '{"refs":["MED-012933"]}', @api.requests[1].body
  end

  def test_search_by_barcode
    @api.reply(200, { "items" => [MEDICINE], "total" => 1 })

    result = client.search_by_barcode("036000291452", limit: 5, offset: 10, expand: "manufacturer")
    request = @api.requests.first

    assert_equal "/v1/medicines/barcode", request.path
    assert_equal(
      { "code" => "036000291452", "limit" => "5", "offset" => "10", "expand" => "manufacturer" },
      request.query
    )
    assert_equal 1, result.total
  end

  def test_get_medicine_escapes_the_ref_and_reads_the_monograph
    monograph = { "source" => "example_source", "indications" => "Fever", "composition" => nil }

    @api.reply(200, MEDICINE.merge("monograph" => monograph))

    detail = client.get_medicine("MED 1/2")

    assert_equal "/v1/medicines/MED%201%2F2", @api.requests.first.path
    assert_instance_of Oushodh::MedicineDetail, detail
    assert_equal "Fever", detail.monograph.indications
    assert_nil detail.monograph.composition
  end

  def test_get_medicine_with_no_monograph
    @api.reply(200, MEDICINE.merge("monograph" => nil))

    assert_nil client.get_medicine("MED-012933").monograph
  end

  def test_images_need_no_key
    jpeg = "\xFF\xD8\xFF\xE0".b
    file = "#{"a" * 64}.jpg"

    @api.reply(200, jpeg, headers: { "Content-Type" => "image/jpeg" })

    body = client.get_image(file)
    request = @api.requests.first

    assert_equal jpeg, body.b
    assert_equal "/v1/images/#{file}", request.path
    assert_empty request.headers.fetch("authorization", [])
    assert_equal "#{@api.url}/v1/images/#{file}", client.image_url(file)
    assert_equal "#{@api.url}/v1/images/a%2Fb.jpg", client.image_url("a/b.jpg")
  end

  def test_each_error_family
    families = {
      400 => [Oushodh::BadRequestError, "bad_request"],
      401 => [Oushodh::AuthenticationError, "unauthorized"],
      403 => [Oushodh::PermissionDeniedError, "plan_required"],
      404 => [Oushodh::NotFoundError, "not_found"],
      429 => [Oushodh::RateLimitError, "quota_exceeded"],
      500 => [Oushodh::InternalServerError, "internal"],
      413 => [Oushodh::Error, "body_too_large"]
    }

    families.each do |status, (kind, code)|
      @api.reply(status, error_body(code, "Message #{status}"))

      error = assert_raises(kind) { client(max_retries: 0).meta }

      assert_kind_of Oushodh::Error, error
      assert_equal status, error.status
      assert_equal code, error.code
      assert_equal "Message #{status}", error.message
    end
  end

  def test_rate_limited_waits_for_retry_after
    @api.reply(429, error_body("rate_limited"), headers: { "Retry-After" => "3" })
    @api.reply(200, { "client" => "acme", "id_profile" => "default", "medicines" => 1, "last_import" => nil })

    assert_equal "acme", client.meta.client
    assert_equal [3.0], @slept
    assert_equal 2, @api.requests.length
  end

  def test_quota_exceeded_is_raised_at_once
    @api.reply(429, error_body("quota_exceeded"), headers: { "Retry-After" => "86400" })

    error = assert_raises(Oushodh::RateLimitError) { client.meta }

    assert_equal "quota_exceeded", error.code
    assert_in_delta 86_400.0, error.retry_after
    assert_empty @slept
    assert_equal 1, @api.requests.length
  end

  def test_daily_codes_are_raised_at_once
    %w[daily_page_limit sweep_paused daily_limit].each do |code|
      @api.reply(429, error_body(code), headers: { "Retry-After" => "40000" })

      error = assert_raises(Oushodh::RateLimitError) { client.meta }

      assert_equal code, error.code
      assert_in_delta 40_000.0, error.retry_after
    end

    assert_empty @slept
    assert_equal 3, @api.requests.length
  end

  def test_server_error_is_retried_then_succeeds
    @api.reply(503, error_body("internal"))
    @api.reply(200, { "items" => [], "total" => 0 })

    assert_equal 0, client.search("napa").total
    assert_equal 1, @slept.length
    assert_operator @slept.first, :<=, 0.5
    assert_equal 2, @api.requests.length
  end

  def test_retries_stop_at_max_retries
    3.times { @api.reply(500, error_body("internal")) }

    assert_raises(Oushodh::InternalServerError) { client(max_retries: 2).meta }
    assert_equal 3, @api.requests.length
  end

  def test_not_found_is_not_retried
    @api.reply(404, error_body("not_found"))

    assert_raises(Oushodh::NotFoundError) { client.get_medicine("MED-999999") }
    assert_equal 1, @api.requests.length
    assert_empty @slept
  end

  def test_an_error_body_that_is_not_json
    @api.reply(418, "<html>teapot</html>")

    error = assert_raises(Oushodh::Error) { client.meta }

    assert_instance_of Oushodh::Error, error
    assert_equal 418, error.status
    assert_nil error.code
    assert_equal "HTTP 418", error.message
  end

  def test_network_error
    port = TCPServer.open("127.0.0.1", 0) { |server| server.addr[1] }
    client = Oushodh::Client.new(api_key: KEY, base_url: "http://127.0.0.1:#{port}", max_retries: 0)

    error = assert_raises(Oushodh::ConnectionError) { client.meta }

    assert_nil error.status
    assert_nil error.code
  end

  def test_timeout
    @api.reply(200, { "client" => "acme" }, wait: 1)

    assert_raises(Oushodh::TimeoutError) { client(timeout: 0.2, max_retries: 0).meta }
  end

  def test_the_key_never_appears_in_errors
    @api.reply(401, error_body("unauthorized", "A valid API key is required"))

    client = client(max_retries: 0)
    error = assert_raises(Oushodh::AuthenticationError) { client.meta }
    port = TCPServer.open("127.0.0.1", 0) { |server| server.addr[1] }
    offline = Oushodh::Client.new(api_key: KEY, base_url: "http://127.0.0.1:#{port}", max_retries: 0)
    network = assert_raises(Oushodh::ConnectionError) { offline.meta }

    [error.full_message, error.inspect, network.full_message, client.inspect, client.to_s].each do |text|
      refute_includes text, KEY
    end
  end

  def test_the_key_comes_from_the_environment
    previous = ENV.fetch("OUSHODH_API_KEY", nil)

    ENV["OUSHODH_API_KEY"] = KEY
    @api.reply(200, { "client" => "acme" })
    Oushodh::Client.new(base_url: @api.url).meta

    assert_equal ["Bearer #{KEY}"], @api.requests.first.headers["authorization"]

    ENV.delete("OUSHODH_API_KEY")

    error = assert_raises(Oushodh::Error) { Oushodh::Client.new }

    assert_includes error.message, "OUSHODH_API_KEY"
  ensure
    ENV["OUSHODH_API_KEY"] = previous
  end

  def test_a_custom_transport
    transport = Object.new
    seen = []

    transport.define_singleton_method(:get) do |uri, headers:, timeout:|
      seen << [uri.to_s, headers["Authorization"], timeout]

      Oushodh::Response.new(status: 200, headers: {}, body: '{"client":"acme"}')
    end

    meta = Oushodh::Client.new(api_key: KEY, base_url: "https://api.example.test/", timeout: 5,
                               transport: transport).meta

    assert_equal "acme", meta.client
    assert_equal [["https://api.example.test/v1/meta", "Bearer #{KEY}", 5]], seen
  end
end
