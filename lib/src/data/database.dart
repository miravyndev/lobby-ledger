// Opens the local SQLite database and creates the schema on first run.
// Storage is entirely on the phone; there is no server and no network call.

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class LedgerDatabase {
  static const String fileName = 'lobby_ledger.db';
  static const int schemaVersion = 2;

  static Future<Database> open() async {
    final String dir = await getDatabasesPath();
    final String path = p.join(dir, fileName);
    return openDatabase(
      path,
      version: schemaVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        builtin_key TEXT,
        type TEXT NOT NULL,
        icon_key TEXT NOT NULL,
        color INTEGER NOT NULL,
        opening_balance INTEGER NOT NULL DEFAULT 0,
        archived INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        builtin_key TEXT,
        kind TEXT NOT NULL,
        icon_key TEXT NOT NULL,
        color INTEGER NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        archived INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        account_id INTEGER NOT NULL,
        category_id INTEGER,
        transfer_account_id INTEGER,
        amount INTEGER NOT NULL,
        currency TEXT NOT NULL DEFAULT 'IRR',
        fx_rate REAL NOT NULL DEFAULT 1,
        amount_rial INTEGER NOT NULL,
        date TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        payee TEXT NOT NULL DEFAULT '',
        tags TEXT NOT NULL DEFAULT '',
        recurring_id INTEGER,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_transactions_date ON transactions(date)');
    await db.execute('CREATE INDEX idx_transactions_category ON transactions(category_id)');
    await db.execute('CREATE INDEX idx_transactions_account ON transactions(account_id)');
    await db.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL,
        amount_rial INTEGER NOT NULL,
        period TEXT NOT NULL DEFAULT 'monthly',
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE debts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        person TEXT NOT NULL,
        direction TEXT NOT NULL,
        amount_rial INTEGER NOT NULL,
        paid_rial INTEGER NOT NULL DEFAULT 0,
        due_date TEXT,
        note TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        closed INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE recurring (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        account_id INTEGER NOT NULL,
        category_id INTEGER,
        transfer_account_id INTEGER,
        amount INTEGER NOT NULL,
        currency TEXT NOT NULL DEFAULT 'IRR',
        fx_rate REAL NOT NULL DEFAULT 1,
        note TEXT NOT NULL DEFAULT '',
        payee TEXT NOT NULL DEFAULT '',
        tags TEXT NOT NULL DEFAULT '',
        frequency TEXT NOT NULL DEFAULT 'monthly',
        interval INTEGER NOT NULL DEFAULT 1,
        next_date TEXT NOT NULL,
        active INTEGER NOT NULL DEFAULT 1,
        last_run TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  static Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE accounts ADD COLUMN builtin_key TEXT');
      await db.execute('ALTER TABLE categories ADD COLUMN builtin_key TEXT');
    }
  }
}
