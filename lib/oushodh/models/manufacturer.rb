# frozen_string_literal: true

module Oushodh
  # One manufacturer, under the name the DGDA register spells.
  class Manufacturer < Model
    fields :id, :name, :dgda_listed, :address, :licence, :licence_bio, :licence_non_bio, :licence_valid_until,
           :dgda_status, :medicine_type, :website, :medicines, :updated_at,
           names: [ManufacturerName], about: ManufacturerAbout
  end
end
