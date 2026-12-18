// The arithmetic of the ledger, kept as pure functions over the loaded lists.
// No database, no widgets: every rule the app uses to add up money lives here
// and is covered by test/ledger_math_test.dart.

import '../data/models.dart';
import 'date_utils.dart';
import 'money.dart';

class Totals {
  const Totals({required this.incomeRial, required this.expenseRial});

  final int incomeRial;
  final int expenseRial;

  int get netRial => incomeRial - expenseRial;
}

class BudgetProgress {
  const BudgetProgress({
    required this.budget,
    required this.spentRial,
    required this.limitRial,
  });

  final Budget budget;
  final int spentRial;
  final int limitRial;

  int get remainingRial => limitRial - spentRial;

  bool get isOver => spentRial > limitRial;

  /// 0..1+ share of the limit spent; 0 when the limit is not set.
  double get ratio => limitRial <= 0 ? 0 : spentRial / limitRial;
}

class CategoryTotal {
  const CategoryTotal({required this.categoryId, required this.totalRial});

  final int categoryId;
  final int totalRial;
}

class MonthPoint {
  const MonthPoint({
    required this.year,
    required this.month,
    required this.incomeRial,
    required this.expenseRial,
  });

  final int year;
  final int month;
  final int incomeRial;
  final int expenseRial;
}

class DebtTotals {
  const DebtTotals({required this.owedToMeRial, required this.iOweRial});

  final int owedToMeRial;
  final int iOweRial;

  int get netRial => owedToMeRial - iOweRial;
}

/// Balance of one account in Rial: opening balance, plus income into it, minus
/// expenses from it, minus transfers out, plus transfers in.
int accountBalance(Account account, List<LedgerTx> transactions) {
  int balance = account.openingBalance;
  final int? id = account.id;
  if (id == null) {
    return balance;
  }
  for (final LedgerTx tx in transactions) {
    if (tx.kind == 'income') {
      if (tx.accountId == id) {
        balance += tx.amountRial;
      }
    } else if (tx.kind == 'expense') {
      if (tx.accountId == id) {
        balance -= tx.amountRial;
      }
    } else if (tx.kind == 'transfer') {
      if (tx.accountId == id) {
        balance -= tx.amountRial;
      }
      if (tx.transferAccountId == id) {
        balance += tx.amountRial;
      }
    }
  }
  return balance;
}

/// Balances for every account, keyed by account id.
Map<int, int> balancesByAccount(List<Account> accounts, List<LedgerTx> transactions) {
  final Map<int, int> out = <int, int>{};
  for (final Account a in accounts) {
    final int? id = a.id;
    if (id != null) {
      out[id] = accountBalance(a, transactions);
    }
  }
  return out;
}

/// Sum of every account balance.
int totalBalance(List<Account> accounts, List<LedgerTx> transactions) {
  int total = 0;
  for (final Account a in accounts) {
    if (!a.archived) {
      total += accountBalance(a, transactions);
    }
  }
  return total;
}

bool _inRange(LedgerTx tx, String fromKey, String toKey) {
  return tx.date.compareTo(fromKey) >= 0 && tx.date.compareTo(toKey) < 0;
}

/// Income and expense between two date keys: [fromKey] inclusive, [toKey]
/// exclusive. Transfers move money between the user's own accounts and are
/// never counted as income or expense.
Totals totalsBetween(List<LedgerTx> transactions, String fromKey, String toKey) {
  int income = 0;
  int expense = 0;
  for (final LedgerTx tx in transactions) {
    if (!_inRange(tx, fromKey, toKey)) {
      continue;
    }
    if (tx.kind == 'income') {
      income += tx.amountRial;
    } else if (tx.kind == 'expense') {
      expense += tx.amountRial;
    }
  }
  return Totals(incomeRial: income, expenseRial: expense);
}

/// Income and expense for the Gregorian month [month] falls in.
Totals monthTotals(List<LedgerTx> transactions, DateTime month) {
  return totalsBetween(transactions, dateKey(monthStart(month)), dateKey(nextMonthStart(month)));
}

/// Income and expense for the Gregorian year [year].
Totals yearTotals(List<LedgerTx> transactions, int year) {
  return totalsBetween(transactions, dateKey(DateTime(year, 1, 1)), dateKey(DateTime(year + 1, 1, 1)));
}

/// Spent so far in [month] for a budget's category.
int spentForBudget(Budget budget, List<LedgerTx> transactions, DateTime month) {
  int spent = 0;
  for (final LedgerTx tx in transactions) {
    if (tx.kind != 'expense' || tx.categoryId != budget.categoryId) {
      continue;
    }
    if (_inRange(tx, dateKey(monthStart(month)), dateKey(nextMonthStart(month)))) {
      spent += tx.amountRial;
    }
  }
  return spent;
}

BudgetProgress budgetProgress(Budget budget, List<LedgerTx> transactions, DateTime month) {
  return BudgetProgress(
    budget: budget,
    spentRial: spentForBudget(budget, transactions, month),
    limitRial: budget.amountRial,
  );
}

/// Totals per category for one kind ('expense' or 'income') between two date
/// keys, largest first.
List<CategoryTotal> categoryTotals(
  List<LedgerTx> transactions, {
  required String kind,
  required String fromKey,
  required String toKey,
}) {
  final Map<int, int> sums = <int, int>{};
  for (final LedgerTx tx in transactions) {
    if (tx.kind != kind) {
      continue;
    }
    if (!_inRange(tx, fromKey, toKey)) {
      continue;
    }
    final int? categoryId = tx.categoryId;
    if (categoryId == null) {
      continue;
    }
    sums[categoryId] = (sums[categoryId] ?? 0) + tx.amountRial;
  }
  final List<CategoryTotal> list = sums.entries
      .map((MapEntry<int, int> e) => CategoryTotal(categoryId: e.key, totalRial: e.value))
      .toList();
  list.sort((CategoryTotal a, CategoryTotal b) => b.totalRial.compareTo(a.totalRial));
  return list;
}

/// Income and expense for the last [count] Gregorian months ending with the
/// month of [endMonth], oldest first.
List<MonthPoint> lastMonths(List<LedgerTx> transactions, DateTime endMonth, int count) {
  final List<MonthPoint> points = <MonthPoint>[];
  for (int i = count - 1; i >= 0; i--) {
    final DateTime month = DateTime(endMonth.year, endMonth.month - i, 1);
    final Totals t = monthTotals(transactions, month);
    points.add(MonthPoint(
      year: month.year,
      month: month.month,
      incomeRial: t.incomeRial,
      expenseRial: t.expenseRial,
    ));
  }
  return points;
}

/// What is still owed in each direction, leaving out settled debts.
DebtTotals debtTotals(List<Debt> debts) {
  int owedToMe = 0;
  int iOwe = 0;
  for (final Debt d in debts) {
    if (d.closed) {
      continue;
    }
    final int remaining = d.remainingRial;
    if (remaining <= 0) {
      continue;
    }
    if (d.direction == 'owed_to_me') {
      owedToMe += remaining;
    } else {
      iOwe += remaining;
    }
  }
  return DebtTotals(owedToMeRial: owedToMe, iOweRial: iOwe);
}

/// The date of the next occurrence after [date] for a recurring rule.
DateTime advanceDate(DateTime date, String frequency, int interval) {
  final int step = interval < 1 ? 1 : interval;
  if (frequency == 'daily') {
    return DateTime(date.year, date.month, date.day + step);
  }
  if (frequency == 'weekly') {
    return DateTime(date.year, date.month, date.day + step * 7);
  }
  if (frequency == 'yearly') {
    return addMonths(date, step * 12);
  }
  return addMonths(date, step);
}

/// Every date a recurring rule is due on, from its next date up to and
/// including [today]. Empty when it is not due yet or is paused.
List<DateTime> dueDatesFor(RecurringRule rule, DateTime today, {int maxOccurrences = 120}) {
  final List<DateTime> due = <DateTime>[];
  if (!rule.active || rule.nextDate.isEmpty) {
    return due;
  }
  DateTime cursor = parseDateKey(rule.nextDate);
  final DateTime limit = dayStart(today);
  int guard = 0;
  while (!cursor.isAfter(limit) && guard < maxOccurrences) {
    due.add(cursor);
    cursor = advanceDate(cursor, rule.frequency, rule.interval);
    guard++;
  }
  return due;
}

/// One transaction per due date of [rule], each stamped with the rule's id so
/// they can be traced back to it.
List<LedgerTx> materializeRecurring(RecurringRule rule, DateTime today, {int nowMs = 0}) {
  final List<DateTime> dates = dueDatesFor(rule, today);
  return dates
      .map((DateTime d) => LedgerTx(
            kind: rule.kind,
            accountId: rule.accountId,
            categoryId: rule.categoryId,
            transferAccountId: rule.transferAccountId,
            amount: rule.amount,
            currency: rule.currency,
            fxRate: rule.fxRate,
            amountRial: rialFromMinor(rule.amount, currencyByCode(rule.currency), rule.fxRate),
            date: dateKey(d),
            note: rule.note,
            payee: rule.payee,
            tags: rule.tags,
            recurringId: rule.id,
            createdAt: nowMs,
            updatedAt: nowMs,
          ))
      .toList();
}

/// Rial value of a recurring rule's amount, computed with its currency rate.
int rialForRule(RecurringRule rule) {
  return rialFromMinor(rule.amount, currencyByCode(rule.currency), rule.fxRate);
}

/// Free-text search across note, payee, tags and the names looked up through
/// [categoryName] and [accountName].
bool matchesQuery(
  LedgerTx tx,
  String query, {
  String Function(int? categoryId)? categoryName,
  String Function(int accountId)? accountName,
}) {
  final String q = query.trim().toLowerCase();
  if (q.isEmpty) {
    return true;
  }
  final List<String> haystack = <String>[
    tx.note,
    tx.payee,
    tx.tags,
    categoryName?.call(tx.categoryId) ?? '',
    accountName?.call(tx.accountId) ?? '',
    tx.date,
  ];
  for (final String field in haystack) {
    if (field.toLowerCase().contains(q)) {
      return true;
    }
  }
  return false;
}
