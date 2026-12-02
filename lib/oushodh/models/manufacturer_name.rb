# frozen_string_literal: true

module Oushodh
  # A division or another spelling linked to a manufacturer. `role` is `division` or `name`.
  class ManufacturerName < Model
    fields :name, :role
  end
end
