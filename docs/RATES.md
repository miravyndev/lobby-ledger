# Live rates — sources, fallbacks and freshness (v0.4.0)

The Rates screen shows **two different numbers for the dollar**, because Iran
has two:

- **بازار آزاد / market** — the free-market Toman price people actually trade
  at (around 286,500 Toman for the dollar on 18 Dec 2026). This is the
  headline rate the app uses for conversions and for foreign-currency entries.
- **رسمی / official** — the regulated rate published by the central bank and
  mirrored by open.er-api.com (about 190,610 Toman for the dollar on the same
  day). It is shown as a secondary line under the market rate and in each
  currency row.

## Source order

Each tier is tried in order; the first that answers wins, and the tiers
actually used are recorded in the snapshot (`source`).

| Tier | Market (Toman, free market) | Official (fiat) | Crypto (USD) |
| --- | --- | --- | --- |
| 1 | `api.bahaa.io/v1/rates` | `open.er-api.com/v6/latest/USD` | `api.bahaa.io/v1/rates` (BTC, ETH, USDT) |
| 2 | `call1.tgju.org/ajax.json` | `api.exchangerate-api.com/v4/latest/USD` | `api.coingecko.com/api/v3/simple/price` (fills TON, and anything bahaa missed) |
| 3 | — | `api.frankfurter.dev/v1/latest?base=USD` (ECB: EUR/TRY only, no AED/IRR) | `api.coinpaprika.com/v1/tickers/<id>` (per coin) |
| 4 | — | — | `api.kraken.com/0/public/Ticker` |

The full currency list (135 fiat currencies from bahaa) is stored in the
snapshot as `CurrencyQuote(code, name, rial)`; official-feed currencies that
bahaa does not list are added from the official table. The converter and the
rates page read from this list.

### api.bahaa.io (primary market tier)

- One JSON document (5.2 MB uncompressed, ~510 KB gzipped; Dart's
  `HttpClient` negotiates gzip automatically). Timeout for this tier is the
  normal timeout plus 12 s.
- `meta.updated_at` was `2026-12-18T13:21:48Z` during the check; per-item
  `updated_at` on the currency rows was `2026-12-18T13:13:33Z`, crypto rows
  `13:21:00Z`, `iran_market` rows `13:13:36Z`.
- `result[]` items carry `category`, `symbol`, `base`, `price`, `prices`,
  `updated_at`, `updated_at_unix`.
  - `category: currency`, `base: IRT` (Toman): USD 286,500 · EUR 310,420 ·
    AED 78,881 · TRY 5,640 · USDT 293,825 · IRR 0.1 · GBP 369,700 · JPY
    1,794.88 · CNY 43,120 · IQD 185.4 (135 rows).
  - `category: iran_market`: BAHAR_AZADI 248,600,000 · EMAMI 253,975,000 ·
    GOLD_18K 25,140,800 per gram · GOLD_24K 33,520,700 · GOLD_USED 24,805,597
    · SILVER_999 433,830 (26 rows).
  - `category: crypto`, `base: USDT`: BTC 43,974.74 · ETH 1,428.27 · USDT
    0.99891 (`prices.IRT` 293,504.73). **No Toncoin** in bahaa, so TON comes
    from CoinGecko.

### call1.tgju.org (secondary market tier)

- Answered 200 with `current.price_dollar_rl.p = "2,865,000"` (Rial, i.e.
  286,500 Toman), `price_eur = 3,104,200`, `price_aed = 788,810`,
  `price_try = 56,400`; `ts` was `2026-12-17 00:00:00` — the feed is daily and
  its timestamp is date-only, so a midnight `ts` is read as midday Tehran
  (UTC+3:30) for age checks.
- No crypto and no gold in this tier; only fiat values are used.

### Official fiat (open.er-api.com and fallbacks)

- `open.er-api.com/v6/latest/USD`: 200; `time_last_update_unix`
  1797552151 = 2026-12-18 00:02:31 GMT; IRR 1,906,104.25 (= 190,610 Toman),
  EUR 0.93337, AED 3.6725, TRY 51.387.
- `api.exchangerate-api.com/v4/latest/USD`: 200; `time_last_updated`
  1797552001; same table (IRR 1,906,104.25, EUR 0.933, AED 3.67, TRY 51.39).
- `api.frankfurter.dev/v1/latest?base=USD&symbols=EUR,AED,TRY`: date
  2026-12-17, EUR 0.93362, TRY 51.307, **AED absent** (ECB does not quote it);
  IRR and AED fall back to the cached snapshot.

### Crypto

- CoinGecko `simple/price` with `include_last_updated_at=true`: BTC 44,243 ·
  ETH 1,432.99 · USDT 0.999062 · TON 0.742582; `last_updated_at` 13:09 UTC.
- CoinPaprika: live, `last_updated` 2026-12-18T13:08:05Z. The Toncoin id is
  `toncoin-the-open-network` (`ton-the-open-network` is a 404).
- Kraken: 200, `XXBTZUSD` 44,207.8 · `XETHZUSD` 1,432.07 · `USDTZUSD` 0.99889
  · `TONUSD` 0.743; no timestamp field.
- Binance refused automated requests; CryptoCompare blocks bots. Not used.

### Sources checked and dropped

- `bonbast.com/json`: the service turned the request down (bot protection)
  during the 18 Dec 2026 check.
- `alanchand.com/api/currency/v2`: 404, no such endpoint.
- `api.bahaa.io` with query filters (`?category=...`) returns the same 5.2 MB
  document; the app therefore fetches it once and filters in memory.

## Freshness rules

- Snapshot timestamp: `fetchedAt` (phone clock when the fetch finished).
- Provider timestamps: `marketAt` (market table), `fiatAt` (official table),
  `cryptoAt` (crypto quotes), all in ms since epoch.
- **Auto refresh**: when the snapshot is older than **6 hours** (fetchedAt),
  or the provider timestamp behind the headline rate is older than **30
  hours**, the app refreshes in the background at startup and again when the
  Rates screen opens (`refreshRatesIfStale()`).
- **Old-data label**: past those thresholds the hero shows the «دادهٔ کهنه /
  Old data / Eski veri» badge with a short note explaining the numbers are
  more than a day old.
- The hero always shows **زمان دادهٔ منبع / Source time** (the provider
  timestamp, formatted in the chosen calendar) and the list of sources that
  answered.
- A failed fetch keeps the last good snapshot and the manual rates; the error
  banner says so.

## Cache shape (`live_rates` setting, JSON)

`at`, `source`, `usdIrr` (display USD in Rial), `fiat` (display map: market
where present), `official` (official map), `market` (market map), `crypto[]`,
`currencies[]` (`code`, `name`, `rial`), `fiatAt`, `marketAt`, `cryptoAt`,
`usdtIrr`, `goldBahar`, `goldEmami`, `goldGram`. Snapshots saved by v0.3.0
have no `market`/`official` keys; they load with the old `fiat` map treated as
official.

## Conversion basis

Every currency carries its value in **Rial per one unit** (fiat from market or
official, crypto in Rial, Toman = 10 Rial). Any pair converts by
`amount × fromRial / toRial`, which is how the converter does HKD → USD,
EUR → AED or BTC → TRY without special cases.
