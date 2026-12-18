// CSV export/import and the JSON snapshot used by the encrypted backup.
// Pure Dart: the codec and the row mapping are unit tested.

import 'dart:convert';

import '../data/models.dart';
import 'money.dart';

/// RFC 4180 style CSV: fields with a comma, quote or newline are wrapped in
/// double quotes and inner quotes are doubled. Rows end with CRLF so Excel and
/// Google Sheets both open the file cleanly.
class CsvCodec {
  static String encode(List<List<String>> rows) {
    final StringBuffer out = StringBuffer();
    for (final List<String> row in rows) {
      out.write(row.map(_escape).join(','));
      out.write('\r\n');
    }
    return out.toString();
  }

  static String _escape(String field) {
    final bool needsQuotes = field.contains(',') ||
        field.contains('"') ||
        field.contains('\n') ||
        field.contains('\r');
    if (!needsQuotes) {
      return field;
    }
    return '"${field.replaceAll('"', '""')}"';
  }

  static List<List<String>> parse(String input) {
    String text = input;
    if (text.startsWith('\uFEFF')) {
      text = text.substring(1);
    }
    final List<List<String>> rows = <List<String>>[];
    List<String> row = <String>[];
    final StringBuffer field = StringBuffer();
    bool inQuotes = false;
    bool fieldStarted = false;
    int i = 0;
    while (i < text.length) {
      final String ch = text[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i += 2;
            continue;
          }
          inQuotes = false;
          i += 1;
          continue;
        }
        field.write(ch);
        i += 1;
        continue;
      }
      if (ch == '"' && !fieldStarted) {
        inQuotes = true;
        fieldStarted = true;
        i += 1;
        continue;
      }
      if (ch == ',') {
        row.add(field.toString());
        field.clear();
        fieldStarted = false;
        i += 1;
        continue;
      }
      if (ch == '\r') {
        if (i + 1 < text.length && text[i + 1] == '\n') {
          i += 1;
        }
        row.add(field.toString());
        field.clear();
        fieldStarted = false;
        if (row.length > 1 || (row.isNotEmpty && row[0].isNotEmpty)) {
          rows.add(row);
        }
        row = <String>[];
        i += 1;
        continue;
      }
      if (ch == '\n') {
        row.add(field.toString());
        field.clear();
        fieldStarted = false;
        if (row.length > 1 || (row.isNotEmpty && row[0].isNotEmpty)) {
          rows.add(row);
        }
        row = <String>[];
        i += 1;
        continue;
      }
      field.write(ch);
      fieldStarted = true;
      i += 1;
    }
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      if (row.length > 1 || (row.isNotEmpty && row[0].isNotEmpty)) {
        rows.add(row);
      }
    }
    return rows;
  }
}

const List<String> kCsvHeader = <String>[
  'date',
  'kind',
  'amount',
  'currency',
  'fx_rate',
  'amount_rial',
  'account',
  'category',
  'to_account',
  'note',
  'payee',
  'tags',
];

/// One row of an exported or imported transactions CSV.
class CsvTxRow {
  const CsvTxRow({
    required this.date,
    required this.kind,
    required this.amountText,
    required this.currency,
    required this.fxRateText,
    required this.amountRialText,
    required this.accountName,
    required this.categoryName,
    required this.toAccountName,
    required this.note,
    required this.payee,
    required this.tags,
  });

  final String date;
  final String kind;
  final String amountText;
  final String currency;
  final String fxRateText;
  final String amountRialText;
  final String accountName;
  final String categoryName;
  final String toAccountName;
  final String note;
  final String payee;
  final String tags;
}

/// Formats an amount for the CSV in whole currency units (dollars, not cents).
String amountForCsv(int minor, LedgerCurrency currency) {
  if (currency.decimals == 0) {
    return minor.toString();
  }
  final double value = minor / 100;
  String text = value.toStringAsFixed(currency.decimals);
  return text;
}

/// The transactions sheet of the CSV export.
String exportTransactionsCsv(
  List<LedgerTx> transactions,
  Map<int, Account> accounts,
  Map<int, Category> categories, {
  String Function(Account)? accountName,
  String Function(Category)? categoryName,
}) {
  String accountLabel(int id) {
    final Account? account = accounts[id];
    if (account == null) {
      return '';
    }
    return accountName?.call(account) ?? account.name;
  }

  String categoryLabel(int? id) {
    if (id == null) {
      return '';
    }
    final Category? category = categories[id];
    if (category == null) {
      return '';
    }
    return categoryName?.call(category) ?? category.name;
  }

  final List<List<String>> rows = <List<String>>[];
  rows.add(kCsvHeader);
  final List<LedgerTx> sorted = List<LedgerTx>.from(transactions)
    ..sort((LedgerTx a, LedgerTx b) => a.date.compareTo(b.date));
  for (final LedgerTx tx in sorted) {
    final LedgerCurrency cur = currencyByCode(tx.currency);
    rows.add(<String>[
      tx.date,
      tx.kind,
      amountForCsv(tx.amount, cur),
      tx.currency,
      _trimNumber(tx.fxRate),
      tx.amountRial.toString(),
      accountLabel(tx.accountId),
      categoryLabel(tx.categoryId),
      tx.transferAccountId == null ? '' : accountLabel(tx.transferAccountId!),
      tx.note,
      tx.payee,
      tx.tags,
    ]);
  }
  return CsvCodec.encode(rows);
}

String _trimNumber(double value) {
  if (value == value.roundToDouble()) {
    return value.round().toString();
  }
  return value.toString();
}

bool _validDateKey(String s) {
  final RegExp re = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  return re.hasMatch(s);
}

/// Parses a transactions CSV. The header row is matched by name, so columns
/// may be in any order; unknown columns are ignored. Rows that cannot be read
/// (wrong date, unknown kind, zero amount) are skipped rather than failing the
/// whole import.
List<CsvTxRow> parseTransactionsCsv(String text) {
  final List<List<String>> rows = CsvCodec.parse(text);
  if (rows.isEmpty) {
    return <CsvTxRow>[];
  }
  final List<String> header = rows.first.map((String h) => h.trim().toLowerCase()).toList();
  int col(String name) => header.indexOf(name);
  final int dateCol = col('date');
  final int kindCol = col('kind');
  final int amountCol = col('amount');
  final int currencyCol = col('currency');
  final int rateCol = col('fx_rate');
  final int rialCol = col('amount_rial');
  final int accountCol = col('account');
  final int categoryCol = col('category');
  final int toAccountCol = col('to_account');
  final int noteCol = col('note');
  final int payeeCol = col('payee');
  final int tagsCol = col('tags');
  if (dateCol < 0 || kindCol < 0 || amountCol < 0) {
    return <CsvTxRow>[];
  }
  String cell(List<String> row, int index) {
    if (index < 0 || index >= row.length) {
      return '';
    }
    return row[index].trim();
  }

  final List<CsvTxRow> out = <CsvTxRow>[];
  for (int r = 1; r < rows.length; r++) {
    final List<String> row = rows[r];
    final String date = cell(row, dateCol);
    final String kind = cell(row, kindCol).toLowerCase();
    final String amount = cell(row, amountCol);
    if (!_validDateKey(date) || amount.isEmpty) {
      continue;
    }
    if (kind != 'income' && kind != 'expense' && kind != 'transfer') {
      continue;
    }
    out.add(CsvTxRow(
      date: date,
      kind: kind,
      amountText: amount,
      currency: cell(row, currencyCol).toUpperCase(),
      fxRateText: cell(row, rateCol),
      amountRialText: cell(row, rialCol),
      accountName: cell(row, accountCol),
      categoryName: cell(row, categoryCol),
      toAccountName: cell(row, toAccountCol),
      note: cell(row, noteCol),
      payee: cell(row, payeeCol),
      tags: cell(row, tagsCol),
    ));
  }
  return out;
}

/// Everything the app stores, ready to be encrypted or restored.
class BackupSnapshot {
  const BackupSnapshot({
    required this.accounts,
    required this.categories,
    required this.transactions,
    required this.budgets,
    required this.debts,
    required this.recurring,
    this.exportedAt = 0,
  });

  final List<Account> accounts;
  final List<Category> categories;
  final List<LedgerTx> transactions;
  final List<Budget> budgets;
  final List<Debt> debts;
  final List<RecurringRule> recurring;
  final int exportedAt;
}

const String kBackupFormat = 'lobbyledger-backup';

List<Map<String, Object?>> _maps(List<dynamic>? list) {
  if (list == null) {
    return <Map<String, Object?>>[];
  }
  return list
      .whereType<Map<dynamic, dynamic>>()
      .map((Map<dynamic, dynamic> m) => m.map((dynamic k, dynamic v) => MapEntry<String, Object?>(k.toString(), v)))
      .toList();
}

/// Serialises every table to a JSON string.
String encodeBackupJson(BackupSnapshot s) {
  return jsonEncode(<String, Object?>{
    'format': kBackupFormat,
    'version': 1,
    'exported_at': s.exportedAt,
    'accounts': s.accounts.map((Account a) => a.toMap()).toList(),
    'categories': s.categories.map((Category c) => c.toMap()).toList(),
    'transactions': s.transactions.map((LedgerTx t) => t.toMap()).toList(),
    'budgets': s.budgets.map((Budget b) => b.toMap()).toList(),
    'debts': s.debts.map((Debt d) => d.toMap()).toList(),
    'recurring': s.recurring.map((RecurringRule r) => r.toMap()).toList(),
  });
}

/// Reads a snapshot back. Throws [FormatException] when the text is not a
/// Lobby Ledger backup.
BackupSnapshot parseBackupJson(String text) {
  final dynamic decoded = jsonDecode(text);
  if (decoded is! Map) {
    throw const FormatException('Not a Lobby Ledger backup');
  }
  final Map<String, dynamic> map = Map<String, dynamic>.from(decoded);
  if (map['format'] != kBackupFormat) {
    throw const FormatException('Not a Lobby Ledger backup');
  }
  return BackupSnapshot(
    exportedAt: (map['exported_at'] as num?)?.toInt() ?? 0,
    accounts: _maps(map['accounts'] as List<dynamic>?).map(Account.fromMap).toList(),
    categories: _maps(map['categories'] as List<dynamic>?).map(Category.fromMap).toList(),
    transactions: _maps(map['transactions'] as List<dynamic>?).map(LedgerTx.fromMap).toList(),
    budgets: _maps(map['budgets'] as List<dynamic>?).map(Budget.fromMap).toList(),
    debts: _maps(map['debts'] as List<dynamic>?).map(Debt.fromMap).toList(),
    recurring: _maps(map['recurring'] as List<dynamic>?).map(RecurringRule.fromMap).toList(),
  );
}
