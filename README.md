# Oushodh for Ruby

[![CI](https://github.com/oushodh/oushodh-ruby/actions/workflows/ci.yml/badge.svg)](https://github.com/oushodh/oushodh-ruby/actions/workflows/ci.yml)

The official Ruby SDK for the [Oushodh](https://oushodh.dev) medicine data API. Oushodh gives you medicine data for
Bangladesh, checked against the DGDA register: brands, generics, strengths, dosage forms, manufacturers, MRPs,
pictures and medical text.

- Ruby 3.3 or newer.
- No runtime dependencies. It uses `net/http` and `json` from the standard library.
- One client, `Oushodh::Client`, with typed models, errors by family, retries and an `Enumerator` that pages for you.

The full API reference is at [oushodh.dev/docs](https://oushodh.dev/docs).

## Contents

- [Install](#install)
- [Get an API key](#get-an-api-key)
- [Quick start](#quick-start)
- [Configuration](#configuration)
- [Methods](#methods)
- [Models](#models)
- [Paging](#paging)
- [Sync](#sync)
- [Errors](#errors)
- [Retries and rate limits](#retries-and-rate-limits)
- [Plans](#plans)
- [Images](#images)
- [Develop](#develop)
- [Release](#release)
- [Links](#links)
- [License](#license)

## Install

Install it from [RubyGems](https://rubygems.org/gems/oushodh). Add this line to your `Gemfile`:

```ruby
gem "oushodh", "~> 0.6"
```

Then run `bundle install`. Without Bundler, run `gem install oushodh`.

## Get an API key

Sign up at [app.oushodh.dev/sign-up](https://app.oushodh.dev/sign-up) with your email or Google. A new account starts
free: one key on a test app, 300 requests a month and 10 a minute. On the API keys page, add a test app, then make a
key for it. A key starts with `oush_` and is shown once, so copy it then. Keep it on your server: a key inside an
app can be copied out of it. A production app needs a plan; plans start at $5 a month
([pricing](https://oushodh.dev/pricing)).

The client reads the key from `api_key:`, or from the `OUSHODH_API_KEY` environment variable when you pass none.

## Quick start

```ruby
require "oushodh"

client = Oushodh::Client.new # reads OUSHODH_API_KEY

result = client.search("napa 500", limit: 5)

result.items.each do |medicine|
  puts [medicine.id, medicine.product_name, medicine.price, medicine.price_per].join(" ")
end

detail = client.get_medicine("MED-012933")
puts detail.monograph&.indications
```

## Configuration

```ruby
client = Oushodh::Client.new(
  api_key: "oush_...",
  base_url: "https://api.oushodh.dev",
  timeout: 30,
  max_retries: 2
)
```

| Option         | Default                   | What it does                                                                        |
| -------------- | ------------------------- | ----------------------------------------------------------------------------------- |
| `api_key:`     | `OUSHODH_API_KEY`         | Your API key. With no key at all, `Client.new` raises `Oushodh::Error`.             |
| `base_url:`    | `https://api.oushodh.dev` | Where the API is.                                                                   |
| `timeout:`     | `30`                      | Seconds to wait for each request.                                                   |
| `max_retries:` | `2`                       | Retries after a `429 rate_limited`, a `5xx` or a network error. `0` turns them off. |
| `transport:`   | `Oushodh::Transport.new`  | Sends the requests, on `Net::HTTP`. Pass your own, for example in tests.            |

A transport is any object with `get(uri, headers:, timeout:)` and `post(uri, headers:, body:, timeout:)` that
returns an `Oushodh::Response` (`status`, `headers` with lower-case names, `body`). It raises `Oushodh::ConnectionError` or `Oushodh::TimeoutError` when no
answer comes back.

```ruby
class FakeTransport
  def get(uri, headers:, timeout:)
    Oushodh::Response.new(status: 200, headers: {}, body: '{"client":"test"}')
  end

  def post(uri, headers:, body:, timeout:)
    Oushodh::Response.new(status: 200, headers: {}, body: '{"items":[]}')
  end
end

client = Oushodh::Client.new(api_key: "oush_test_123", transport: FakeTransport.new)
client.meta.client # => "test"
```

The client never prints your key: `inspect` and `to_s` leave it out, and no error message holds it.

## Methods

| Method                                                                                                                     | Route                              | Returns                                   |
| -------------------------------------------------------------------------------------------------------------------------- | ---------------------------------- | ----------------------------------------- |
| `meta`                                                                                                                     | `GET /v1/meta`                     | `Meta`                                    |
| `list_medicines(limit:, cursor:, updated_since:, q:, generic:, form:, manufacturer:, type:, dgda_listed:, view:, expand:)` | `GET /v1/medicines`                | `Page`                                    |
| `medicines(limit:, updated_since:, q:, generic:, form:, manufacturer:, type:, dgda_listed:, view:, expand:)`               | `GET /v1/medicines`, each page     | an `Enumerator` of `MedicineCard`         |
| `search(q, limit:, offset:, form:, manufacturer:, type:, dgda_listed:, view:, expand:)`                                    | `GET /v1/medicines/search`         | `SearchResult`                            |
| `search_by_barcode(code, limit:, offset:, expand:)`                                                                        | `GET /v1/medicines/barcode`        | `FullSearchResult`                        |
| `get_medicine(ref, expand:)`                                                                                               | `GET /v1/medicines/{ref}`          | `MedicineDetail`                          |
| `lookup_medicines(refs, expand:)`                                                                                          | `POST /v1/medicines/lookup`        | `LookupResult`                            |
| `list_manufacturers(limit:, cursor:, updated_since:, view:)`                                                               | `GET /v1/manufacturers`            | `ManufacturerPage`                        |
| `manufacturers(limit:, updated_since:, view:)`                                                                             | `GET /v1/manufacturers`, each page | an `Enumerator` of `ManufacturerCard`     |
| `get_manufacturer(id)`                                                                                                     | `GET /v1/manufacturers/{id}`       | `Manufacturer`                            |
| `image_url(file)`                                                                                                          | none                               | the picture's address, as a `String`      |
| `get_image(file)`                                                                                                          | `GET /v1/images/{file}`            | the picture's bytes, as a binary `String` |

Every keyword is optional.

### Short and whole records

Lists and name search give a short record for each medicine, a `MedicineCard`: `id`, `uuid`, `product_name`, `brand`,
`strength`, `dosage_form`, `generic_name`, `manufacturer`, `price`, `price_per`, `product_image` and `last_updated`.
Manufacturer lists give a `ManufacturerCard`: `id`, `name`, `medicine_type`, `medicines` and `updated_at`.

`get_medicine`, `lookup_medicines`, `search_by_barcode` and `get_manufacturer` give the whole record. On a paid plan,
`view: "full"` gives whole records on lists and search too, as `Medicine` or `Manufacturer`:

```ruby
page = client.list_medicines(view: "full")

page.items.first.prices.strip&.amount
```

A medicine's `manufacturer` holds its `id` and `name`, or is `nil` when the medicine has none on record. On a paid
plan, `expand: "manufacturer"` puts the whole manufacturer there. Without it, the other readers are `nil`.

### meta

The account your key belongs to. Call it to check that the key works.

```ruby
meta = client.meta

meta.client      # the account the key belongs to
meta.id_profile  # the ID profile your medicine IDs come from
meta.medicines   # how many medicines your key reads
meta.last_import # when the data was last imported, such as "2026-11-09T15:27:40Z"
```

### list_medicines

One page of medicines. `limit:` is 1 to 10 (default 10). A bigger number returns 10. `q:` filters by name, and `updated_since:` keeps only
medicines changed at or after a time. Five more filters are sent only when set: `generic:` keeps the medicines with
that generic name, `form:` the ones in that dosage form, and `manufacturer:` the ones a manufacturer makes (a
manufacturer's ID, a medicine's `manufacturer&.id`). `type:` keeps one register: `"allopathic"`, `"homoeopathic"`,
`"herbal"`, `"ayurvedic"` or `"unani"` (a String or a Symbol). `dgda_listed:` is `true` for medicines on a DGDA
register and `false` for the rest.

```ruby
page = client.list_medicines(limit: 10, q: "paracetamol")

page.items.size # up to 10
page.total      # every match, across all pages
page.next       # pass it back as cursor:, or nil on the last page

following = client.list_medicines(limit: 10, q: "paracetamol", cursor: page.next)

client.list_medicines(generic: "Paracetamol", form: "Tablet", manufacturer: 7)
client.list_medicines(type: :herbal, dgda_listed: true)
```

### medicines

Every medicine, page after page to the end. See [Paging](#paging).

```ruby
client.medicines(q: "napa").each { |medicine| puts medicine.product_name }
```

### search

The best matches for what a person typed, best match first. `limit:` is 1 to 10 (default 10). When `q` is an ID or a
UUID, the answer is that one medicine.

```ruby
result = client.search("napa", limit: 10)

result.items.first&.product_name
result.total # every match, including those past limit
```

`offset:` skips that many matches, from 0, so you can page through them. `form:`, `manufacturer:`, `type:` and
`dgda_listed:` filter as they do for `list_medicines`. Each is sent only when set.

```ruby
page_two = client.search("napa", limit: 10, offset: 10, type: :allopathic, dgda_listed: true)
```

A whole record has `display_brand`, the brand to show people. It is `brand` with the dosage form and strength removed,
when its own fields already state them. It is the same as `brand` when nothing needed a change.

To page every match with a cursor, use `medicines(q: ...)`.

### get_medicine

One medicine with its medical text. `ref` is a medicine's ID in any profile, an old ID, or its UUID. The answer
always carries the medicine's current ID.

```ruby
detail = client.get_medicine("01a1ba6f-f4d6-7143-ac84-9376f520eef8")

detail.id # its current ID
detail.monograph&.dosage
detail.monograph&.side_effects
```

`monograph` is `nil` when no source gives medical text.

### lookup_medicines

Up to 10 medicines by ID in one call. Each ref is a medicine's ID in any profile, an old ID, or a UUID. The answer
keeps the order of `refs` and leaves out the monograph: use `get_medicine` for that. Each ref counts as one request
against your minute and month limits, so a batch fits in what is left or is refused whole. A ref that finds no
medicine does not fail the call: its item has `medicine` `nil` and an `error`.

```ruby
result = client.lookup_medicines(["MED-012933", "01a1ba6f-f4d6-7143-ac84-9376f520eef8", "MED-0"])

result.items.each do |item|
  if item.medicine
    puts "#{item.ref}: #{item.medicine.product_name}"
  else
    puts "#{item.ref}: #{item.error.code}" # "not_found" or "ambiguous"
  end
end
```

Send 1 to 10 refs. The SDK does not check the count: the API answers `400 bad_request` for any other. It is a read,
so the SDK retries it as it retries a `GET`.

### list_manufacturers and manufacturers

One page of manufacturers that make at least one medicine, in ID order. `limit:` is 1 to 10 (default 10), and
`updated_since:` keeps only manufacturers changed at or after a time. `manufacturers` pages to the end, as
`medicines` does.

```ruby
page = client.list_manufacturers(limit: 10)

page.items.first.name # the name as the DGDA register spells it
page.total            # every manufacturer, across all pages
page.next             # pass it back as cursor:, or nil on the last page

client.manufacturers(updated_since: "2026-11-08T09:30:00Z").each { |manufacturer| puts manufacturer.name }
```

### get_manufacturer

One manufacturer, with its profile and the other names it goes by. `id` is a medicine's `manufacturer&.id`. It raises
`Oushodh::NotFoundError` when there is none.

```ruby
manufacturer = client.get_manufacturer(7)

manufacturer.names.map(&:name)   # divisions and other spellings; each has a role, "division" or "name"
manufacturer.licence             # nil when the DGDA list gives none
manufacturer.medicines           # how many medicines it makes, divisions included
manufacturer.about&.paragraphs   # a short profile, or nil when there is none yet
manufacturer.about&.reviewed     # false while no person has checked the text
```

### image_url and get_image

`image_url` builds a picture's address. `get_image` fetches its bytes. See [Images](#images).

```ruby
client.image_url("<file>.jpg") # => "https://api.oushodh.dev/v1/images/<file>.jpg"
client.get_image("<file>.jpg") # => the picture's bytes
```

## Models

`Meta`, `Page`, `SearchResult`, `MedicineCard`, `Medicine`, `MedicineDetail`, `Monograph`, `Prices`, `LookupResult` (items of
`LookupItem`, with a `LookupError`), `ManufacturerCard`, `Manufacturer` (with `ManufacturerName` and
`ManufacturerAbout`) and `ManufacturerPage` have a reader for each field the API documents, with the API's own names: `medicine.product_name`, `medicine.prices.strip&.amount`, `page.next`.
A value no source gives is `nil`. Times, such as `last_updated`, stay strings like `2026-11-09T15:27:34Z`. The
[medicine object](https://oushodh.dev/docs/medicine) page describes every field.

Each model keeps the whole JSON object, so fields the API adds later are kept too. Read them with `[]` or `dig`, or
get the hash with `to_h`:

```ruby
medicine["a_new_field"]
medicine.dig("prices", "currency")
medicine.to_h
```

## Search by barcode

Use `search_by_barcode` for exact GTIN lookup. Pass the digits as a string to preserve leading zeroes. The API validates the check digit and returns reviewed package matches only. `limit` is 1 to 10 (default 10), and `offset` defaults to 0. `expand: "manufacturer"` needs a paid plan: a free key gets `403 plan_required`.

```ruby
result = client.search_by_barcode("036000291452", limit: 5, offset: 10)
```

The result uses the same `items` and `total` shape as medicine search. A match identifies a product/package; it does not verify a particular pack's authenticity, batch, or expiry.

## Paging

`list_medicines` gives one page: `items`, `next` and `total`. Pass `next` back as `cursor:` for the next page. `next`
is `nil` on the last page.

`medicines` does this for you, page after page to the end. `manufacturers` does the same for manufacturers. With a block, it yields each medicine. Without one, it
returns an `Enumerator` that fetches each page only when it needs it:

```ruby
client.medicines(limit: 10) do |medicine|
  save(medicine)
end

first_ten = client.medicines(q: "napa").first(10) # fetches one page
```

## Sync

Copy the whole database once, then fetch only what changed.

1. The first sync pages through `medicines` to the end. Keep the `last_updated` of the newest medicine.
2. Each later sync passes that time as `updated_since:` and pages to the end. Medicines come oldest change first.

```ruby
since = load_last_sync # such as "2026-11-08T09:30:00Z", or nil the first time

client.medicines(limit: 10, updated_since: since).each do |medicine|
  upsert(medicine.uuid, medicine.to_h)
  since = [since, medicine.last_updated].compact.max
end

store_last_sync(since)
```

`updated_since:` takes a string like `2026-11-08T09:30:00Z`, or a `Time` (or anything with `to_time`). The SDK sends
a `Time` in UTC to the whole second. It means "at or after", so the medicine that set the time comes back once more.
Store each medicine by its `uuid`: it never changes. Medicines are never deleted and IDs are never reused. The loop
saves short records. To keep whole ones, add `view: "full"` on a paid plan.

## Errors

Every error is an `Oushodh::Error`. It has `status` (the HTTP status), `code` (the API's error code) and `message`.
Match on `code` or on the class, never on `message`: the message is for people and may change. When an error answer
is not JSON, `code` is `nil` and `message` is `HTTP <status>`.

| Class                            | Status | `code`                                                                                                      | Retried             |
| -------------------------------- | ------ | ----------------------------------------------------------------------------------------------------------- | ------------------- |
| `Oushodh::BadRequestError`       | 400    | `bad_request` or `invalid_cursor`                                                                           | no                  |
| `Oushodh::AuthenticationError`   | 401    | `unauthorized`                                                                                              | no                  |
| `Oushodh::PermissionDeniedError` | 403    | `plan_required` or `plan_expired`                                                                           | no                  |
| `Oushodh::NotFoundError`         | 404    | `not_found`                                                                                                 | no                  |
| `Oushodh::Error`                 | 413    | `body_too_large`                                                                                            | no                  |
| `Oushodh::RateLimitError`        | 429    | `rate_limited`, `quota_exceeded`, `daily_page_limit`, `daily_search_limit`, `sweep_paused` or `daily_limit` | `rate_limited` only |
| `Oushodh::InternalServerError`   | 5xx    | `internal` or `busy`                                                                                        | yes                 |
| `Oushodh::ConnectionError`       | none   | none: the network failed                                                                                    | yes                 |
| `Oushodh::TimeoutError`          | none   | none: the request timed out                                                                                 | yes                 |

`TimeoutError` is a kind of `ConnectionError`. `RateLimitError#retry_after` holds the `Retry-After` seconds. Only
`rate_limited` is worth waiting for: the other `429` codes run to the month end or to midnight in Asia/Dhaka.

```ruby
begin
  medicine = client.get_medicine("MED-012933")
rescue Oushodh::NotFoundError
  medicine = nil
rescue Oushodh::PermissionDeniedError => e
  warn "Renew your plan to read medicines." if e.code == "plan_expired"
  raise
end
```

## Retries and rate limits

Every route is a read (`lookup_medicines` is a `POST`, but it only reads), so the SDK can safely try again. It retries up to `max_retries` times (default 2):

- `429 rate_limited`: it waits the seconds in the `Retry-After` header, then tries again.
- `5xx` and network errors: it waits a little longer each time, with jitter.
- Any other `4xx`: it never retries. They give the same answer every time.

Your plan sets how many requests each key may make in a minute (60 a minute on Developer). Over that limit, the API
answers `429 rate_limited` with a `Retry-After` header.

An account with no plan is on the free tier: test apps only, one key, 10 requests a minute and 300 a month for the
whole account. On a plan, a test app's keys run at 10 a minute and share the plan's monthly requests.

Your plan also sets how many requests your account may make in a month. When they are used up, the API answers
`429 quota_exceeded` until the next month. The SDK raises it at once and never waits. Its `retry_after` holds the
seconds to the next month.

`429 daily_page_limit`, `429 daily_search_limit`, `429 sweep_paused` and `429 daily_limit` are raised at once too. Their
`retry_after` runs to midnight in Asia/Dhaka, up to 86,400 seconds. Stop, and read again the next day.

```ruby
begin
  client.meta
rescue Oushodh::RateLimitError => e
  raise unless e.code == "quota_exceeded"

  warn "Monthly quota used up. It resets in #{e.retry_after.to_i} seconds."
end
```

## Plans

Every plan reads every medicine: lists, search, lookups by ID, images and `updated_since` sync. Plans differ in
requests a month, requests a minute per key, the number of API keys, and how many production apps the plan allows
(Developer 1, Team up to 5, Custom as agreed in writing). A production app over the limit gets `403 app_limit`
from the portal. Manufacturer endpoints, `view: "full"` and `expand` need a paid plan: a free key gets `403 plan_required`.

An ended plan, or a production app's key with no plan, raises `Oushodh::PermissionDeniedError` with `code`
`plan_expired`: the free tier runs test apps only.

## Images

`product_image` is the address of a medicine's picture. When it is under `/v1/images/`, Oushodh keeps the copy and
serves it with no key, so an `<img>` tag can show it. The file never changes, so it can be cached for a year.

`image_url(file)` builds that address. `get_image(file)` fetches the bytes and sends no key. Both take the file name,
not the whole address, and escape it.

```ruby
url = medicine.product_image

if url&.start_with?(client.image_url(""))
  jpeg = client.get_image(url.split("/").last)
  File.binwrite("#{medicine.uuid}#{File.extname(url)}", jpeg)
end
```

Any other address belongs to the source, and it can move or be removed.

## Develop

```sh
bundle install
bundle exec rake # RuboCop, then the tests
```

The tests use a local WEBrick server and fake keys. They never call the API.

| Path                    | What it holds                                           |
| ----------------------- | ------------------------------------------------------- |
| `lib/oushodh.rb`        | Loads the whole SDK: `require "oushodh"`.               |
| `lib/oushodh/client.rb` | `Oushodh::Client`, one method per route.                |
| `lib/oushodh/models/`   | One file per model, all built on `Oushodh::Model`.      |
| `lib/oushodh/errors/`   | One file per error class, all under `Oushodh::Error`.   |
| `lib/oushodh/http/`     | The transport, the `Response` type and the retry rules. |

## Release

For maintainers.

1. Set `Oushodh::VERSION` in `lib/oushodh/version.rb` and date the version in `CHANGELOG.md`.
2. Merge to `main`, then push a tag `v<version>`, such as `v0.1.0`.
3. The Release workflow checks that the tag matches the version, runs the tests and publishes to RubyGems with
   trusted publishing. No secret is stored.

## Links

- API docs: [oushodh.dev/docs](https://oushodh.dev/docs)
- API keys: [app.oushodh.dev](https://app.oushodh.dev)
- Changes: [CHANGELOG.md](CHANGELOG.md)

## License

MIT. See [LICENSE](LICENSE).
