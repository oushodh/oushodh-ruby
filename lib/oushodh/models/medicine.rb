# frozen_string_literal: true

module Oushodh
  # One medicine: one brand in one strength and dosage form, with every field.
  class Medicine < MedicineCard
    fields :display_brand, :category, :images, :unit, :size, :price_source, :description_en, :description_bn,
           :dgda_listed, :medicine_type,
           unit_prices: [UnitPrice], prices: Prices
  end
end
