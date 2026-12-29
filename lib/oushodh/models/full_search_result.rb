# frozen_string_literal: true

module Oushodh
  # Whole medicines: a barcode search, or a search with `view: "full"`.
  class FullSearchResult < SearchResult
    fields items: [Medicine]
  end
end
