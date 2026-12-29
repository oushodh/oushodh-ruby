# frozen_string_literal: true

module Oushodh
  # One page of whole manufacturers, with `view: "full"`.
  class FullManufacturerPage < ManufacturerPage
    fields items: [Manufacturer]
  end
end
