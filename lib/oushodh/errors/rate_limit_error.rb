# frozen_string_literal: true

module Oushodh
  # Any 429: `rate_limited`, `quota_exceeded`, `daily_page_limit`, `daily_search_limit`, `sweep_paused` or
  # `daily_limit`.
  # `retry_after` is in seconds. Only `rate_limited` is retried.
  class RateLimitError < Error
    attr_reader :retry_after

    def initialize(message, status: nil, code: nil, retry_after: nil)
      super(message, status: status, code: code)
      @retry_after = retry_after
    end
  end
end
