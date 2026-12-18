# Lobby Ledger v0.2.0 · لابی حساب

The second public build of Lobby Ledger, the offline bookkeeping app from
The Lobby | لابی. This release makes the app properly trilingual, brings
Turkish lira into multi-currency entries, and lets you pick the calendar.

## Install

Download one APK and open it on the phone:

- `lobby-ledger-0.2.0-universal.apk` — works on any phone
- `lobby-ledger-0.2.0-arm64-v8a.apk` — most phones, smaller download
- `lobby-ledger-0.2.0-armeabi-v7a.apk` — older 32-bit phones
- `lobby-ledger-0.2.0-x86_64.apk` — Android emulators and x86 tablets

Requires Android 7.0 (API 24) or newer. Updating over v0.1.0 keeps your data:
the database is migrated in place on first launch and every built-in account
and category is matched to its new language key. The APK is signed with the CI
build key; if Android asks, allow installing unknown apps for the app you
opened the file with.

## What is new in v0.2.0

**Built-in names now follow the app language.** The starter accounts (Nakit /
Cash / نقدی, Banka / Bank / بانک, Cüzdan / Wallet / کیف پول, Kart / Card / کارت)
and all fifteen starter categories carry a stable key instead of a fixed
Persian label, so the New expense sheet, accounts, categories, budgets,
recurring rules, reports, search and the CSV export show them in English,
Persian or Turkish with nothing left in Persian when English or Turkish is
chosen. Existing v0.1.0 rows are matched by name during the upgrade. Rename a
built-in item and it becomes your own name in every language.

**Turkish.** The whole interface is now available in Türkçe beside Persian and
English — every screen, settings, dialogs, charts, CSV help and the language
picker, which also gained a System default option. English and
Turkish use Latin digits; Persian keeps Persian digits and the right-to-left
layout.

**Turkish lira.** TRY (₺) joins USD, EUR and AED under Foreign currencies, with
a hand-typed rate like the others. Lira amounts keep two decimals (kuruş) and
are stored in Rial as usual, so totals still add up in one currency.

**Calendar choice.** Settings now offers Persian calendar or Gregorian directly
instead of an automatic third state. Until you choose, the calendar follows the
language: Persian starts on Jalali, English and Turkish start on Gregorian. The
date picker opens on the calendar you chose (the Gregorian month grid for
Gregorian), the second line under a date always shows the other calendar, and
the home, budgets and reports headers and the reports period switcher work in
either calendar.

**Everything from v0.1.0 stays:** offline SQLite storage with no INTERNET
permission, Toman/Rial, transfers, budgets, debts, recurring rules, reports,
search and filters, CSV export/import, the password-locked `.llb` backup, and
the PIN / biometric app lock.

## Privacy

- The app does not request the `INTERNET` permission at all.
- Android cloud backup is disabled for the app.
- There are no analytics, ads or crash reporters.
- Files leave the phone only when you export them and pick where to send them
  in Android's share sheet.

## Notes

- One phone, one database: there is no sync or multi-device merge in this
  version. Use the CSV or `.llb` backup to move data to a new phone.
- Amounts are stored as whole Rial (and cents or kuruş for foreign
  currencies); the Toman/Rial toggle only changes how they are typed and shown.
- The APK is signed with a build key, not a Play Store upload key; a future
  store build will need its own install.
