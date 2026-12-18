# Tools — converter and calculators (v0.4.0)

The Tools hub (ابزارها) sits under More and holds four screens, all offline
except the rates behind the converter, all with full Persian, English and
Turkish strings.

## Currency converter

- Any pair, any direction, cross-converted through a common base: every
  currency stores its **Rial per one unit** value, so HKD → USD is
  `amount × rial(HKD) / rial(USD)` with no special cases. Toman is the unit
  `IRT` worth 10 Rial; Rial is `IRR`.
- The option list is built from the cached live snapshot: Toman, all 135 fiat
  currencies the market feed returns (plus any extra from the official feed),
  and the tracked crypto (BTC, ETH, USDT, TON). Offline, the four hand-typed
  rates from Settings still convert.
- Showing the effective rate: `1 HKD = 0.1284 USD` (rate line under the
  result). Rounding: whole numbers at ≥ 1,000, two decimals at ≥ 1, four
  decimals at ≥ 0.01, six below that.
- Swap button reverses the pair; the picker has search over code and name;
  the last six pairs are kept in the `converter_recent` setting and shown as
  chips.

Example (18 Dec 2026 market rates, USD 286,500 Toman, HKD 36,930 Toman):
`1 HKD = 0.12890 USD` and `1 USD = 7.7579 HKD`.

## Loan / installment calculator

Inputs: principal, annual rate (%), months. Two answers side by side:

- **Amortized (bank style)** — monthly payment
  `P·r·(1+r)^n / ((1+r)^n − 1)` with `r = annual% / 12 / 100`; total payable
  = payment × n; total interest = total − principal. A 0% loan splits evenly.
- **Simple interest** — flat interest over the whole term
  `P × rate% × n/12`; total = principal + interest; monthly = total / n.

For 100,000,000 at 18% for 12 months: amortized 9,167,999 a month
(110,015,991 total, 10,015,991 interest) against simple 9,833,333 a month
(118,000,000 total, 18,000,000 interest).

## Percentage calculator

- x% of y → `percentOf`.
- Percent change from a to b → `(b − a) / |a| × 100`, labelled increase or
  decrease; 0 when a is 0.

## Savings goal

Inputs: target, already saved, annual rate (%), months, and a monthly amount.

- **Monthly needed** — `(target − current·(1+r)^n) · r / ((1+r)^n − 1)` with
  monthly `r`; with 0% it is `(target − current) / months`.
- **Projected final amount** — starting balance grown monthly plus the monthly
  deposit, iterated month by month; also shows total contributions and
  interest earned.

The maths lives in `lib/src/domain/calculators.dart` and is covered by
`test/calculators_test.dart`.
