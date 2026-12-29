# frozen_string_literal: true

module Oushodh
  # One page of manufacturers.
  class ManufacturerPage < Model
    fields :next, :total, items: [ManufacturerCard]
  end
end
