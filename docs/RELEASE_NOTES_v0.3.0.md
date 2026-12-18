# Lobby Ledger v0.3.0 · لابی حساب

The third public build of Lobby Ledger, the bookkeeping app from The Lobby |
لابی. This release adds live exchange and crypto rates and gives the whole app
a new look built around the Lobby mark.

## Install

Download one APK and open it on the phone:

- `lobby-ledger-0.3.0-universal.apk` — works on any phone
- `lobby-ledger-0.3.0-arm64-v8a.apk` — most phones, smaller download
- `lobby-ledger-0.3.0-armeabi-v7a.apk` — older 32-bit phones
- `lobby-ledger-0.3.0-x86_64.apk` — Android emulators and x86 tablets

Requires Android 7.0 (API 24) or newer. Updating over v0.2.0 keeps your data;
the database is unchanged, so the upgrade is in place and your accounts,
transactions, budgets, debts and settings stay put. The APK is signed with the
CI build key; if Android asks, allow installing unknown apps for the app you
opened the file with.

## What is new in v0.3.0

**Live rates (نرخ ارز و رمزارز).** A new screen under More (and a quick action
on the home screen) shows the dollar, euro, dirham and Turkish lira in Toman,
and Bitcoin, Ethereum, Tether and Toncoin in both USD and Toman. Prices come
from free public APIs with no key: open.er-api.com for fiat (with
api.frankfurter.dev as fallback) and CoinGecko for crypto. The last good
snapshot is cached in the local SQLite settings table with its time and
source, so the screen still shows numbers offline.

- **Refresh** button on the screen and in the header; while a fetch runs the
  button shows a working state.
- **Automatic rates** switch (on by default): when the cached snapshot is
  older than 12 hours the app refreshes it in the background at startup.
- **Fallback**: switch automatic rates off, or be offline, and the hand-typed
  USD / EUR / AED / TRY rates from Settings are used exactly as before. A
  failed refresh keeps the previous snapshot and shows a clear message.
- **Foreign-currency entries** use the live rate when one is available
  (prefilled in the amount sheet) and the manual rate otherwise. Manual edits
  in the sheet are never saved over your manual rates while live rates are on.

**Turning the internet on, honestly.** The app now asks for the `INTERNET`
permission — for that screen and nothing else. No request carries anything
about you or your ledger; the only addresses contacted are the three public
price endpoints above. Every other screen is still fully offline, cloud backup
is still disabled, and the Settings text about currencies was updated to say
this plainly.

**A real redesign.**

- New theme: obsidian ink (`#04060A`), The Lobby's warm gold (`#F7C26B`) and
  coral spark, three surface levels, glass cards with a bright top edge, a
  type scale with tabular figures for money, and a restyled switch, input and
  snack bar.
- The arch mark is now drawn in code (`LobbyMark`), crisp at any size: it
  appears in the home header, the splash screen, the rates hero, the empty
  states and the Lobby badge.
- The home screen has a new balance hero with an arch watermark, the month's
  flow bar and an income / expense / net chip row, a 7-day spending strip, a
  four-up quick action row (expense, income, transfer, rates) and restyled
  budget lines with percentage and category badges.
- Restyled shell: a darker floating dock with a glowing gradient add button.
- Restyled transaction rows, icon badges, More hub (grouped glass cards with a
  new rates entry), settings rows and empty states.
- Refreshed launcher icon and splash artwork with richer depth and a lit rim
  (same arch, bars and spark geometry).
- Design boards for the home, rates and reports screens are in
  `docs/design/`.

**Everything from v0.2.0 and v0.1.0 stays:** Persian, English and Turkish with
every string translated, built-in account and category names that follow the
language, Jalali and Gregorian calendars, Toman/Rial, TRY with kuruş, budgets,
debts, recurring rules, reports, search and filters, CSV export/import, the
password-locked `.llb` backup and the PIN / biometric lock.

## Privacy

- `INTERNET` is requested only for the live rates endpoints; no other feature
  sends or receives anything.
- Android cloud backup stays disabled for the app.
- There are no analytics, ads or crash reporters.
- Automatic rates can be switched off; then the app only connects when you tap
  refresh.

## Verified vs not

- Built, analyzed and unit-tested in CI (Flutter stable, JDK 17); the APKs
  were checked by `scripts/verify_apks.py` (engine per ABI, bundled assets,
  package name, INTERNET present).
- Not installed or launched on a physical device or emulator by the builder;
  the rate endpoints were checked by hand against live replies while building.
