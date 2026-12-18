# Lobby Ledger v0.1.0 · لابی حساب

The first public build of Lobby Ledger, the offline bookkeeping app from
The Lobby | لابی. Everything below is what the app does today, out of the box,
with no account and no internet connection.

## Install

Download one APK and open it on the phone:

- `lobby-ledger-0.1.0-universal.apk` — works on any phone
- `lobby-ledger-0.1.0-arm64-v8a.apk` — most phones, smaller download
- `lobby-ledger-0.1.0-armeabi-v7a.apk` — older 32-bit phones
- `lobby-ledger-0.1.0-x86_64.apk` — Android emulators and x86 tablets

Requires Android 7.0 (API 24) or newer. The APK is signed with the CI build key;
if Android asks, allow installing unknown apps for the app you opened the file
with.

## What is in it

**Accounts.** Cash, bank, wallet and card accounts, each with a colour, an icon
and an opening balance. Moving money between two of your accounts is a transfer:
it changes both balances and stays out of income and expense.

**Income and expense.** Categories for each direction, with your own icon and
colour. A transaction keeps the date, amount, account, category, a note, a
payee and comma-separated tags. Toman or Rial can be switched per entry, and
the amount is stored in Rial underneath so totals never round differently.

**Persian calendar first.** The date picker shows Jalali or Gregorian — one tap
switches between them — with a Saturday-first week and Persian month names,
digit shapes and separators. The report period picker works in Jalali months
and years; the whole interface runs right to left in Persian.

**Foreign currencies.** Turn them on in Settings to record in USD, EUR or AED
beside your Rial amounts. You type the rate; the app keeps both the original
amount and its Rial value. Nothing is fetched from the internet.

**Budgets.** A monthly limit for an expense category. The home screen shows the
top three by how much of the limit is used, the budgets page shows them all,
and a bar turns warning-coloured and reads "over by …" when a category goes
past its limit.

**Debts.** Money owed to you and money you owe, with partial payments, an
optional due date, a note, and a settled list for the ones that are done.

**Recurring rules.** Rent, salary, subscriptions and anything else that repeats
(daily, weekly, monthly or yearly, every N times). Due occurrences are posted
automatically when the app opens, and each rule can be paused, edited or removed
without touching what it has already posted.

**Reports.** Income, expense and net for a Jalali month or year, a donut of
expense by category, a six-month income/expense bar chart and income by
category.

**Search and filters.** Search across notes, payees, tags, account and category
names; filter by kind, account, category and a date range.

**Backup and CSV.** Export every transaction as a spreadsheet-ready CSV and
import one back — columns are matched by name, so your own sheet works, and
accounts or categories named in the file are created if missing. Import can
append or replace the existing transactions. An encrypted backup writes a `.llb`
file: the JSON snapshot is encrypted with AES-256-CBC under a key derived from
your password with PBKDF2-HMAC-SHA256 (15,000 rounds, random 16-byte salt) and
protected by an HMAC-SHA256 tag, so a wrong password or a damaged file is
rejected before anything is restored.

**App lock.** A 4-digit PIN stored as a salted SHA-256 hash, optional fingerprint
or face unlock through Android's biometric prompt, and an automatic re-lock after
the app has been in the background for a minute and a half. There is no PIN
reset; reinstall and restore a backup if it is forgotten.

**Languages and look.** Persian (default) and English, both complete. Accent
colour, display unit (Toman or Rial) and calendar style (automatic, Jalali or
Gregorian) are in Settings. The theme is a dark ink background with one warm
accent, rounded glass cards and light motion.

## Privacy

- The app does not request the `INTERNET` permission at all.
- Android cloud backup is disabled for the app.
- There are no analytics, ads or crash reporters.
- Files leave the phone only when you export them and pick where to send them
  in Android's share sheet.

## Notes

- One phone, one database: there is no sync or multi-device merge in this
  version. Use the CSV or `.llb` backup to move data to a new phone.
- Amounts are stored as whole Rial (and cents for foreign currencies); the
  Toman/Rial toggle only changes how they are typed and shown.
- The APK is signed with a build key, not a Play Store upload key; a future
  store build will need its own install.
