// Small shortcuts every screen uses: context.l10n, context.isFa, plus the
// localized names for units and accents.

import 'package:flutter/widgets.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app_scope.dart';
import '../controller/ledger_controller.dart';
import '../theme/theme.dart';

extension AppContextX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  bool get isFa => Localizations.localeOf(this).languageCode == 'fa';

  LedgerController get ledger => AppScope.of(this);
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
    case 'IRT':
      return l10n.unitToman;
    default:
      return l10n.unitRial;
  }
}
