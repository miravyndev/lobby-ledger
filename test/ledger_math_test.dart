// The arithmetic of the ledger: balances, totals, budgets, categories,
// debts, recurring rules and search.

import 'package:flutter_test/flutter_test.dart';
import 'package:lobby_ledger/src/data/models.dart';
import 'package:lobby_ledger/src/domain/ledger_math.dart';

Account _account(int id, {String name = 'Account', int opening = 0, bool archived = false}) {
  return Account(
    id: id,
    name: name,
    type: 'cash',
    iconKey: 'cash',
    color: 0xFFFFB547,
    openingBalance: opening,
    archived: archived,
  );
}

LedgerTx _tx({
  int? id,
  required String kind,
  required int accountId,
  int? categoryId,
  int? transferAccountId,
  required int amountRial,
  required String date,
  String note = '',
  String payee = '',
  String tags = '',
}) {
  return LedgerTx(
    id: id,
    kind: kind,
    accountId: accountId,
    categoryId: categoryId,
    transferAccountId: transferAccountId,
    amount: amountRial,
    currency: 'IRR',
    fxRate: 1,
    amountRial: amountRial,
    date: date,
    note: note,
    payee: payee,
    tags: tags,
  );
}

void main() {
  group('account balances', () {
    final List<Account> accounts = <Account>[
      _account(1, name: 'Cash', opening: 500000),
      _account(2, name: 'Bank', opening: 10000000),
      _account(3, name: 'Old wallet', opening: 7000000, archived: true),
    ];
    final List<LedgerTx> txs = <LedgerTx>[
      _tx(kind: 'income', accountId: 1, amountRial: 2000000, date: '2026-12-05'),
      _tx(kind: 'expense', accountId: 1, categoryId: 10, amountRial: 300000, date: '2026-12-10'),
      _tx(kind: 'transfer', accountId: 1, transferAccountId: 2, amountRial: 1000000, date: '2026-12-15'),
      _tx(kind: 'expense', accountId: 2, categoryId: 11, amountRial: 250000, date: '2026-12-16'),
    ];

    test('income adds, expense subtracts, transfer moves money', () {
      expect(accountBalance(accounts[0], txs), 500000 + 2000000 - 300000 - 1000000);
      expect(accountBalance(accounts[1], txs), 10000000 + 1000000 - 250000);
    });

    test('an account with no id only has its opening balance', () {
      expect(accountBalance(_account(1, opening: 1234), <LedgerTx>[]), 1234);
      const Account unsaved = Account(name: 'New', type: 'cash', iconKey: 'cash', color: 0, openingBalance: 4200);
      expect(accountBalance(unsaved, txs), 4200);
    });

    test('balancesByAccount covers every saved account', () {
      final Map<int, int> balances = balancesByAccount(accounts, txs);
      expect(balances.length, 3);
      expect(balances[1], 1200000);
      expect(balances[2], 10750000);
      expect(balances[3], 7000000);
    });

    test('totalBalance skips archived accounts', () {
      expect(totalBalance(accounts, txs), 1200000 + 10750000);
    });

    test('transfers to the same account cancel out', () {
      final List<LedgerTx> weird = <LedgerTx>[
        _tx(kind: 'transfer', accountId: 1, transferAccountId: 1, amountRial: 5000, date: '2026-12-01'),
      ];
      expect(accountBalance(accounts[0], weird), 500000);
    });
  });

  group('totals between dates', () {
    final List<LedgerTx> txs = <LedgerTx>[
      _tx(kind: 'income', accountId: 1, amountRial: 2000000, date: '2026-12-01'),
      _tx(kind: 'expense', accountId: 1, categoryId: 10, amountRial: 300000, date: '2026-12-10'),
      _tx(kind: 'transfer', accountId: 1, transferAccountId: 2, amountRial: 1000000, date: '2026-12-15'),
      _tx(kind: 'expense', accountId: 1, categoryId: 10, amountRial: 200000, date: '2026-12-31'),
      _tx(kind: 'expense', accountId: 1, categoryId: 10, amountRial: 50000, date: '2027-01-01'),
      _tx(kind: 'income', accountId: 1, amountRial: 100000, date: '2026-11-30'),
    ];

    test('start is inclusive, end is exclusive, transfers are ignored', () {
      final Totals t = totalsBetween(txs, '2026-12-01', '2027-01-01');
      expect(t.incomeRial, 2000000);
      expect(t.expenseRial, 500000);
      expect(t.netRial, 1500000);
    });

    test('monthTotals works on the Gregorian month', () {
      final Totals t = monthTotals(txs, DateTime(2026, 12, 18));
      expect(t.incomeRial, 2000000);
      expect(t.expenseRial, 500000);
    });

    test('yearTotals spans January to December', () {
      final Totals t = yearTotals(txs, 2026);
      expect(t.incomeRial, 2100000);
      expect(t.expenseRial, 500000);
      expect(t.netRial, 1600000);
    });

    test('an empty ledger totals zero', () {
      final Totals t = totalsBetween(<LedgerTx>[], '2026-01-01', '2027-01-01');
      expect(t.incomeRial, 0);
      expect(t.expenseRial, 0);
      expect(t.netRial, 0);
    });
  });

  group('budgets', () {
    final List<LedgerTx> txs = <LedgerTx>[
      _tx(kind: 'expense', accountId: 1, categoryId: 10, amountRial: 300000, date: '2026-12-10'),
      _tx(kind: 'expense', accountId: 1, categoryId: 10, amountRial: 200000, date: '2026-12-31'),
      _tx(kind: 'expense', accountId: 1, categoryId: 10, amountRial: 900000, date: '2027-01-02'),
      _tx(kind: 'expense', accountId: 1, categoryId: 11, amountRial: 700000, date: '2026-12-12'),
      _tx(kind: 'income', accountId: 1, categoryId: 10, amountRial: 5000000, date: '2026-12-01'),
    ];

    test('spentForBudget counts only this month, this category, expenses only', () {
      const Budget budget = Budget(id: 1, categoryId: 10, amountRial: 1000000);
      expect(spentForBudget(budget, txs, DateTime(2026, 12, 1)), 500000);
    });

    test('budgetProgress reports what is left and the ratio', () {
      const Budget budget = Budget(id: 1, categoryId: 10, amountRial: 1000000);
      final BudgetProgress p = budgetProgress(budget, txs, DateTime(2026, 12, 18));
      expect(p.spentRial, 500000);
      expect(p.limitRial, 1000000);
      expect(p.remainingRial, 500000);
      expect(p.isOver, isFalse);
      expect(p.ratio, closeTo(0.5, 1e-9));
    });

    test('an over-spent budget shows the overshoot', () {
      const Budget budget = Budget(id: 1, categoryId: 10, amountRial: 400000);
      final BudgetProgress p = budgetProgress(budget, txs, DateTime(2026, 12, 18));
      expect(p.isOver, isTrue);
      expect(p.remainingRial, -100000);
      expect(p.ratio, closeTo(1.25, 1e-9));
    });

    test('a budget with a zero limit never divides by zero', () {
      const Budget budget = Budget(id: 1, categoryId: 10, amountRial: 0);
      final BudgetProgress p = budgetProgress(budget, txs, DateTime(2026, 12, 18));
      expect(p.ratio, 0);
      expect(p.isOver, isTrue);
    });
  });

  group('category totals', () {
    final List<LedgerTx> txs = <LedgerTx>[
      _tx(kind: 'expense', accountId: 1, categoryId: 10, amountRial: 300000, date: '2026-12-10'),
      _tx(kind: 'expense', accountId: 1, categoryId: 10, amountRial: 200000, date: '2026-12-11'),
      _tx(kind: 'expense', accountId: 1, categoryId: 11, amountRial: 700000, date: '2026-12-12'),
      _tx(kind: 'expense', accountId: 1, amountRial: 90000, date: '2026-12-13'),
      _tx(kind: 'income', accountId: 1, categoryId: 10, amountRial: 5000000, date: '2026-12-01'),
      _tx(kind: 'expense', accountId: 1, categoryId: 12, amountRial: 800000, date: '2027-01-05'),
    ];

    test('sums per category, largest first, null categories skipped', () {
      final List<CategoryTotal> list = categoryTotals(
        txs,
        kind: 'expense',
        fromKey: '2026-12-01',
        toKey: '2027-01-01',
      );
      expect(list.length, 2);
      expect(list[0].categoryId, 11);
      expect(list[0].totalRial, 700000);
      expect(list[1].categoryId, 10);
      expect(list[1].totalRial, 500000);
    });

    test('income totals are kept apart', () {
      final List<CategoryTotal> list = categoryTotals(
        txs,
        kind: 'income',
        fromKey: '2026-12-01',
        toKey: '2027-01-01',
      );
      expect(list.length, 1);
      expect(list[0].categoryId, 10);
      expect(list[0].totalRial, 5000000);
    });
  });

  group('month series', () {
    final List<LedgerTx> txs = <LedgerTx>[
      _tx(kind: 'income', accountId: 1, amountRial: 100000, date: '2026-11-30'),
      _tx(kind: 'income', accountId: 1, amountRial: 2000000, date: '2026-12-01'),
      _tx(kind: 'expense', accountId: 1, categoryId: 10, amountRial: 500000, date: '2026-12-10'),
    ];

    test('lastMonths returns the requested months, oldest first', () {
      final List<MonthPoint> points = lastMonths(txs, DateTime(2026, 12, 1), 3);
      expect(points.length, 3);
      expect(points[0].year, 2026);
      expect(points[0].month, 10);
      expect(points[0].incomeRial, 0);
      expect(points[0].expenseRial, 0);
      expect(points[1].month, 11);
      expect(points[1].incomeRial, 100000);
      expect(points[1].expenseRial, 0);
      expect(points[2].month, 12);
      expect(points[2].incomeRial, 2000000);
      expect(points[2].expenseRial, 500000);
    });

    test('lastMonths rolls across the new year', () {
      final List<MonthPoint> points = lastMonths(txs, DateTime(2027, 1, 1), 2);
      expect(points[0].year, 2026);
      expect(points[0].month, 12);
      expect(points[1].year, 2027);
      expect(points[1].month, 1);
    });
  });

  group('debts', () {
    const List<Debt> debts = <Debt>[
      Debt(person: 'Sara', direction: 'owed_to_me', amountRial: 500000, paidRial: 100000),
      Debt(person: 'Reza', direction: 'i_owe', amountRial: 800000),
      Debt(person: 'Old', direction: 'owed_to_me', amountRial: 99000, closed: true),
      Debt(person: 'Done', direction: 'i_owe', amountRial: 100000, paidRial: 100000),
      Debt(person: 'Ali', direction: 'owed_to_me', amountRial: 250000),
    ];

    test('debtTotals leaves out settled and fully paid debts', () {
      final DebtTotals t = debtTotals(debts);
      expect(t.owedToMeRial, 650000);
      expect(t.iOweRial, 800000);
      expect(t.netRial, -150000);
    });

    test('remainingRial subtracts what was paid', () {
      expect(debts[0].remainingRial, 400000);
      expect(debts[3].remainingRial, 0);
    });
  });

  group('recurring rules', () {
    RecurringRule rule({
      String frequency = 'monthly',
      int interval = 1,
      String nextDate = '2026-10-15',
      bool active = true,
      String kind = 'expense',
      int amount = 50000,
      String currency = 'IRT',
      double fxRate = 1,
    }) {
      return RecurringRule(
        id: 7,
        kind: kind,
        accountId: 1,
        categoryId: 2,
        amount: amount,
        currency: currency,
        fxRate: fxRate,
        frequency: frequency,
        interval: interval,
        nextDate: nextDate,
        active: active,
        note: 'Rent',
      );
    }

    test('advanceDate steps daily, weekly, monthly and yearly', () {
      expect(advanceDate(DateTime(2026, 12, 18), 'daily', 3), DateTime(2026, 12, 21));
      expect(advanceDate(DateTime(2026, 12, 18), 'weekly', 2), DateTime(2027, 1, 1));
      expect(advanceDate(DateTime(2026, 1, 31), 'monthly', 1), DateTime(2026, 2, 28));
      expect(advanceDate(DateTime(2026, 3, 21), 'yearly', 2), DateTime(2028, 3, 21));
    });

    test('a zero interval behaves like one', () {
      expect(advanceDate(DateTime(2026, 12, 18), 'daily', 0), DateTime(2026, 12, 19));
    });

    test('dueDatesFor lists every due date up to today, inclusive', () {
      final List<DateTime> due = dueDatesFor(rule(), DateTime(2026, 12, 18));
      expect(due, <DateTime>[DateTime(2026, 10, 15), DateTime(2026, 11, 15), DateTime(2026, 12, 15)]);
    });

    test('a paused rule is never due and a future one is not yet', () {
      expect(dueDatesFor(rule(active: false), DateTime(2026, 12, 18)), isEmpty);
      expect(dueDatesFor(rule(nextDate: '2026-12-19'), DateTime(2026, 12, 18)), isEmpty);
      expect(dueDatesFor(rule(nextDate: ''), DateTime(2026, 12, 18)), isEmpty);
    });

    test('the guard caps runaway catch-ups', () {
      final List<DateTime> due = dueDatesFor(
        rule(frequency: 'daily', nextDate: '2026-12-16'),
        DateTime(2026, 12, 18),
      );
      expect(due.length, 3);
      final List<DateTime> capped = dueDatesFor(
        rule(frequency: 'daily', nextDate: '2020-01-01'),
        DateTime(2026, 12, 18),
        maxOccurrences: 5,
      );
      expect(capped.length, 5);
    });

    test('materializeRecurring turns due dates into transactions in Rial', () {
      final List<LedgerTx> txs = materializeRecurring(rule(), DateTime(2026, 12, 18), nowMs: 1234);
      expect(txs.length, 3);
      expect(txs.first.kind, 'expense');
      expect(txs.first.accountId, 1);
      expect(txs.first.categoryId, 2);
      expect(txs.first.amount, 50000);
      expect(txs.first.currency, 'IRT');
      expect(txs.first.amountRial, 500000);
      expect(txs.first.date, '2026-10-15');
      expect(txs.first.recurringId, 7);
      expect(txs.first.createdAt, 1234);
      expect(txs.last.date, '2026-12-15');
      expect(rialForRule(rule()), 500000);
    });
  });

  group('search', () {
    final LedgerTx tx = _tx(
      kind: 'expense',
      accountId: 1,
      categoryId: 3,
      amountRial: 150000,
      date: '2026-12-18',
      note: 'Lunch with Sara',
      payee: 'Cafe Naderi',
      tags: 'work, lunch',
    );

    test('matches note, payee, tags and date, case-insensitively', () {
      expect(matchesQuery(tx, 'sara'), isTrue);
      expect(matchesQuery(tx, 'CAFE'), isTrue);
      expect(matchesQuery(tx, 'work'), isTrue);
      expect(matchesQuery(tx, '2026-12'), isTrue);
      expect(matchesQuery(tx, 'nothing here'), isFalse);
      expect(matchesQuery(tx, '   '), isTrue);
    });

    test('looks up account and category names when given', () {
      String categoryName(int? id) => id == 3 ? 'Food' : '';
      String accountName(int id) => id == 1 ? 'Cash' : '';
      expect(matchesQuery(tx, 'food', categoryName: categoryName, accountName: accountName), isTrue);
      expect(matchesQuery(tx, 'cash', categoryName: categoryName, accountName: accountName), isTrue);
      expect(matchesQuery(tx, 'bank', categoryName: categoryName, accountName: accountName), isFalse);
    });

    test('tagList splits and trims the tags', () {
      expect(tx.tagList, <String>['work', 'lunch']);
      expect(_tx(kind: 'expense', accountId: 1, amountRial: 1, date: '2026-01-01').tagList, isEmpty);
    });
  });
}
