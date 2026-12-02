# frozen_string_literal: true

module Oushodh
  # The answers to a batch lookup, in the order the refs were sent.
  class LookupResult < Model
    fields items: [LookupItem]
  end
end
