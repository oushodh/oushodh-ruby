# frozen_string_literal: true

module Oushodh
  # One page of whole medicines, with `view: "full"`.
  class FullPage < Page
    fields items: [Medicine]
  end
end
