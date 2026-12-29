# frozen_string_literal: true

module Oushodh
  # A medicine as lists and name search give it. `Client#get_medicine` reads the rest.
  # `price` is the MRP in BDT of what `price_per` names: both are `nil` when the medicine has a price for each size.
  class MedicineCard < Model
    fields :id, :uuid, :product_name, :brand, :strength, :dosage_form, :generic_name, :price, :price_per,
           :product_image, :last_updated,
           manufacturer: Manufacturer
  end
end
