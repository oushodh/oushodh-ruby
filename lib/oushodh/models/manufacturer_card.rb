# frozen_string_literal: true

module Oushodh
  # A manufacturer as lists give it. `Client#get_manufacturer` reads the rest.
  class ManufacturerCard < Model
    fields :id, :name, :medicine_type, :medicines, :updated_at
  end
end
