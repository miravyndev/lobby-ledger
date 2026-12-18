// The single source of truth the screens listen to. It loads everything from
// SQLite into memory (personal ledgers are small), exposes the write methods
// the screens call, and owns the app settings: language, display unit, accent,
// calendar, multi-currency rates and the PIN / biometric lock.

import 'dart:convert';
import 'dart:math';
import 'dart:ui' show PlatformDispatcher;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' hide Category;

import '../data/models.dart';
import '../data/repository.dart';
import '../domain/csv_codec.dart';
import '../domain/ledger_math.dart';
import '../domain/money.dart';
import '../domain/rates.dart';
import '../domain/seed.dart';

class CsvImportResult {
  const CsvImportResult({required this.imported, required this.skipped});

  final int imported;
  final int skipped;
}

class LedgerController extends ChangeNotifier {
  LedgerController(this._repo);

  final LedgerRepository _repo;

  bool ready = false;
  String? bootError;
  bool locked = false;

  // Settings, mirrored from the settings table.
  /// fa, en, tr or system.
  String languageSetting = 'fa';
  String unit = 'toman';
  int accentIndex = 0;

  /// auto, jalali or gregorian. auto follows the language: Persian gets the
  /// Persian calendar, English and Turkish get the Gregorian one.
  String dateStyle = 'auto';
  bool multiCurrency = false;
  bool lockEnabled = false;
  String pinSalt = '';
  String pinHash = '';
  bool biometricEnabled = false;
  double rateUsd = 0;
  double rateEur = 0;
  double rateAed = 0;
  double rateTry = 0;

  /// Live exchange rates (v0.3.0). When [autoRates] is on and a snapshot is
  /// cached, these win over the hand-typed rates; otherwise the manual rates
  /// above stay in charge.
  bool autoRates = true;
  LiveRates? liveRates;
  bool ratesBusy = false;
  String? ratesError;

  /// Recent converter pairs as "FROM>TO", newest first (v0.4.0).
  List<String> recentConverterPairs = <String>[];

  /// The language the interface actually runs in right now.
  String get languageCode {
    final String setting = languageSetting;
    if (setting == 'fa' || setting == 'en' || setting == 'tr') {
      return setting;
    }
    if (setting == 'system') {
      final String device = PlatformDispatcher.instance.locale.languageCode;
      if (device == 'fa' || device == 'en' || device == 'tr') {
        return device;
      }
    }
    return 'fa';
  }

  List<Account> accounts = <Account>[];
  List<Category> categories = <Category>[];
  List<LedgerTx> transactions = <LedgerTx>[];
  List<Budget> budgets = <Budget>[];
  List<Debt> debts = <Debt>[];
  List<RecurringRule> recurring = <RecurringRule>[];
  Map<int, int> balances = <int, int>{};

  // ---------------------------------------------------------------- startup

  Future<void> init() async {
    try {
      final Map<String, String> settings = await _repo.loadSettings();
      _applySettings(settings);
      if (settings['seeded'] != '1') {
        await _seed(languageCode);
      }
      await _repo.applyDueRecurring(DateTime.now());
      await _loadAll();
      locked = lockEnabled && pinHash.isNotEmpty;
      bootError = null;
      ready = true;
      _autoRefreshRates();
    } catch (error) {
      bootError = error.toString();
      ready = false;
    }
    notifyListeners();
  }

  Future<void> _seed(String lang) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    for (final Account a in defaultAccounts(lang, now)) {
      await _repo.insertAccount(a);
    }
    for (final Category c in defaultCategories(lang)) {
      await _repo.insertCategory(c);
    }
    await _repo.setSetting('seeded', '1');
    await _repo.setSetting('language', languageSetting);
    await _repo.setSetting('unit', 'toman');
    await _repo.setSetting('accent', '0');
    await _repo.setSetting('date_style', 'auto');
  }

  void _applySettings(Map<String, String> s) {
    final String lang = s['language'] ?? 'fa';
    languageSetting = (lang == 'en' || lang == 'tr' || lang == 'system') ? lang : 'fa';
    unit = s['unit'] == 'rial' ? 'rial' : 'toman';
    accentIndex = int.tryParse(s['accent'] ?? '0') ?? 0;
    final String style = s['date_style'] ?? 'auto';
    dateStyle = (style == 'jalali' || style == 'gregorian') ? style : 'auto';
    multiCurrency = s['multi_currency'] == '1';
    lockEnabled = s['lock_enabled'] == '1';
    pinSalt = s['pin_salt'] ?? '';
    pinHash = s['pin_hash'] ?? '';
    biometricEnabled = s['biometric'] == '1';
    rateUsd = double.tryParse(s['rate_usd'] ?? '') ?? 0;
    rateEur = double.tryParse(s['rate_eur'] ?? '') ?? 0;
    rateAed = double.tryParse(s['rate_aed'] ?? '') ?? 0;
    rateTry = double.tryParse(s['rate_try'] ?? '') ?? 0;
    autoRates = s['auto_rates'] != '0';
    liveRates = LiveRates.fromJson(s['live_rates']);
    recentConverterPairs = <String>[];
    final String? recentRaw = s['converter_recent'];
    if (recentRaw != null && recentRaw.isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(recentRaw);
        if (decoded is List) {
          for (final dynamic item in decoded) {
            if (item is String && item.contains('>')) {
              recentConverterPairs.add(item);
            }
          }
        }
      } catch (_) {
        recentConverterPairs = <String>[];
      }
    }
  }

  Future<void> _loadAll() async {
    accounts = await _repo.loadAccounts();
    categories = await _repo.loadCategories();
    transactions = await _repo.loadTransactions();
    budgets = await _repo.loadBudgets();
    debts = await _repo.loadDebts();
    recurring = await _repo.loadRecurring();
    balances = balancesByAccount(accounts, transactions);
  }

  Future<void> reload() async {
    await _loadAll();
    notifyListeners();
  }

  Account? accountById(int? id) {
    if (id == null) {
      return null;
    }
    for (final Account a in accounts) {
      if (a.id == id) {
        return a;
      }
    }
    return null;
  }

  Category? categoryById(int? id) {
    if (id == null) {
      return null;
    }
    for (final Category c in categories) {
      if (c.id == id) {
        return c;
      }
    }
    return null;
  }

  List<Account> get activeAccounts => accounts.where((Account a) => !a.archived).toList();

  List<Category> categoriesOf(String kind) {
    return categories.where((Category c) => c.kind == kind && !c.archived).toList();
  }

  // --------------------------------------------------------------- accounts

  Future<void> saveAccount(Account account) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    if (account.id == null) {
      await _repo.insertAccount(account.copyWith(
        createdAt: account.createdAt == 0 ? now : account.createdAt,
        sortOrder: accounts.length,
      ));
    } else {
      await _repo.updateAccount(account);
    }
    await reload();
  }

  bool accountInUse(int id) {
    return transactions.any((LedgerTx t) => t.accountId == id || t.transferAccountId == id);
  }

  Future<void> deleteAccount(int id) async {
    await _repo.deleteAccount(id);
    await reload();
  }

  // ------------------------------------------------------------- categories

  Future<void> saveCategory(Category category) async {
    if (category.id == null) {
      final int count = categories.where((Category c) => c.kind == category.kind).length;
      await _repo.insertCategory(category.copyWith(sortOrder: count));
    } else {
      await _repo.updateCategory(category);
    }
    await reload();
  }

  bool categoryInUse(int id) {
    return transactions.any((LedgerTx t) => t.categoryId == id) ||
        budgets.any((Budget b) => b.categoryId == id);
  }

  Future<void> deleteCategory(int id) async {
    await _repo.deleteCategory(id);
    await reload();
  }

  // ----------------------------------------------------------- transactions

  Future<void> saveTransaction(LedgerTx tx) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    if (tx.id == null) {
      await _repo.insertTransaction(tx.copyWith(createdAt: now, updatedAt: now));
    } else {
      await _repo.updateTransaction(tx.copyWith(updatedAt: now));
    }
    await reload();
  }

  Future<void> deleteTransaction(int id) async {
    await _repo.deleteTransaction(id);
    await reload();
  }

  // ---------------------------------------------------------------- budgets

  Future<void> saveBudget(Budget budget) async {
    if (budget.id == null) {
      await _repo.insertBudget(budget.copyWith(createdAt: DateTime.now().millisecondsSinceEpoch));
    } else {
      await _repo.updateBudget(budget);
    }
    await reload();
  }

  Future<void> deleteBudget(int id) async {
    await _repo.deleteBudget(id);
    await reload();
  }

  Budget? budgetForCategory(int categoryId) {
    for (final Budget b in budgets) {
      if (b.categoryId == categoryId) {
        return b;
      }
    }
    return null;
  }

  // ------------------------------------------------------------------ debts

  Future<void> saveDebt(Debt debt) async {
    if (debt.id == null) {
      await _repo.insertDebt(debt.copyWith(createdAt: DateTime.now().millisecondsSinceEpoch));
    } else {
      await _repo.updateDebt(debt);
    }
    await reload();
  }

  Future<void> deleteDebt(int id) async {
    await _repo.deleteDebt(id);
    await reload();
  }

  Future<void> recordDebtPayment(Debt debt, int amountRial) async {
    final int paid = debt.paidRial + amountRial;
    final bool closed = paid >= debt.amountRial;
    await _repo.updateDebt(debt.copyWith(paidRial: paid, closed: closed));
    await reload();
  }

  Future<void> setDebtClosed(Debt debt, bool closed) async {
    await _repo.updateDebt(debt.copyWith(closed: closed));
    await reload();
  }

  // -------------------------------------------------------------- recurring

  Future<void> saveRecurring(RecurringRule rule) async {
    if (rule.id == null) {
      await _repo.insertRecurring(rule.copyWith(createdAt: DateTime.now().millisecondsSinceEpoch));
    } else {
      await _repo.updateRecurring(rule);
    }
    await reload();
  }

  Future<void> deleteRecurring(int id) async {
    await _repo.deleteRecurring(id);
    await reload();
  }

  Future<void> setRecurringActive(RecurringRule rule, bool active) async {
    await _repo.updateRecurring(rule.copyWith(active: active));
    await reload();
  }

  // --------------------------------------------------------------- settings

  Future<void> updateSetting(String key, String value) async {
    await _repo.setSetting(key, value);
    switch (key) {
      case 'language':
        languageSetting = (value == 'en' || value == 'tr' || value == 'system') ? value : 'fa';
        break;
      case 'unit':
        unit = value == 'rial' ? 'rial' : 'toman';
        break;
      case 'accent':
        accentIndex = int.tryParse(value) ?? 0;
        break;
      case 'date_style':
        dateStyle = (value == 'jalali' || value == 'gregorian') ? value : 'auto';
        break;
      case 'multi_currency':
        multiCurrency = value == '1';
        break;
      case 'lock_enabled':
        lockEnabled = value == '1';
        break;
      case 'pin_salt':
        pinSalt = value;
        break;
      case 'pin_hash':
        pinHash = value;
        break;
      case 'biometric':
        biometricEnabled = value == '1';
        break;
      case 'rate_usd':
        rateUsd = double.tryParse(value) ?? 0;
        break;
      case 'rate_eur':
        rateEur = double.tryParse(value) ?? 0;
        break;
      case 'rate_aed':
        rateAed = double.tryParse(value) ?? 0;
        break;
      case 'rate_try':
        rateTry = double.tryParse(value) ?? 0;
        break;
      case 'auto_rates':
        autoRates = value == '1';
        break;
      default:
        break;
    }
    notifyListeners();
  }

  Future<void> setLanguage(String code) => updateSetting(
        'language',
        (code == 'en' || code == 'tr' || code == 'system') ? code : 'fa',
      );
  Future<void> setUnit(String value) => updateSetting('unit', value == 'rial' ? 'rial' : 'toman');
  Future<void> setAccent(int index) => updateSetting('accent', '$index');
  Future<void> setDateStyle(String style) => updateSetting('date_style', style);
  Future<void> setMultiCurrency(bool value) => updateSetting('multi_currency', value ? '1' : '0');
  Future<void> setBiometric(bool value) => updateSetting('biometric', value ? '1' : '0');

  /// Refreshes the live rates when automatic updates are on and the cached
  /// snapshot is missing or old. Runs in the background; failures are kept in
  /// [ratesError] and never block startup.
  void _autoRefreshRates() {
    if (!autoRates || ratesBusy) {
      return;
    }
    final LiveRates? cached = liveRates;
    if (cached != null && !cached.isStale) {
      return;
    }
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      refreshRates();
    });
  }

  /// Called when the rates screen opens: fetches only when automatic rates
  /// are on and the cached snapshot is missing or stale (by age or by the
  /// provider's own timestamp). Returns true when a refresh ran.
  Future<bool> refreshRatesIfStale() async {
    if (!autoRates || ratesBusy) {
      return false;
    }
    final LiveRates? cached = liveRates;
    if (cached != null && !cached.isStale) {
      return false;
    }
    return refreshRates();
  }

  /// Fetches fiat and crypto quotes. On success the snapshot is cached in the
  /// settings table; on failure the previous snapshot and manual rates stay.
  Future<bool> refreshRates() async {
    if (ratesBusy) {
      return false;
    }
    ratesBusy = true;
    ratesError = null;
    notifyListeners();
    try {
      final LiveRates fresh = await RatesService.fetch(cached: liveRates);
      liveRates = fresh;
      await _repo.setSetting('live_rates', jsonEncode(fresh.toJson()));
      ratesBusy = false;
      notifyListeners();
      return true;
    } catch (error) {
      ratesBusy = false;
      ratesError = error is RatesUnavailable ? error.message : error.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> setAutoRates(bool value) => updateSetting('auto_rates', value ? '1' : '0');

  /// Remembers a converter pair ("HKD>USD") at the front of the recent list.
  Future<void> addRecentConverterPair(String from, String to) async {
    final String key = '$from>$to';
    final List<String> next = <String>[key];
    for (final String item in recentConverterPairs) {
      if (item != key && next.length < 6) {
        next.add(item);
      }
    }
    recentConverterPairs = next;
    notifyListeners();
    await _repo.setSetting('converter_recent', jsonEncode(next));
  }

  /// The live Rial rate for [currencyCode] when one is cached and online
  /// rates are switched on; null when the manual rate should be used.
  double? liveRateFor(String currencyCode) {
    if (!autoRates) {
      return null;
    }
    final double? value = liveRates?.fiat[currencyCode];
    if (value == null || value <= 0) {
      return null;
    }
    return value;
  }

  double rateFor(String currencyCode) {
    final double? live = liveRateFor(currencyCode);
    if (live != null) {
      return live;
    }
    switch (currencyCode) {
      case 'USD':
        return rateUsd;
      case 'EUR':
        return rateEur;
      case 'AED':
        return rateAed;
      case 'TRY':
        return rateTry;
      default:
        return 0;
    }
  }

  Future<void> setRateFor(String currencyCode, double value) {
    String key;
    switch (currencyCode) {
      case 'USD':
        key = 'rate_usd';
        break;
      case 'EUR':
        key = 'rate_eur';
        break;
      case 'AED':
        key = 'rate_aed';
        break;
      case 'TRY':
        key = 'rate_try';
        break;
      default:
        return Future<void>.value();
    }
    return updateSetting(key, value.toString());
  }

  // ------------------------------------------------------------------- lock

  String _hashPin(String salt, String pin) {
    return sha256.convert(utf8.encode('$salt:$pin')).toString();
  }

  Future<void> setPin(String pin) async {
    final Random rng = Random.secure();
    final String salt = List<String>.generate(
      16,
      (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final String hash = _hashPin(salt, pin);
    await _repo.setSetting('pin_salt', salt);
    await _repo.setSetting('pin_hash', hash);
    await _repo.setSetting('lock_enabled', '1');
    pinSalt = salt;
    pinHash = hash;
    lockEnabled = true;
    notifyListeners();
  }

  bool checkPin(String pin) {
    return pinHash.isNotEmpty && _hashPin(pinSalt, pin) == pinHash;
  }

  Future<bool> unlockWithPin(String pin) async {
    if (!checkPin(pin)) {
      return false;
    }
    locked = false;
    notifyListeners();
    return true;
  }

  void unlock() {
    locked = false;
    notifyListeners();
  }

  Future<void> lockNow() async {
    if (lockEnabled && pinHash.isNotEmpty) {
      locked = true;
      notifyListeners();
    }
  }

  Future<void> disableLock() async {
    await _repo.setSetting('lock_enabled', '0');
    await _repo.setSetting('pin_hash', '');
    await _repo.setSetting('pin_salt', '');
    await _repo.setSetting('biometric', '0');
    lockEnabled = false;
    pinHash = '';
    pinSalt = '';
    biometricEnabled = false;
    locked = false;
    notifyListeners();
  }

  // ------------------------------------------------------- export and import

  String buildTransactionsCsv({
    String Function(Account)? accountName,
    String Function(Category)? categoryName,
  }) {
    final Map<int, Account> acc = <int, Account>{};
    for (final Account a in accounts) {
      if (a.id != null) {
        acc[a.id!] = a;
      }
    }
    final Map<int, Category> cat = <int, Category>{};
    for (final Category c in categories) {
      if (c.id != null) {
        cat[c.id!] = c;
      }
    }
    return exportTransactionsCsv(transactions, acc, cat, accountName: accountName, categoryName: categoryName);
  }

  String buildBackupJson() {
    return encodeBackupJson(BackupSnapshot(
      accounts: accounts,
      categories: categories,
      transactions: transactions,
      budgets: budgets,
      debts: debts,
      recurring: recurring,
      exportedAt: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  /// Deletes everything and loads [plainJson] in its place. Returns how many
  /// transactions were restored.
  Future<int> restoreBackupJson(String plainJson) async {
    final BackupSnapshot snapshot = parseBackupJson(plainJson);
    await _repo.replaceAll(snapshot);
    await reload();
    return snapshot.transactions.length;
  }

  /// Imports parsed CSV rows. Accounts and categories named in the file are
  /// created when they do not exist yet. With [replace] the existing
  /// transactions are removed first; recurring rules, budgets and debts stay.
  Future<CsvImportResult> importCsvRows(List<CsvTxRow> rows, {required bool replace}) async {
    if (replace) {
      for (final LedgerTx tx in List<LedgerTx>.from(transactions)) {
        if (tx.id != null) {
          await _repo.deleteTransaction(tx.id!);
        }
      }
    }
    final Map<String, int> accountIds = <String, int>{};
    for (final Account a in accounts) {
      if (a.id != null) {
        accountIds[a.name.trim().toLowerCase()] = a.id!;
        final String? key = a.builtinKey;
        if (key != null) {
          for (final String name in seedAccountNamesForKey(key)) {
            accountIds.putIfAbsent(name.trim().toLowerCase(), () => a.id!);
          }
        }
      }
    }
    final Map<String, int> categoryIds = <String, int>{};
    for (final Category c in categories) {
      if (c.id != null) {
        categoryIds['${c.kind}:${c.name.trim().toLowerCase()}'] = c.id!;
        final String? key = c.builtinKey;
        if (key != null) {
          for (final String name in seedCategoryNamesForKey(key)) {
            categoryIds.putIfAbsent('${c.kind}:${name.trim().toLowerCase()}', () => c.id!);
          }
        }
      }
    }
    final int now = DateTime.now().millisecondsSinceEpoch;
    int imported = 0;
    int skipped = 0;

    Future<int> ensureAccount(String rawName) async {
      final String name = rawName.trim().isEmpty ? '-' : rawName.trim();
      final String key = name.toLowerCase();
      final int? existing = accountIds[key];
      if (existing != null) {
        return existing;
      }
      final int id = await _repo.insertAccount(Account(
        name: name,
        builtinKey: builtinAccountKeyForName(name),
        type: 'cash',
        iconKey: 'cash',
        color: 0xFF94A3B8,
        sortOrder: accounts.length + accountIds.length,
        createdAt: now,
      ));
      accountIds[key] = id;
      return id;
    }

    Future<int> ensureCategory(String rawName, String kind) async {
      final String name = rawName.trim();
      final String key = '$kind:${name.toLowerCase()}';
      final int? existing = categoryIds[key];
      if (existing != null) {
        return existing;
      }
      final int id = await _repo.insertCategory(Category(
        name: name,
        builtinKey: builtinCategoryKeyForName(kind, name),
        kind: kind,
        iconKey: 'other',
        color: 0xFF94A3B8,
        sortOrder: 99,
      ));
      categoryIds[key] = id;
      return id;
    }

    for (final CsvTxRow row in rows) {
      final String currencyCode = row.currency.isEmpty ? currencyCodeForUnit(unit) : row.currency;
      final LedgerCurrency cur = currencyByCode(currencyCode);
      final int? minor = parseAmountMinor(row.amountText, cur.decimals);
      if (minor == null || minor <= 0) {
        skipped++;
        continue;
      }
      final double typedRate = row.fxRateText.isEmpty
          ? cur.defaultRate
          : (parseRate(row.fxRateText) ?? cur.defaultRate);
      int rial = rialFromMinor(minor, cur, typedRate);
      if (rial <= 0 && row.amountRialText.isNotEmpty) {
        rial = int.tryParse(normalizeDigits(row.amountRialText)) ?? 0;
      }
      if (rial <= 0) {
        skipped++;
        continue;
      }
      final int accountId = await ensureAccount(row.accountName);
      int? categoryId;
      if (row.kind != 'transfer' && row.categoryName.isNotEmpty) {
        categoryId = await ensureCategory(row.categoryName, row.kind == 'income' ? 'income' : 'expense');
      }
      int? toAccountId;
      if (row.kind == 'transfer') {
        toAccountId = await ensureAccount(row.toAccountName.isEmpty ? '-' : row.toAccountName);
      }
      await _repo.insertTransaction(LedgerTx(
        kind: row.kind,
        accountId: accountId,
        categoryId: categoryId,
        transferAccountId: toAccountId,
        amount: minor,
        currency: cur.code,
        fxRate: effectiveRate(cur, typedRate),
        amountRial: rial,
        date: row.date,
        note: row.note,
        payee: row.payee,
        tags: row.tags,
        createdAt: now,
        updatedAt: now,
      ));
      imported++;
    }
    await reload();
    return CsvImportResult(imported: imported, skipped: skipped);
  }
}
