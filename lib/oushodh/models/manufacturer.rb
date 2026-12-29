# frozen_string_literal: true

module Oushodh
  # One manufacturer, under the name the DGDA register spells.
  #
  # A medicine's manufacturer has only `id` and `name`, and every other reader is `nil`, unless the request sent
  # `expand: "manufacturer"`.
  class Manufacturer < ManufacturerCard
    fields :dgda_listed, :address, :licence, :licence_bio, :licence_non_bio, :licence_valid_until, :dgda_status,
           :website,
           names: [ManufacturerName], about: ManufacturerAbout
  end
end
