// All SQL lives here. Reads return model objects; writes take them. The
// controller never touches a Database handle directly.

import 'package:sqflite/sqflite.dart';

import '../domain/csv_codec.dart';
import '../domain/date_utils.dart';
import '../domain/ledger_math.dart';
import '../domain/seed.dart';
import 'database.dart';
import 'models.dart';

class LedgerRepository {
  Database? _db;

  Future<Database> _open() async {
    final Database? existing = _db;
    if (existing != null) {
      return existing;
    }
    final Database opened = await LedgerDatabase.open();
    await _backfillBuiltinKeys(opened);
    _db = opened;
    return opened;
  }

  /// Fills `builtin_key` for rows that predate it (a v0.1.0 database or an
  /// older backup) by matching the stored name against the seed names.
  Future<void> _backfillBuiltinKeys(Database db) async {
    final List<Map<String, Object?>> accounts =
        await db.query('accounts', columns: <String>['id', 'name'], where: 'builtin_key IS NULL');
    for (final Map<String, Object?> row in accounts) {
      final String? key = builtinAccountKeyForName((row['name'] as String?) ?? '');
      if (key != null) {
        await db.update('accounts', <String, Object?>{'builtin_key': key},
            where: 'id = ?', whereArgs: <Object?>[row['id']]);
      }
    }
    final List<Map<String, Object?>> categories = await db.query(
        'categories', columns: <String>['id', 'name', 'kind'], where: 'builtin_key IS NULL');
    for (final Map<String, Object?> row in categories) {
      final String kind = (row['kind'] as String?) ?? 'expense';
      final String? key = builtinCategoryKeyForName(kind, (row['name'] as String?) ?? '');
      if (key != null) {
        await db.update('categories', <String, Object?>{'builtin_key': key},
            where: 'id = ?', whereArgs: <Object?>[row['id']]);
      }
    }
  }

  Future<void> close() async {
    final Database? existing = _db;
    _db = null;
    if (existing != null) {
      await existing.close();
    }
  }

  Future<List<Account>> loadAccounts() async {
    final Database db = await _open();
    final List<Map<String, Object?>> rows =
        await db.query('accounts', orderBy: 'sort_order ASC, id ASC');
    return rows.map(Account.fromMap).toList();
  }

  Future<int> insertAccount(Account account) async {
    final Database db = await _open();
    return db.insert('accounts', account.toMap());
  }

  Future<void> updateAccount(Account account) async {
    final Database db = await _open();
    await db.update('accounts', account.toMap(), where: 'id = ?', whereArgs: <Object?>[account.id]);
  }

  Future<void> deleteAccount(int id) async {
    final Database db = await _open();
    await db.delete('accounts', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<List<Category>> loadCategories() async {
    final Database db = await _open();
    final List<Map<String, Object?>> rows =
        await db.query('categories', orderBy: 'kind ASC, sort_order ASC, id ASC');
    return rows.map(Category.fromMap).toList();
  }

  Future<int> insertCategory(Category category) async {
    final Database db = await _open();
    return db.insert('categories', category.toMap());
  }

  Future<void> updateCategory(Category category) async {
    final Database db = await _open();
    await db.update('categories', category.toMap(), where: 'id = ?', whereArgs: <Object?>[category.id]);
  }

  Future<void> deleteCategory(int id) async {
    final Database db = await _open();
    await db.delete('categories', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<List<LedgerTx>> loadTransactions() async {
    final Database db = await _open();
    final List<Map<String, Object?>> rows =
        await db.query('transactions', orderBy: 'date DESC, id DESC');
    return rows.map(LedgerTx.fromMap).toList();
  }

  Future<int> insertTransaction(LedgerTx tx) async {
    final Database db = await _open();
    return db.insert('transactions', tx.toMap());
  }

  Future<void> updateTransaction(LedgerTx tx) async {
    final Database db = await _open();
    await db.update('transactions', tx.toMap(), where: 'id = ?', whereArgs: <Object?>[tx.id]);
  }

  Future<void> deleteTransaction(int id) async {
    final Database db = await _open();
    await db.delete('transactions', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<List<Budget>> loadBudgets() async {
    final Database db = await _open();
    final List<Map<String, Object?>> rows = await db.query('budgets', orderBy: 'id ASC');
    return rows.map(Budget.fromMap).toList();
  }

  Future<int> insertBudget(Budget budget) async {
    final Database db = await _open();
    return db.insert('budgets', budget.toMap());
  }

  Future<void> updateBudget(Budget budget) async {
    final Database db = await _open();
    await db.update('budgets', budget.toMap(), where: 'id = ?', whereArgs: <Object?>[budget.id]);
  }

  Future<void> deleteBudget(int id) async {
    final Database db = await _open();
    await db.delete('budgets', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<List<Debt>> loadDebts() async {
    final Database db = await _open();
    final List<Map<String, Object?>> rows = await db.query('debts', orderBy: 'closed ASC, id DESC');
    return rows.map(Debt.fromMap).toList();
  }

  Future<int> insertDebt(Debt debt) async {
    final Database db = await _open();
    return db.insert('debts', debt.toMap());
  }

  Future<void> updateDebt(Debt debt) async {
    final Database db = await _open();
    await db.update('debts', debt.toMap(), where: 'id = ?', whereArgs: <Object?>[debt.id]);
  }

  Future<void> deleteDebt(int id) async {
    final Database db = await _open();
    await db.delete('debts', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<List<RecurringRule>> loadRecurring() async {
    final Database db = await _open();
    final List<Map<String, Object?>> rows = await db.query('recurring', orderBy: 'id ASC');
    return rows.map(RecurringRule.fromMap).toList();
  }

  Future<int> insertRecurring(RecurringRule rule) async {
    final Database db = await _open();
    return db.insert('recurring', rule.toMap());
  }

  Future<void> updateRecurring(RecurringRule rule) async {
    final Database db = await _open();
    await db.update('recurring', rule.toMap(), where: 'id = ?', whereArgs: <Object?>[rule.id]);
  }

  Future<void> deleteRecurring(int id) async {
    final Database db = await _open();
    await db.delete('recurring', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<Map<String, String>> loadSettings() async {
    final Database db = await _open();
    final List<Map<String, Object?>> rows = await db.query('settings');
    final Map<String, String> out = <String, String>{};
    for (final Map<String, Object?> row in rows) {
      final String? key = row['key'] as String?;
      final String? value = row['value'] as String?;
      if (key != null && value != null) {
        out[key] = value;
      }
    }
    return out;
  }

  Future<void> setSetting(String key, String value) async {
    final Database db = await _open();
    await db.insert(
      'settings',
      <String, Object?>{'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Inserts every transaction of a recurring rule that has come due by
  /// [today] and moves the rule's next date forward. Returns how many
  /// transactions were created.
  Future<int> applyDueRecurring(DateTime today) async {
    final Database db = await _open();
    final List<RecurringRule> rules = await loadRecurring();
    int created = 0;
    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final RecurringRule rule in rules) {
      final List<DateTime> dates = dueDatesFor(rule, today);
      if (dates.isEmpty || rule.id == null) {
        continue;
      }
      final List<LedgerTx> txs = materializeRecurring(rule, today, nowMs: nowMs);
      final DateTime next = advanceDate(dates.last, rule.frequency, rule.interval);
      await db.transaction((Transaction txn) async {
        for (final LedgerTx tx in txs) {
          await txn.insert('transactions', tx.toMap());
          created++;
        }
        await txn.update(
          'recurring',
          <String, Object?>{'next_date': dateKey(next), 'last_run': dateKey(dates.last)},
          where: 'id = ?',
          whereArgs: <Object?>[rule.id],
        );
      });
    }
    return created;
  }

  /// Replaces every user table with the contents of a decrypted backup,
  /// keeping ids so transactions still point at the right accounts and
  /// categories. Settings (language, PIN) are left alone.
  Future<void> replaceAll(BackupSnapshot snapshot) async {
    final Database db = await _open();
    await db.transaction((Transaction txn) async {
      await txn.delete('transactions');
      await txn.delete('budgets');
      await txn.delete('debts');
      await txn.delete('recurring');
      await txn.delete('categories');
      await txn.delete('accounts');
      for (final Account a in snapshot.accounts) {
        await txn.insert('accounts', a.toMap());
      }
      for (final Category c in snapshot.categories) {
        await txn.insert('categories', c.toMap());
      }
      for (final LedgerTx t in snapshot.transactions) {
        await txn.insert('transactions', t.toMap());
      }
      for (final Budget b in snapshot.budgets) {
        await txn.insert('budgets', b.toMap());
      }
      for (final Debt d in snapshot.debts) {
        await txn.insert('debts', d.toMap());
      }
      for (final RecurringRule r in snapshot.recurring) {
        await txn.insert('recurring', r.toMap());
      }
    });
    await _backfillBuiltinKeys(db);
  }
}
