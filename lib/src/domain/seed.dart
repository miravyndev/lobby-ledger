// Starter accounts and categories inserted on first launch, in the language
// the app starts in. Everything here is a normal user row afterwards: rename,
// recolour or delete it like any other.

import '../data/models.dart';

class _SeedAccount {
  const _SeedAccount(this.fa, this.en, this.type, this.iconKey, this.color);
  final String fa;
  final String en;
  final String type;
  final String iconKey;
  final int color;
}

class _SeedCategory {
  const _SeedCategory(this.fa, this.en, this.iconKey, this.color);
  final String fa;
  final String en;
  final String iconKey;
  final int color;
}

const List<_SeedAccount> _seedAccounts = <_SeedAccount>[
  _SeedAccount('نقدی', 'Cash', 'cash', 'cash', 0xFFFFB547),
  _SeedAccount('بانک', 'Bank', 'bank', 'bank', 0xFF2DD4BF),
  _SeedAccount('کیف پول', 'Wallet', 'wallet', 'wallet', 0xFFFF7A59),
  _SeedAccount('کارت', 'Card', 'card', 'card', 0xFFA78BFA),
];

const List<_SeedCategory> _seedExpense = <_SeedCategory>[
  _SeedCategory('خوراک', 'Food', 'food', 0xFFFF7A59),
  _SeedCategory('حمل‌ونقل', 'Transport', 'transport', 0xFF60A5FA),
  _SeedCategory('قبوض', 'Bills', 'bills', 0xFFF59E0B),
  _SeedCategory('خرید', 'Shopping', 'shopping', 0xFFF472B6),
  _SeedCategory('سلامت', 'Health', 'health', 0xFF34D399),
  _SeedCategory('خانه', 'Home', 'home', 0xFFA78BFA),
  _SeedCategory('آموزش', 'Education', 'education', 0xFF38BDF8),
  _SeedCategory('سرگرمی', 'Fun', 'fun', 0xFFFB7185),
  _SeedCategory('خانواده', 'Family', 'family', 0xFFFBBF24),
  _SeedCategory('سایر', 'Other', 'other', 0xFF94A3B8),
];

const List<_SeedCategory> _seedIncome = <_SeedCategory>[
  _SeedCategory('حقوق', 'Salary', 'salary', 0xFF34D399),
  _SeedCategory('پروژه', 'Freelance', 'work', 0xFF38BDF8),
  _SeedCategory('هدیه', 'Gift', 'gift', 0xFFF472B6),
  _SeedCategory('سرمایه‌گذاری', 'Investment', 'invest', 0xFFFBBF24),
  _SeedCategory('سایر', 'Other', 'money', 0xFF94A3B8),
];

List<Account> defaultAccounts(String languageCode, int nowMs) {
  final bool fa = languageCode != 'en';
  final List<Account> out = <Account>[];
  for (int i = 0; i < _seedAccounts.length; i++) {
    final _SeedAccount s = _seedAccounts[i];
    out.add(Account(
      name: fa ? s.fa : s.en,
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
  final bool fa = languageCode != 'en';
  final List<Category> out = <Category>[];
  int order = 0;
  for (final _SeedCategory s in _seedExpense) {
    out.add(Category(
      name: fa ? s.fa : s.en,
      kind: 'expense',
      iconKey: s.iconKey,
      color: s.color,
      sortOrder: order++,
    ));
  }
  order = 0;
  for (final _SeedCategory s in _seedIncome) {
    out.add(Category(
      name: fa ? s.fa : s.en,
      kind: 'income',
      iconKey: s.iconKey,
      color: s.color,
      sortOrder: order++,
    ));
  }
  return out;
}
