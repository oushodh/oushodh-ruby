# frozen_string_literal: true

module Oushodh
  # A manufacturer's short profile. `reviewed` is `false` while no person has checked the text.
  class ManufacturerAbout < Model
    fields :paragraphs, :reviewed
  end
end
