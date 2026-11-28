# frozen_string_literal: true

module Oushodh
  # 403 `plan_expired`. The API no longer sends the deprecated `plan_limit`.
  class PermissionDeniedError < Error; end
end
