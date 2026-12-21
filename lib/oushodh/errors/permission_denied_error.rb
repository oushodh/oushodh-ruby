# frozen_string_literal: true

module Oushodh
  # 403 `plan_required` or `plan_expired`.
  class PermissionDeniedError < Error; end
end
