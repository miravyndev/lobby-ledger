// Plain data classes for every table. Each one maps to and from the SQLite
// row shape in one place so the repository stays boring.

class Account {
  const Account({
    this.id,
    required this.name,
    this.builtinKey,
    required this.type,
    required this.iconKey,
    required this.color,
    this.openingBalance = 0,
    this.archived = false,
    this.sortOrder = 0,
    this.createdAt = 0,
  });

  final int? id;
  final String name;

  /// Stable key for a seeded account (cash, bank, wallet, card); null for a
  /// user-created or renamed one. The UI maps it to the current language.
  final String? builtinKey;

  /// cash, bank, wallet or card.
  final String type;
  final String iconKey;

  /// ARGB colour value picked by the user.
  final int color;

  /// Opening balance in Rial.
  final int openingBalance;
  final bool archived;
  final int sortOrder;
  final int createdAt;

  Account copyWith({
    int? id,
    String? name,
    String? builtinKey,
    String? type,
    String? iconKey,
    int? color,
    int? openingBalance,
    bool? archived,
    int? sortOrder,
    int? createdAt,
  }) {
    return Account(
      id: id ?? this.id,
      name: name ?? this.name,
      builtinKey: builtinKey ?? this.builtinKey,
      type: type ?? this.type,
      iconKey: iconKey ?? this.iconKey,
      color: color ?? this.color,
      openingBalance: openingBalance ?? this.openingBalance,
      archived: archived ?? this.archived,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'name': name,
      'builtin_key': builtinKey,
      'type': type,
      'icon_key': iconKey,
      'color': color,
      'opening_balance': openingBalance,
      'archived': archived ? 1 : 0,
      'sort_order': sortOrder,
      'created_at': createdAt,
    };
  }

  factory Account.fromMap(Map<String, Object?> m) {
    return Account(
      id: (m['id'] as num?)?.toInt(),
      name: (m['name'] as String?) ?? '',
      builtinKey: m['builtin_key'] as String?,
      type: (m['type'] as String?) ?? 'cash',
      iconKey: (m['icon_key'] as String?) ?? 'cash',
      color: (m['color'] as num?)?.toInt() ?? 0xFFFFB547,
      openingBalance: (m['opening_balance'] as num?)?.toInt() ?? 0,
      archived: ((m['archived'] as num?)?.toInt() ?? 0) == 1,
      sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
      createdAt: (m['created_at'] as num?)?.toInt() ?? 0,
    );
  }
}

class Category {
  const Category({
    this.id,
    required this.name,
    this.builtinKey,
    required this.kind,
    required this.iconKey,
    required this.color,
    this.sortOrder = 0,
    this.archived = false,
  });

  final int? id;
  final String name;

  /// Stable key for a seeded category (food, transport, ...); null for a
  /// user-created or renamed one. The UI maps it to the current language.
  final String? builtinKey;

  /// expense or income.
  final String kind;
  final String iconKey;
  final int color;
  final int sortOrder;
  final bool archived;

  Category copyWith({
    int? id,
    String? name,
    String? builtinKey,
    String? kind,
    String? iconKey,
    int? color,
    int? sortOrder,
    bool? archived,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      builtinKey: builtinKey ?? this.builtinKey,
      kind: kind ?? this.kind,
      iconKey: iconKey ?? this.iconKey,
      color: color ?? this.color,
      sortOrder: sortOrder ?? this.sortOrder,
      archived: archived ?? this.archived,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'name': name,
      'builtin_key': builtinKey,
      'kind': kind,
      'icon_key': iconKey,
      'color': color,
      'sort_order': sortOrder,
      'archived': archived ? 1 : 0,
    };
  }

  factory Category.fromMap(Map<String, Object?> m) {
    return Category(
      id: (m['id'] as num?)?.toInt(),
      name: (m['name'] as String?) ?? '',
      builtinKey: m['builtin_key'] as String?,
      kind: (m['kind'] as String?) ?? 'expense',
      iconKey: (m['icon_key'] as String?) ?? 'other',
      color: (m['color'] as num?)?.toInt() ?? 0xFFFFB547,
      sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
      archived: ((m['archived'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}

class LedgerTx {
  const LedgerTx({
    this.id,
    required this.kind,
    required this.accountId,
    this.categoryId,
    this.transferAccountId,
    required this.amount,
    this.currency = 'IRR',
    this.fxRate = 1,
    required this.amountRial,
    required this.date,
    this.note = '',
    this.payee = '',
    this.tags = '',
    this.recurringId,
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  final int? id;

  /// income, expense or transfer.
  final String kind;
  final int accountId;
  final int? categoryId;
  final int? transferAccountId;

  /// The amount in the minor unit of [currency] (whole Toman or Rial, or
  /// cents for dollar/euro/dirham).
  final int amount;
  final String currency;

  /// Rial per one whole unit of [currency] as entered by the user.
  final double fxRate;

  /// [amount] converted to Rial; every total in the app sums this.
  final int amountRial;

  /// yyyy-MM-dd Gregorian date key.
  final String date;
  final String note;
  final String payee;

  /// Comma-separated tags.
  final String tags;
  final int? recurringId;
  final int createdAt;
  final int updatedAt;

  /// Tags split into trimmed, non-empty words.
  List<String> get tagList {
    return tags
        .split(',')
        .map((String t) => t.trim())
        .where((String t) => t.isNotEmpty)
        .toList();
  }

  LedgerTx copyWith({
    int? id,
    String? kind,
    int? accountId,
    int? categoryId,
    int? transferAccountId,
    int? amount,
    String? currency,
    double? fxRate,
    int? amountRial,
    String? date,
    String? note,
    String? payee,
    String? tags,
    int? recurringId,
    int? createdAt,
    int? updatedAt,
  }) {
    return LedgerTx(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      accountId: accountId ?? this.accountId,
      categoryId: categoryId ?? this.categoryId,
      transferAccountId: transferAccountId ?? this.transferAccountId,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      fxRate: fxRate ?? this.fxRate,
      amountRial: amountRial ?? this.amountRial,
      date: date ?? this.date,
      note: note ?? this.note,
      payee: payee ?? this.payee,
      tags: tags ?? this.tags,
      recurringId: recurringId ?? this.recurringId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'kind': kind,
      'account_id': accountId,
      'category_id': categoryId,
      'transfer_account_id': transferAccountId,
      'amount': amount,
      'currency': currency,
      'fx_rate': fxRate,
      'amount_rial': amountRial,
      'date': date,
      'note': note,
      'payee': payee,
      'tags': tags,
      'recurring_id': recurringId,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  factory LedgerTx.fromMap(Map<String, Object?> m) {
    return LedgerTx(
      id: (m['id'] as num?)?.toInt(),
      kind: (m['kind'] as String?) ?? 'expense',
      accountId: (m['account_id'] as num?)?.toInt() ?? 0,
      categoryId: (m['category_id'] as num?)?.toInt(),
      transferAccountId: (m['transfer_account_id'] as num?)?.toInt(),
      amount: (m['amount'] as num?)?.toInt() ?? 0,
      currency: (m['currency'] as String?) ?? 'IRR',
      fxRate: (m['fx_rate'] as num?)?.toDouble() ?? 1,
      amountRial: (m['amount_rial'] as num?)?.toInt() ?? 0,
      date: (m['date'] as String?) ?? '',
      note: (m['note'] as String?) ?? '',
      payee: (m['payee'] as String?) ?? '',
      tags: (m['tags'] as String?) ?? '',
      recurringId: (m['recurring_id'] as num?)?.toInt(),
      createdAt: (m['created_at'] as num?)?.toInt() ?? 0,
      updatedAt: (m['updated_at'] as num?)?.toInt() ?? 0,
    );
  }
}

class Budget {
  const Budget({
    this.id,
    required this.categoryId,
    required this.amountRial,
    this.period = 'monthly',
    this.createdAt = 0,
  });

  final int? id;
  final int categoryId;

  /// Monthly limit in Rial.
  final int amountRial;

  /// Only 'monthly' is offered in v0.1.0; the column leaves room for more.
  final String period;
  final int createdAt;

  Budget copyWith({int? id, int? categoryId, int? amountRial, String? period, int? createdAt}) {
    return Budget(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      amountRial: amountRial ?? this.amountRial,
      period: period ?? this.period,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'category_id': categoryId,
      'amount_rial': amountRial,
      'period': period,
      'created_at': createdAt,
    };
  }

  factory Budget.fromMap(Map<String, Object?> m) {
    return Budget(
      id: (m['id'] as num?)?.toInt(),
      categoryId: (m['category_id'] as num?)?.toInt() ?? 0,
      amountRial: (m['amount_rial'] as num?)?.toInt() ?? 0,
      period: (m['period'] as String?) ?? 'monthly',
      createdAt: (m['created_at'] as num?)?.toInt() ?? 0,
    );
  }
}

class Debt {
  const Debt({
    this.id,
    required this.person,
    required this.direction,
    required this.amountRial,
    this.paidRial = 0,
    this.dueDate,
    this.note = '',
    this.createdAt = 0,
    this.closed = false,
  });

  final int? id;
  final String person;

  /// i_owe or owed_to_me.
  final String direction;
  final int amountRial;
  final int paidRial;

  /// yyyy-MM-dd or null.
  final String? dueDate;
  final String note;
  final int createdAt;
  final bool closed;

  int get remainingRial => amountRial - paidRial;

  Debt copyWith({
    int? id,
    String? person,
    String? direction,
    int? amountRial,
    int? paidRial,
    String? dueDate,
    bool clearDueDate = false,
    String? note,
    int? createdAt,
    bool? closed,
  }) {
    return Debt(
      id: id ?? this.id,
      person: person ?? this.person,
      direction: direction ?? this.direction,
      amountRial: amountRial ?? this.amountRial,
      paidRial: paidRial ?? this.paidRial,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      closed: closed ?? this.closed,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'person': person,
      'direction': direction,
      'amount_rial': amountRial,
      'paid_rial': paidRial,
      'due_date': dueDate,
      'note': note,
      'created_at': createdAt,
      'closed': closed ? 1 : 0,
    };
  }

  factory Debt.fromMap(Map<String, Object?> m) {
    return Debt(
      id: (m['id'] as num?)?.toInt(),
      person: (m['person'] as String?) ?? '',
      direction: (m['direction'] as String?) ?? 'i_owe',
      amountRial: (m['amount_rial'] as num?)?.toInt() ?? 0,
      paidRial: (m['paid_rial'] as num?)?.toInt() ?? 0,
      dueDate: m['due_date'] as String?,
      note: (m['note'] as String?) ?? '',
      createdAt: (m['created_at'] as num?)?.toInt() ?? 0,
      closed: ((m['closed'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}

class RecurringRule {
  const RecurringRule({
    this.id,
    required this.kind,
    required this.accountId,
    this.categoryId,
    this.transferAccountId,
    required this.amount,
    this.currency = 'IRR',
    this.fxRate = 1,
    this.note = '',
    this.payee = '',
    this.tags = '',
    this.frequency = 'monthly',
    this.interval = 1,
    required this.nextDate,
    this.active = true,
    this.lastRun,
    this.createdAt = 0,
  });

  final int? id;
  final String kind;
  final int accountId;
  final int? categoryId;
  final int? transferAccountId;
  final int amount;
  final String currency;
  final double fxRate;
  final String note;
  final String payee;
  final String tags;

  /// daily, weekly, monthly or yearly.
  final String frequency;
  final int interval;
  final String nextDate;
  final bool active;
  final String? lastRun;
  final int createdAt;

  RecurringRule copyWith({
    int? id,
    String? kind,
    int? accountId,
    int? categoryId,
    int? transferAccountId,
    int? amount,
    String? currency,
    double? fxRate,
    String? note,
    String? payee,
    String? tags,
    String? frequency,
    int? interval,
    String? nextDate,
    bool? active,
    String? lastRun,
    int? createdAt,
  }) {
    return RecurringRule(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      accountId: accountId ?? this.accountId,
      categoryId: categoryId ?? this.categoryId,
      transferAccountId: transferAccountId ?? this.transferAccountId,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      fxRate: fxRate ?? this.fxRate,
      note: note ?? this.note,
      payee: payee ?? this.payee,
      tags: tags ?? this.tags,
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      nextDate: nextDate ?? this.nextDate,
      active: active ?? this.active,
      lastRun: lastRun ?? this.lastRun,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'kind': kind,
      'account_id': accountId,
      'category_id': categoryId,
      'transfer_account_id': transferAccountId,
      'amount': amount,
      'currency': currency,
      'fx_rate': fxRate,
      'note': note,
      'payee': payee,
      'tags': tags,
      'frequency': frequency,
      'interval': interval,
      'next_date': nextDate,
      'active': active ? 1 : 0,
      'last_run': lastRun,
      'created_at': createdAt,
    };
  }

  factory RecurringRule.fromMap(Map<String, Object?> m) {
    return RecurringRule(
      id: (m['id'] as num?)?.toInt(),
      kind: (m['kind'] as String?) ?? 'expense',
      accountId: (m['account_id'] as num?)?.toInt() ?? 0,
      categoryId: (m['category_id'] as num?)?.toInt(),
      transferAccountId: (m['transfer_account_id'] as num?)?.toInt(),
      amount: (m['amount'] as num?)?.toInt() ?? 0,
      currency: (m['currency'] as String?) ?? 'IRR',
      fxRate: (m['fx_rate'] as num?)?.toDouble() ?? 1,
      note: (m['note'] as String?) ?? '',
      payee: (m['payee'] as String?) ?? '',
      tags: (m['tags'] as String?) ?? '',
      frequency: (m['frequency'] as String?) ?? 'monthly',
      interval: (m['interval'] as num?)?.toInt() ?? 1,
      nextDate: (m['next_date'] as String?) ?? '',
      active: ((m['active'] as num?)?.toInt() ?? 1) == 1,
      lastRun: m['last_run'] as String?,
      createdAt: (m['created_at'] as num?)?.toInt() ?? 0,
    );
  }
}
