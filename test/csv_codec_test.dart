// CSV encoding, parsing and the transactions sheet that goes in and out.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lobby_ledger/src/data/models.dart';
import 'package:lobby_ledger/src/domain/csv_codec.dart';
import 'package:lobby_ledger/src/domain/money.dart';

void main() {
  group('CsvCodec', () {
    test('round trips fields with commas, quotes and newlines', () {
      final List<List<String>> rows = <List<String>>[
        <String>['date', 'note', 'amount'],
        <String>['2026-12-18', 'Lunch, with "Sara"', '120000'],
        <String>['2026-12-19', 'line one\nline two', '5000'],
        <String>['2026-12-20', '', '0'],
      ];
      final String encoded = CsvCodec.encode(rows);
      expect(encoded.contains('"Lunch, with ""Sara"""'), isTrue);
      expect(encoded.endsWith('\r\n'), isTrue);
      final List<List<String>> back = CsvCodec.parse(encoded);
      expect(back.length, rows.length);
      for (int i = 0; i < rows.length; i++) {
        expect(back[i], rows[i], reason: 'row $i');
      }
    });

    test('drops a UTF-8 BOM and reads comma and CRLF endings', () {
      final List<List<String>> rows = CsvCodec.parse('\uFEFFa,b\r\n1,2\r\n');
      expect(rows, <List<String>>[
        <String>['a', 'b'],
        <String>['1', '2'],
      ]);
    });

    test('handles the last row without a trailing newline', () {
      final List<List<String>> rows = CsvCodec.parse('a,b\n1,2');
      expect(rows.length, 2);
      expect(rows[1], <String>['1', '2']);
    });

    test('skips blank lines', () {
      final List<List<String>> rows = CsvCodec.parse('a,b\n\n1,2\n');
      expect(rows.length, 2);
    });

    test('empty input gives no rows', () {
      expect(CsvCodec.parse(''), isEmpty);
    });

    test('quoted empty fields stay as empty strings', () {
      final String encoded = CsvCodec.encode(<List<String>>[
        <String>['a', 'b', 'c'],
      ]);
      final List<List<String>> back = CsvCodec.parse('"a","","c"\r\n');
      expect(back.first, <String>['a', '', 'c']);
      expect(encoded, 'a,b,c\r\n');
    });
  });

  group('exportTransactionsCsv', () {
    final Map<int, Account> accounts = <int, Account>{
      1: const Account(id: 1, name: 'Wallet', type: 'wallet', iconKey: 'wallet', color: 0),
      2: const Account(id: 2, name: 'Bank', type: 'bank', iconKey: 'bank', color: 0),
    };
    final Map<int, Category> categories = <int, Category>{
      10: const Category(id: 10, name: 'Food, drinks', kind: 'expense', iconKey: 'restaurant', color: 0),
      11: const Category(id: 11, name: 'Salary', kind: 'income', iconKey: 'payments', color: 0),
    };
    final List<LedgerTx> txs = <LedgerTx>[
      const LedgerTx(
        id: 1,
        kind: 'expense',
        accountId: 1,
        categoryId: 10,
        amount: 250000,
        currency: 'IRT',
        fxRate: 10,
        amountRial: 2500000,
        date: '2026-12-18',
        note: 'Lunch, with "Sara"',
        payee: 'Cafe',
        tags: 'work, food',
      ),
      const LedgerTx(
        id: 2,
        kind: 'transfer',
        accountId: 2,
        transferAccountId: 1,
        amount: 1000000,
        currency: 'IRT',
        fxRate: 10,
        amountRial: 10000000,
        date: '2026-12-15',
      ),
      const LedgerTx(
        id: 3,
        kind: 'income',
        accountId: 2,
        categoryId: 11,
        amount: 100,
        currency: 'USD',
        fxRate: 60000,
        amountRial: 6000000,
        date: '2026-12-01',
        note: 'December pay',
      ),
    ];

    test('header is the documented column list', () {
      expect(kCsvHeader.first, 'date');
      expect(kCsvHeader.length, 12);
      expect(kCsvHeader.contains('amount_rial'), isTrue);
      expect(kCsvHeader.contains('to_account'), isTrue);
    });

    test('rows are sorted by date and carry names and amounts', () {
      final String csv = exportTransactionsCsv(txs, accounts, categories);
      final List<List<String>> rows = CsvCodec.parse(csv);
      expect(rows.length, 4);
      expect(rows[0], kCsvHeader);
      expect(rows[1][0], '2026-12-01');
      expect(rows[1][1], 'income');
      expect(rows[1][2], '1.00');
      expect(rows[1][3], 'USD');
      expect(rows[1][4], '60000');
      expect(rows[1][5], '6000000');
      expect(rows[1][6], 'Bank');
      expect(rows[1][7], 'Salary');
      expect(rows[2][0], '2026-12-15');
      expect(rows[2][1], 'transfer');
      expect(rows[2][8], 'Wallet');
      expect(rows[3][0], '2026-12-18');
      expect(rows[3][2], '250000');
      expect(rows[3][4], '10');
      expect(rows[3][7], 'Food, drinks');
      expect(rows[3][9], 'Lunch, with "Sara"');
      expect(rows[3][11], 'work, food');
    });

    test('TRY rows keep two decimals and name resolvers localize built-ins', () {
      const LedgerTx tx = LedgerTx(
        kind: 'expense',
        accountId: 1,
        categoryId: 10,
        amount: 1050,
        currency: 'TRY',
        fxRate: 2000,
        amountRial: 21000,
        date: '2026-12-18',
      );
      const Map<int, Account> acc = <int, Account>{
        1: Account(id: 1, name: 'نقدی', builtinKey: 'cash', type: 'cash', iconKey: 'cash', color: 0),
      };
      const Map<int, Category> cats = <int, Category>{
        10: Category(id: 10, name: 'خوراک', builtinKey: 'food', kind: 'expense', iconKey: 'food', color: 0),
      };
      final String csv = exportTransactionsCsv(
        <LedgerTx>[tx],
        acc,
        cats,
        accountName: (Account a) => a.builtinKey == 'cash' ? 'Cash' : a.name,
        categoryName: (Category c) => c.builtinKey == 'food' ? 'Food' : c.name,
      );
      final List<List<String>> rows = CsvCodec.parse(csv);
      expect(rows.length, 2);
      expect(rows[1][2], '10.50');
      expect(rows[1][3], 'TRY');
      expect(rows[1][4], '2000');
      expect(rows[1][5], '21000');
      expect(rows[1][6], 'Cash');
      expect(rows[1][7], 'Food');
    });

    test('parseTransactionsCsv reads the export back', () {
      final String csv = exportTransactionsCsv(txs, accounts, categories);
      final List<CsvTxRow> rows = parseTransactionsCsv(csv);
      expect(rows.length, 3);
      final CsvTxRow first = rows.first;
      expect(first.date, '2026-12-01');
      expect(first.kind, 'income');
      expect(first.amountText, '1.00');
      expect(first.currency, 'USD');
      expect(first.amountRialText, '6000000');
      expect(first.accountName, 'Bank');
      expect(first.categoryName, 'Salary');
      final CsvTxRow last = rows.last;
      expect(last.kind, 'expense');
      expect(last.note, 'Lunch, with "Sara"');
      expect(last.tags, 'work, food');
      expect(last.categoryName, 'Food, drinks');
    });
  });

  group('parseTransactionsCsv', () {
    test('accepts columns in any order and ignores unknown ones', () {
      const String csv = 'kind,note,date,amount,extra\r\n'
          'Expense,Coffee,2026-12-18,85000,ignored\r\n';
      final List<CsvTxRow> rows = parseTransactionsCsv(csv);
      expect(rows.length, 1);
      expect(rows.first.kind, 'expense');
      expect(rows.first.note, 'Coffee');
      expect(rows.first.date, '2026-12-18');
      expect(rows.first.amountText, '85000');
    });

    test('skips bad dates, unknown kinds and empty amounts', () {
      const String csv = 'date,kind,amount\n'
          '2026-12-18,expense,1000\n'
          '18/12/2026,expense,1000\n'
          '2026-12-18,refund,1000\n'
          '2026-12-18,expense,\n'
          '2026-12-19,income,2000\n';
      final List<CsvTxRow> rows = parseTransactionsCsv(csv);
      expect(rows.length, 2);
      expect(rows[0].date, '2026-12-18');
      expect(rows[1].kind, 'income');
    });

    test('missing required columns give no rows', () {
      expect(parseTransactionsCsv('date,note\n2026-12-18,hello\n'), isEmpty);
      expect(parseTransactionsCsv(''), isEmpty);
    });

    test('lowercases currency and works without the optional columns', () {
      const String csv = 'date,kind,amount,currency\r\n'
          '2026-12-18,expense,5.50,usd\r\n';
      final List<CsvTxRow> rows = parseTransactionsCsv(csv);
      expect(rows.length, 1);
      expect(rows.first.currency, 'USD');
      expect(rows.first.note, '');
      expect(rows.first.payee, '');
      expect(rows.first.toAccountName, '');
    });
  });

  group('backup JSON', () {
    test('a snapshot survives encode and parse', () {
      final BackupSnapshot snapshot = BackupSnapshot(
        exportedAt: 1734500000000,
        accounts: <Account>[
          const Account(id: 1, name: 'Wallet', type: 'wallet', iconKey: 'wallet', color: 0xFFFFB547, openingBalance: 50000),
          const Account(id: 2, name: 'Bank', type: 'bank', iconKey: 'bank', color: 0xFF60A5FA, archived: true),
        ],
        categories: <Category>[
          const Category(id: 10, name: 'Food', kind: 'expense', iconKey: 'restaurant', color: 0xFFFF7A59),
        ],
        transactions: <LedgerTx>[
          const LedgerTx(
            id: 5,
            kind: 'expense',
            accountId: 1,
            categoryId: 10,
            amount: 120000,
            currency: 'IRT',
            fxRate: 10,
            amountRial: 1200000,
            date: '2026-12-18',
            note: 'Lunch',
            payee: 'Cafe',
            tags: 'food',
            recurringId: 3,
            createdAt: 11,
            updatedAt: 12,
          ),
        ],
        budgets: <Budget>[
          const Budget(id: 4, categoryId: 10, amountRial: 3000000, createdAt: 7),
        ],
        debts: <Debt>[
          const Debt(id: 6, person: 'Sara', direction: 'owed_to_me', amountRial: 900000, paidRial: 100000, dueDate: '2026-12-30', note: 'trip', closed: false),
        ],
        recurring: <RecurringRule>[
          const RecurringRule(id: 3, kind: 'expense', accountId: 1, categoryId: 10, amount: 50000, currency: 'IRT', fxRate: 10, frequency: 'monthly', interval: 1, nextDate: '2027-01-01', lastRun: '2026-12-01'),
        ],
      );
      final String json = encodeBackupJson(snapshot);
      final BackupSnapshot back = parseBackupJson(json);
      expect(back.exportedAt, 1734500000000);
      expect(back.accounts.length, 2);
      expect(back.accounts[0].name, 'Wallet');
      expect(back.accounts[0].builtinKey, isNull);
      expect(back.accounts[0].openingBalance, 50000);
      expect(back.accounts[1].archived, isTrue);
      expect(back.categories.single.name, 'Food');
      final LedgerTx tx = back.transactions.single;
      expect(tx.kind, 'expense');
      expect(tx.amountRial, 1200000);
      expect(tx.note, 'Lunch');
      expect(tx.recurringId, 3);
      expect(tx.updatedAt, 12);
      expect(back.budgets.single.amountRial, 3000000);
      expect(back.debts.single.person, 'Sara');
      expect(back.debts.single.remainingRial, 800000);
      expect(back.debts.single.dueDate, '2026-12-30');
      expect(back.recurring.single.frequency, 'monthly');
      expect(back.recurring.single.lastRun, '2026-12-01');
    });

    test('foreign currency amounts keep their decimals', () {
      const LedgerTx tx = LedgerTx(
        kind: 'expense',
        accountId: 1,
        amount: 1250,
        currency: 'USD',
        fxRate: 60000,
        amountRial: 75000000,
        date: '2026-12-18',
      );
      final BackupSnapshot back = parseBackupJson(encodeBackupJson(BackupSnapshot(
        accounts: <Account>[],
        categories: <Category>[],
        transactions: <LedgerTx>[tx],
        budgets: <Budget>[],
        debts: <Debt>[],
        recurring: <RecurringRule>[],
      )));
      final LedgerTx t = back.transactions.single;
      expect(t.currency, 'USD');
      expect(t.amount, 1250);
      expect(t.fxRate, 60000);
      expect(t.amountRial, 75000000);
    });

    test('rejects text that is not a Lobby Ledger backup', () {
      expect(() => parseBackupJson('{"format":"something-else"}'), throwsFormatException);
      expect(() => parseBackupJson('not json'), throwsFormatException);
      expect(() => parseBackupJson('[]'), throwsFormatException);
    });

    test('amountForCsv writes whole units', () {
      expect(amountForCsv(125000, kIrt), '125000');
      expect(amountForCsv(1250, kUsd), '12.50');
      expect(amountForCsv(1, kUsd), '0.01');
      expect(amountForCsv(1050, kTry), '10.50');
    });
  });

  test('backup json is valid UTF-8 with Persian notes intact', () {
    const LedgerTx tx = LedgerTx(
      kind: 'expense',
      accountId: 1,
      amount: 50000,
      amountRial: 500000,
      date: '2026-12-18',
      note: 'ناهار با سارا',
    );
    final String json = encodeBackupJson(const BackupSnapshot(
      accounts: <Account>[],
      categories: <Category>[],
      transactions: <LedgerTx>[tx],
      budgets: <Budget>[],
      debts: <Debt>[],
      recurring: <RecurringRule>[],
    ));
    final BackupSnapshot back = parseBackupJson(json);
    expect(back.transactions.single.note, 'ناهار با سارا');
    expect(utf8.encode(json).isNotEmpty, isTrue);
  });

  test('builtin keys survive a backup round trip', () {
    const Account account = Account(
      id: 1,
      name: 'نقدی',
      builtinKey: 'cash',
      type: 'cash',
      iconKey: 'cash',
      color: 0,
    );
    const Category category = Category(
      id: 2,
      name: 'خوراک',
      builtinKey: 'food',
      kind: 'expense',
      iconKey: 'food',
      color: 0,
    );
    final BackupSnapshot back = parseBackupJson(encodeBackupJson(const BackupSnapshot(
      accounts: <Account>[account],
      categories: <Category>[category],
      transactions: <LedgerTx>[],
      budgets: <Budget>[],
      debts: <Debt>[],
      recurring: <RecurringRule>[],
    )));
    expect(back.accounts.single.builtinKey, 'cash');
    expect(back.categories.single.builtinKey, 'food');
  });
}
