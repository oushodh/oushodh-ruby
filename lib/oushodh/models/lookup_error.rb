# frozen_string_literal: true

module Oushodh
  # Why a ref found no medicine: `code` is `not_found` or `ambiguous`.
  class LookupError < Model
    fields :code, :message
  end
end
