// Starter accounts and categories inserted on first launch. Each built-in row
// keeps a stable key (`builtin_key`) so the screens can show its name in
// whatever language the app is running in; the stored `name` is only a
// fallback and a starting point. Everything here is a normal user row
// afterwards: rename, recolour or delete it like any other.

import '../data/models.dart';

class _SeedAccount {
  const _SeedAccount(this.key, this.fa, this.en, this.tr, this.type, this.iconKey, this.color);
  final String key;
  final String fa;
  final String en;
  final String tr;
  final String type;
  final String iconKey;
  final int color;

  String nameFor(String languageCode) {
    if (languageCode == 'en') {
      return en;
    }
    if (languageCode == 'tr') {
      return tr;
    }
    return fa;
  }
}

class _SeedCategory {
  const _SeedCategory(this.key, this.fa, this.en, this.tr, this.iconKey, this.color);
  final String key;
  final String fa;
  final String en;
  final String tr;
  final String iconKey;
  final int color;

  String nameFor(String languageCode) {
    if (languageCode == 'en') {
      return en;
    }
    if (languageCode == 'tr') {
      return tr;
    }
    return fa;
  }
}

const List<_SeedAccount> kSeedAccounts = <_SeedAccount>[
  _SeedAccount('cash', 'نقدی', 'Cash', 'Nakit', 'cash', 'cash', 0xFFFFB547),
  _SeedAccount('bank', 'بانک', 'Bank', 'Banka', 'bank', 'bank', 0xFF2DD4BF),
  _SeedAccount('wallet', 'کیف پول', 'Wallet', 'Cüzdan', 'wallet', 'wallet', 0xFFFF7A59),
  _SeedAccount('card', 'کارت', 'Card', 'Kart', 'card', 'card', 0xFFA78BFA),
];

const List<_SeedCategory> kSeedExpense = <_SeedCategory>[
  _SeedCategory('food', 'خوراک', 'Food', 'Yemek', 'food', 0xFFFF7A59),
  _SeedCategory('transport', 'حمل‌ونقل', 'Transport', 'Ulaşım', 'transport', 0xFF60A5FA),
  _SeedCategory('bills', 'قبوض', 'Bills', 'Faturalar', 'bills', 0xFFF59E0B),
  _SeedCategory('shopping', 'خرید', 'Shopping', 'Alışveriş', 'shopping', 0xFFF472B6),
  _SeedCategory('health', 'سلامت', 'Health', 'Sağlık', 'health', 0xFF34D399),
  _SeedCategory('home', 'خانه', 'Home', 'Ev', 'home', 0xFFA78BFA),
  _SeedCategory('education', 'آموزش', 'Education', 'Eğitim', 'education', 0xFF38BDF8),
  _SeedCategory('fun', 'سرگرمی', 'Fun', 'Eğlence', 'fun', 0xFFFB7185),
  _SeedCategory('family', 'خانواده', 'Family', 'Aile', 'family', 0xFFFBBF24),
  _SeedCategory('other', 'سایر', 'Other', 'Diğer', 'other', 0xFF94A3B8),
];

const List<_SeedCategory> kSeedIncome = <_SeedCategory>[
  _SeedCategory('salary', 'حقوق', 'Salary', 'Maaş', 'salary', 0xFF34D399),
  _SeedCategory('freelance', 'پروژه', 'Freelance', 'Serbest çalışma', 'work', 0xFF38BDF8),
  _SeedCategory('gift', 'هدیه', 'Gift', 'Hediye', 'gift', 0xFFF472B6),
  _SeedCategory('investment', 'سرمایه‌گذاری', 'Investment', 'Yatırım', 'invest', 0xFFFBBF24),
  _SeedCategory('other', 'سایر', 'Other', 'Diğer', 'money', 0xFF94A3B8),
];

String _norm(String value) => value.trim().toLowerCase();

/// The built-in key matching a legacy or user-visible account name in any of
/// the three languages, or null for a custom account.
String? builtinAccountKeyForName(String name) {
  final String n = _norm(name);
  if (n.isEmpty) {
    return null;
  }
  for (final _SeedAccount s in kSeedAccounts) {
    if (_norm(s.fa) == n || _norm(s.en) == n || _norm(s.tr) == n) {
      return s.key;
    }
  }
  return null;
}

/// The built-in key matching a category name for [kind] in any of the three
/// languages, or null for a custom category.
String? builtinCategoryKeyForName(String kind, String name) {
  final String n = _norm(name);
  if (n.isEmpty) {
    return null;
  }
  final List<_SeedCategory> list = kind == 'income' ? kSeedIncome : kSeedExpense;
  for (final _SeedCategory s in list) {
    if (_norm(s.fa) == n || _norm(s.en) == n || _norm(s.tr) == n) {
      return s.key;
    }
  }
  return null;
}

/// Every stored name a built-in account may carry (all three seed languages),
/// used to match CSV imports written in another language.
List<String> seedAccountNamesForKey(String key) {
  for (final _SeedAccount s in kSeedAccounts) {
    if (s.key == key) {
      return <String>[s.fa, s.en, s.tr];
    }
  }
  return <String>[];
}

/// Every stored name a built-in category may carry (all three seed languages).
List<String> seedCategoryNamesForKey(String key) {
  final List<String> out = <String>[];
  for (final _SeedCategory s in <_SeedCategory>[...kSeedExpense, ...kSeedIncome]) {
    if (s.key == key) {
      for (final String name in <String>[s.fa, s.en, s.tr]) {
        if (!out.contains(name)) {
          out.add(name);
        }
      }
    }
  }
  return out;
}

List<Account> defaultAccounts(String languageCode, int nowMs) {
  final List<Account> out = <Account>[];
  for (int i = 0; i < kSeedAccounts.length; i++) {
    final _SeedAccount s = kSeedAccounts[i];
    out.add(Account(
      name: s.nameFor(languageCode),
      builtinKey: s.key,
      type: s.type,
      iconKey: s.iconKey,
      color: s.color,
      sortOrder: i,
      createdAt: nowMs,
    ));
  }
  return out;
}

List<Category> defaultCategories(String languageCode) {
  final List<Category> out = <Category>[];
  int order = 0;
  for (final _SeedCategory s in kSeedExpense) {
    out.add(Category(
      name: s.nameFor(languageCode),
      builtinKey: s.key,
      kind: 'expense',
      iconKey: s.iconKey,
      color: s.color,
      sortOrder: order++,
    ));
  }
  order = 0;
  for (final _SeedCategory s in kSeedIncome) {
    out.add(Category(
      name: s.nameFor(languageCode),
      builtinKey: s.key,
      kind: 'income',
      iconKey: s.iconKey,
      color: s.color,
      sortOrder: order++,
    ));
  }
  return out;
}
