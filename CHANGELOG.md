# Changelog

## 0.6.0 (29 Dec, 2026)

- **Breaking:** `list_medicines`, `medicines` and `search` give a short record, `MedicineCard`, for each medicine.
  `list_manufacturers` and `manufacturers` give a `ManufacturerCard`. A reader that is not on the card, such as
  `prices`, raises `NoMethodError`.
- `view: "full"` on those calls gives the whole `Medicine` or `Manufacturer`, on a paid plan.
- `expand: "manufacturer"` on the medicine lists, `search`, `get_medicine` and `lookup_medicines`, on a paid plan.
- `get_medicine`, `lookup_medicines` and `search_by_barcode` still give whole records on every plan.
- Docs: `daily_search_limit`: a free or test key reached its searches for the day. It is not retried.
- Docs: the barcode call is in the list of methods, and the README says manufacturers.

How to upgrade: `brand`, `strength`, `dosage_form`, `price`, `price_per`, `product_image` and the IDs are on the card.
For more, call `get_medicine(uuid)`, or pass `view: "full"` on a paid plan.

## 0.5.0 (21 Dec, 2026)

- `search` takes `offset:` to page through the matches, and the filters `form:`, `manufacturer:`, `type:` and `dgda_listed:`.
- `list_medicines` and `medicines` take `type:` and `dgda_listed:`.
- `Medicine#display_brand`: the brand to show people. The API always sends it.
- Add `search_by_barcode` for exact GTIN lookup with paging and manufacturer expansion.
- Docs: the free plan is 300 requests a month, pages and lookups hold at most 10 items, and the error table lists every code. `daily_page_limit`, `sweep_paused` and `daily_limit` are raised at once, never retried.

## 0.4.0 (2 Dec, 2026)

- **Breaking:** `Medicine#manufacturer` is now the `Manufacturer` object (the same one `get_manufacturer` returns) or
  `nil`, not a string. Read `medicine.manufacturer&.name`.
- **Breaking:** Removed `Medicine#manufacturer_id`. Read `medicine.manufacturer&.id`.

## 0.3.0 (2 Dec, 2026)

- Added `Medicine#manufacturer_id`, the manufacturer's ID for `get_manufacturer`.
- `list_medicines` and `medicines` take `generic:`, `form:` and `manufacturer:` (a manufacturer's ID). Each is sent
  only when set.
- Added `lookup_medicines(refs)`: up to 100 medicines by ID, old ID or UUID in one `POST /v1/medicines/lookup`, as a
  `LookupResult` in the order sent. Each ref counts as one request. It retries like the `GET` calls.
- Added `list_manufacturers`, `manufacturers` (an `Enumerator` that pages to the end) and `get_manufacturer(id)`,
  with the models `Manufacturer`, `ManufacturerName`, `ManufacturerAbout` and `ManufacturerPage`.
- A custom transport now needs `post(uri, headers:, body:, timeout:)` as well as `get`. `Oushodh::Transport` has both.
- Dropped the deprecated `plan_limit` error code from the docs. The API no longer lists it.

## 0.2.0 (29 Nov, 2026)

- Removed `Medicine#source_url`. The API no longer sends `source_url`, the page a record was read from.
- Every picture in `product_image` and `images` is one Oushodh keeps, at `/v1/images/<sha256>.<jpg|png|webp>`: a picture can now be PNG or WebP as well as JPEG. The address of a picture at its source is never given.
- `price_source` and each price's and monograph's `source` are `dgda` or `other`.

## 0.1.0 (12 Nov, 2026)

- First version of the Ruby SDK for the Oushodh API `/v1`.
- `Oushodh::Client`: `meta`, `list_medicines`, `medicines` (an `Enumerator` that pages to the end), `search`,
  `get_medicine`, `image_url` and `get_image`.
- Models for `Medicine`, `MedicineDetail`, `Monograph`, `Page`, `SearchResult` and `Meta`, with a reader per field.
  Unknown fields are kept.
- Errors by family under `Oushodh::Error`, each with `status`, `code` and `message`.
- Retries on `429 rate_limited` (honours `Retry-After`), `5xx` and network errors. `429 quota_exceeded` is raised at
  once.
- No runtime dependencies.
