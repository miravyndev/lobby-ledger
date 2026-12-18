# Lobby Ledger · لابی حساب

A personal and family bookkeeping app for Android, built for the way we
actually spend in Iran: Toman and Rial, the Persian calendar, Friday-to-Thursday
weeks, and a phone that is often the only computer in the room. It is made by
[miravyndev](https://github.com/miravyndev) under **The Lobby | لابی**
([@TheLobbyMedia](https://t.me/TheLobbyMedia)).

<img src="docs/lobby-ledger-hero.png" width="360" alt="Lobby Ledger home screen on a titanium-framed phone" />

Everything is offline. The app does not even hold the `INTERNET` permission, so
there is no account to make, no server to trust and no telemetry to opt out of.
Your numbers sit in a SQLite file inside the app's private storage until you
export them yourself.

## Download

Every build of **v0.2.0** is attached to the
[release page](https://github.com/miravyndev/lobby-ledger/releases/tag/v0.2.0):

| File | Use it when |
| --- | --- |
| `lobby-ledger-0.2.0-universal.apk` | you just want it to install on any phone |
| `lobby-ledger-0.2.0-arm64-v8a.apk` | most phones from the last several years (smaller download) |
| `lobby-ledger-0.2.0-armeabi-v7a.apk` | older 32-bit phones |
| `lobby-ledger-0.2.0-x86_64.apk` | Android emulators and x86 tablets |

Android 7.0 (API 24) or newer. To install, open the APK on the phone and allow
"install unknown apps" for your file manager or browser when Android asks.

## What is in v0.2.0

- **Accounts** — cash, bank, wallet and card accounts with an opening balance;
  every transfer moves money between two of them and never counts as income or
  expense.
- **Income and expense** — categories with their own icon and colour, notes,
  payee and comma-separated tags, a Persian or Gregorian date picker that
  switches between the two, and a quick unit toggle (Toman / Rial).
- **Foreign currencies** — optional USD, EUR, AED and TRY amounts with a rate
  you type in yourself; the entered amount and its Rial value are both kept,
  and every total is summed in Rial so nothing drifts.
- **Budgets** — a monthly limit per expense category with a progress bar that
  turns warning-coloured as it fills and tells you how far over you are.
- **Debts** — who owes you and who you owe, partial payments, a due date, and
  settled debts kept aside.
- **Recurring rules** — rent, salary, subscriptions and any other repeating
  payment; the app posts every due occurrence the next time it opens, and a
  rule can be paused instead of deleted.
- **Reports** — income, expense and net for any Jalali month or year, a
  category donut, a six-month bar chart, and income by category.
- **Search and filters** — full-text search over notes, payees, tags, account
  and category names, plus kind, account, category and date range filters.
- **Backup** — CSV export/import for spreadsheets (append or replace; named
  accounts and categories are created on the way in), plus a password-locked
  `.llb` backup: AES-256-CBC over a JSON snapshot, key derived with
  PBKDF2-HMAC-SHA256 (15,000 rounds), with an HMAC-SHA256 tag so a wrong
  password or a damaged file is caught before anything is restored.
- **App lock** — a 4-digit PIN (stored as a salted SHA-256 hash), optional
  fingerprint/face unlock through Android's biometric prompt, and automatic
  re-lock after the app has been in the background for a minute and a half.
- **Three languages** — Persian (right to left), English and Turkish, all
  complete; Persian gets Persian digits, the Persian thousands separator,
  Jalali dates and an RTL layout, while English and Turkish use Latin digits
  and start on the Gregorian calendar. The built-in accounts and categories
  follow the chosen language too. The display unit, accent colour and calendar
  (Persian or Gregorian) can all be changed in Settings, and the language
  picker also has a System default option.

## Privacy

Lobby Ledger is built to be boring about data:

- no `INTERNET` permission in `AndroidManifest.xml`;
- `android:allowBackup="false"`, so Android's cloud backup does not copy the
  database out of the phone either;
- no analytics, no crash reporter, no ads, no third-party SDK beyond SQLite,
  `crypto` and `encrypt` from pub.dev;
- exports only happen when you tap export, and they go through Android's own
  share sheet to wherever you send them.

## Design

The look is dark ink (`#06080C`) with one warm gold accent, big rounded cards,
hairline borders and a soft glass gradient on the important surfaces. It leans
on Material 3 for the controls and on the readable, quiet card layout of modern
messaging apps for the home screen; the layouts, widgets and painter code are
all written from scratch for this app. The Persian text follows the phone's
system font, so it stays legible with the reader's own font settings.

The launcher icon is drawn in code (`scripts/make_icons.py`): a pointed Persian
arch standing on a plinth with three rising ledger bars inside and a small
coral spark — a hall (a *lobby*) that is also a chart. `brand/icon-master.png`
is the master artwork; the script regenerates the in-app icon, splash mark,
Android 12 splash icon, every launcher density (legacy and adaptive) and the
hero mockup in `docs/`.

## Build from source

Needs Flutter 3.27+ (stable channel) and JDK 17.

```bash
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter build apk --release --no-tree-shake-icons
```

The APK lands in `build/app/outputs/flutter-apk/app-release.apk`. Per-ABI
builds come from `flutter build apk --release --split-per-abi`.

The same steps run in `.github/workflows/build.yml` on every push to `main` and
by hand through *workflow_dispatch*: it runs the analyzer and the unit tests,
builds the universal APK and the three split APKs, verifies them with
`scripts/verify_apks.py`, and uploads them to the `v0.2.0` release.

To regenerate the brand images (needs Pillow with `libraqm` for the Persian text
in the mockup):

```bash
python3 scripts/make_icons.py
```

## Tests

`flutter test` runs the pure-Dart core, no emulator needed:

- `test/jalali_test.dart` — Nowruz vectors for 1403/1404/1405, a day-by-day
  round trip across 1900–2100, leap years, month lengths, the default calendar
  per language and the Saturday-first weekday column.
- `test/money_test.dart` — Toman/Rial conversion, foreign-currency rounding
  including Turkish lira and its two decimals, Persian-digit parsing and
  formatting, compact chart labels.
- `test/ledger_math_test.dart` — account balances, transfers, month and year
  totals, budget progress and overshoot, category totals, month series, debts,
  recurring rules (including catch-up limits) and search.
- `test/csv_codec_test.dart` — RFC 4180 quoting, BOM handling, the
  transactions sheet round trip (including TRY and localized built-in names),
  skipped rows, and JSON snapshot round trips with builtin keys.
- `test/arb_parity_test.dart` — every key present and non-empty in en, fa and
  tr, placeholders matching the English template, and the built-in name,
  currency, calendar and language keys existing in all three.
- `test/backup_crypto_test.dart` — PBKDF2-HMAC-SHA256 test vectors, encrypt and
  decrypt round trip, fresh salt/IV per call, wrong password, tampered
  ciphertext and damaged MAC.

## Project layout

```
lib/
  main.dart                     entry point
  l10n/app_en.arb, app_fa.arb, app_tr.arb   every string, 299 keys each (generated into lib/l10n/gen)
  src/
    domain/                     pure Dart, unit-tested:
      jalali.dart               Jalali <-> Gregorian (port of jalaali-js)
      date_utils.dart           yyyy-MM-dd date keys and month helpers
      money.dart                IRR/IRT/USD/EUR/AED/TRY, parsing and formatting
      ledger_math.dart          balances, totals, budgets, debts, recurring, search
      csv_codec.dart            transactions CSV + JSON backup snapshot
      backup_crypto.dart        PBKDF2 + AES-256-CBC + HMAC envelope
      seed.dart                 built-in accounts and categories with stable keys (fa / en / tr)
    data/
      models.dart               Account, Category, LedgerTx, Budget, Debt, RecurringRule
      database.dart             SQLite schema (sqflite)
      repository.dart           every SQL statement
    controller/
      ledger_controller.dart    ChangeNotifier state, settings, lock, import/restore
    pages/                      shell, splash, lock, home, transactions, editor sheet,
                                reports, budgets, accounts, categories, debts,
                                recurring, backup, settings, more
    widgets/                    glass cards, charts, Jalali picker, tiles, pills
    theme/                      palette, radii and the Material 3 dark theme
    platform/native_bridge.dart MethodChannel client
    util/                       number/date formatting and l10n helpers
android/app/src/main/
  kotlin/dev/miravyndev/lobbyledger/
    MainActivity.kt           FlutterFragmentActivity (biometric prompt needs it)
    LedgerBridge.kt           share sheet, document picker, BiometricPrompt, openUrl
  res/                        icons, splash, launch theme, FileProvider paths
test/                         unit tests
scripts/make_icons.py         every icon, splash and the hero mockup
scripts/verify_apks.py        APK checks run in CI before a release
docs/                         release notes and the hero mockup
brand/                        master artwork
```

The Dart side never touches SQLite directly: `LedgerRepository` holds every
statement, `LedgerController` holds the state the screens listen to, and
`domain/` knows nothing about Flutter so the arithmetic can be tested on the
plain Dart VM. The only Android-specific features live behind three method
channel calls (`shareFile`, `pickFile`, `authenticate`), and each falls back
gracefully when a phone cannot do it.

## Credits

- The Jalali conversion in `lib/src/domain/jalali.dart` is a Dart port of
  [jalaali-js](https://github.com/jalaali/jalaali-js) by Behrang Noruzi Niya
  (MIT). See `NOTICE.md`.
- SQLite access through [sqflite](https://pub.dev/packages/sqflite), hashing
  through [crypto](https://pub.dev/packages/crypto), AES through
  [encrypt](https://pub.dev/packages/encrypt), all from pub.dev.
- Built with Flutter.

The Lobby name, the arch mark and the artwork in `brand/`, `assets/` and
`docs/` belong to The Lobby.
