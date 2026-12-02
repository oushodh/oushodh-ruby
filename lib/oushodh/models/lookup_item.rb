# frozen_string_literal: true

module Oushodh
  # The answer for one ref. `medicine` is `nil` and `error` is set when the ref found none.
  class LookupItem < Model
    fields :ref, medicine: Medicine, error: LookupError
  end
end
