# Lobby Ledger v0.4.0 · لابی حساب

The fourth public build of Lobby Ledger, the bookkeeping app from The Lobby |
لابی. This release makes the rates screen tell the truth about the Iranian
market, redraws the app icon, and adds a Tools hub with a currency converter
and three calculators.

## Install

Download one APK and open it on the phone:

- `lobby-ledger-0.4.0-universal.apk` — works on any phone
- `lobby-ledger-0.4.0-arm64-v8a.apk` — most phones, smaller download
- `lobby-ledger-0.4.0-armeabi-v7a.apk` — older 32-bit phones
- `lobby-ledger-0.4.0-x86_64.apk` — Android emulators and x86 tablets

Requires Android 7.0 (API 24) or newer. Updating over v0.3.0 keeps your data;
the database schema is unchanged. The APK is signed with the CI build key; if
Android asks, allow installing unknown apps for the app you opened the file
with.

## What is new in v0.4.0

**Market rate first, official rate second.** The old rates screen showed the
regulated official dollar (about 190,610 Toman) as if it were the street price.
Now the headline is the free-market rate (286,500 Toman on 18 Dec 2026) from
api.bahaa.io, with tgju.org as the fallback; the official rate from
open.er-api.com (then exchangerate-api.com, then frankfurter.dev for EUR/TRY)
sits underneath, clearly labelled «رسمی / Official» against «بازار آزاد /
Market». Each row shows both, the market number is the one used for
conversions. The screen shows the provider's own timestamp («زمان دادهٔ منبع»),
the list of sources that answered, and an «دادهٔ کهنه / Old data» badge with a
note when the data is more than a day old (auto-refresh at 6 hours, stale
label past 30 hours). Opening the screen refreshes a stale snapshot by itself.

**Gold, a bonus section.** The same api.bahaa.io feed carries the Tehran gold
market, so the rates page now also shows the Bahar Azadi coin, the Emami coin
and one gram of 18K gold in Toman.

**A redrawn mark and icon.** The app icon is rebuilt from a fresh geometry: a
solid gold pointed-arch portal with an inner cut, three rising bars on a
thicker plinth and a four-point coral spark, with an emboss, glass bevel, rim
and specular highlight on an obsidian squircle. It ships as the launcher icon,
the adaptive foreground, a new monochrome layer for Android 13+ themed icons,
the splash mark and a 2400×1790 logo sheet in `docs/brand/logo-sheet.png`. The
in-app `LobbyMark` follows the same geometry.

**Tools hub (ابزارها).**

- **Currency converter** — any pair, any direction, cross-converted through
  Rial: the 135 fiat currencies the feed returns, BTC, ETH, USDT, TON and
  Toman. Enter an amount, pick two currencies, swap with one tap; the
  effective rate line reads e.g. `1 HKD = 0.12890 USD`. Search in the picker,
  recent pairs as chips, manual rates as the offline fallback.
- **Loan / installment calculator** — principal, annual rate and months, with
  the bank-style amortized payment, total payable and total interest beside
  the flat simple-interest numbers.
- **Percentage calculator** — x% of y, and percent change (increase or
  decrease) between two numbers.
- **Savings goal** — target, already saved, annual rate and months give the
  monthly amount needed; a monthly amount gives the projected final balance,
  your contributions and the interest earned.

**A UI review pass.** Muted and secondary text were lifted to meet contrast
on the dark surfaces (#8A94A6 and #B6BECE), the smallest labels (nav dock,
weekday strip, transaction dates, chart legends, account captions, quick
actions) were raised from 9–10.5 px to 10.5–11.5 px, and the decorative
positioned layers are now direction-aware so they sit correctly in Persian
RTL as well as English and Turkish. The tools and rates screens keep the
obsidian-and-gold Lobby language, with a big-number hero, card sections and
the same squircle icons.

**Everything from v0.3.0 and earlier stays:** Persian, English and Turkish
(385 keys each), Jalali and Gregorian calendars, Toman/Rial, TRY, budgets,
debts, recurring rules, reports, search, CSV, the `.llb` backup and the PIN /
biometric lock.

## Verified vs not

- Built, analyzed and unit-tested in CI (Flutter stable, JDK 17); the APKs are
  checked by `scripts/verify_apks.py`.
- Live endpoints were checked by hand on 18 Dec 2026 while building; see
  `docs/RATES.md` for the exact replies and the source order.
- Not installed or launched on a physical device or emulator by the builder.
