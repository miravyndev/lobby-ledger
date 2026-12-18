// Small shortcuts every screen uses: context.l10n, context.isFa, plus the
// localized names for built-in accounts and categories, units, currencies and
// accents.

import 'package:flutter/widgets.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app_scope.dart';
import '../controller/ledger_controller.dart';
import '../data/models.dart';
import '../theme/theme.dart';

extension AppContextX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  bool get isFa => Localizations.localeOf(this).languageCode == 'fa';

  LedgerController get ledger => AppScope.of(this);
}

/// The name shown for an account: built-in rows follow the current language
/// through their stable key, user-created or renamed ones keep their name.
String localizedAccountName(AppLocalizations l10n, Account account) {
  switch (account.builtinKey) {
    case 'cash':
      return l10n.acctCash;
    case 'bank':
      return l10n.acctBank;
    case 'wallet':
      return l10n.acctWallet;
    case 'card':
      return l10n.acctCard;
    default:
      return account.name;
  }
}

/// The name shown for a category: built-in rows follow the current language
/// through their stable key, user-created or renamed ones keep their name.
String localizedCategoryName(AppLocalizations l10n, Category category) {
  switch (category.builtinKey) {
    case 'food':
      return l10n.catFood;
    case 'transport':
      return l10n.catTransport;
    case 'bills':
      return l10n.catBills;
    case 'shopping':
      return l10n.catShopping;
    case 'health':
      return l10n.catHealth;
    case 'home':
      return l10n.catHome;
    case 'education':
      return l10n.catEducation;
    case 'fun':
      return l10n.catFun;
    case 'family':
      return l10n.catFamily;
    case 'salary':
      return l10n.catSalary;
    case 'freelance':
      return l10n.catFreelance;
    case 'gift':
      return l10n.catGift;
    case 'investment':
      return l10n.catInvestment;
    case 'other':
      return l10n.catOther;
    default:
      return category.name;
  }
}

String unitLabel(AppLocalizations l10n, String unit) {
  return unit == 'rial' ? l10n.unitRial : l10n.unitToman;
}

String accentLabel(AppLocalizations l10n, int index) {
  final String key = index >= 0 && index < kAccents.length ? kAccents[index].key : 'gold';
  switch (key) {
    case 'coral':
      return l10n.accentCoral;
    case 'rose':
      return l10n.accentRose;
    case 'mint':
      return l10n.accentMint;
    case 'violet':
      return l10n.accentViolet;
    default:
      return l10n.accentGold;
  }
}

String currencyName(AppLocalizations l10n, String code) {
  switch (code) {
    case 'USD':
      return l10n.currencyUsd;
    case 'EUR':
      return l10n.currencyEur;
    case 'AED':
      return l10n.currencyAed;
    case 'TRY':
      return l10n.currencyTry;
    case 'IRT':
      return l10n.unitToman;
    default:
      return l10n.unitRial;
  }
}
