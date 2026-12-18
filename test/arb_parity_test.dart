// Every language file carries the same keys, non-empty values and the same
// placeholders as the English template.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _load(String path) {
  final Map<String, dynamic> raw =
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return Map<String, dynamic>.from(raw);
}

Map<String, String> _strings(Map<String, dynamic> arb) {
  final Map<String, String> out = <String, String>{};
  arb.forEach((String key, dynamic value) {
    if (!key.startsWith('@')) {
      out[key] = value.toString();
    }
  });
  return out;
}

void main() {
  final Map<String, String> en = _strings(_load('lib/l10n/app_en.arb'));
  final Map<String, String> fa = _strings(_load('lib/l10n/app_fa.arb'));
  final Map<String, String> tr = _strings(_load('lib/l10n/app_tr.arb'));

  test('en, fa and tr have exactly the same keys', () {
    expect(fa.keys.toSet(), en.keys.toSet());
    expect(tr.keys.toSet(), en.keys.toSet());
  });

  test('no translation is empty', () {
    for (final Map<String, String> locale in <Map<String, String>>[en, fa, tr]) {
      locale.forEach((String key, String value) {
        expect(value.trim(), isNotEmpty, reason: key);
      });
    }
  });

  test('placeholders match the English template', () {
    final RegExp placeholder = RegExp(r'\{\s*([a-zA-Z_][a-zA-Z0-9_]*)\s*[,}]');
    en.forEach((String key, String template) {
      final Set<String> names = placeholder
          .allMatches(template)
          .map((RegExpMatch m) => m.group(1)!)
          .toSet();
      for (final String name in names) {
        for (final Map<String, String> locale in <Map<String, String>>[fa, tr]) {
          expect(locale[key]!.contains('{$name'), isTrue,
              reason: '$key is missing {$name} in its translation');
        }
      }
    });
  });

  test('built-in names, currency, calendar and language keys are present', () {
    const List<String> required = <String>[
      'acctCash', 'acctBank', 'acctWallet', 'acctCard',
      'catFood', 'catTransport', 'catBills', 'catShopping', 'catHealth', 'catHome',
      'catEducation', 'catFun', 'catFamily', 'catOther', 'catSalary', 'catFreelance',
      'catGift', 'catInvestment',
      'currencyTry', 'turkish', 'languageSystem',
      'dateJalali', 'dateGregorian',
      'ratesTitle', 'ratesSubtitle', 'ratesRefresh', 'ratesAuto', 'ratesUpdated',
      'ratesFiat', 'ratesCrypto', 'ratesError', 'cryptoBtc', 'cryptoEth',
      'cryptoUsdt', 'cryptoTon', 'navRates',
      'ratesMarket', 'ratesOfficial', 'ratesSourceTime', 'ratesStale', 'ratesStaleNote',
      'ratesMarketNote', 'ratesGold', 'goldBahar', 'goldEmami', 'goldGram', 'ratesSourceOrder',
      'toolsTitle', 'toolConverter', 'toolCalculators', 'toolPercent', 'convFrom', 'convTo',
      'convResult', 'convSwap', 'convRecent', 'convRateLine', 'calcTitle', 'calcLoan', 'calcPercent',
      'calcSavings', 'calcPrincipal', 'calcAnnualRate', 'calcMonths', 'calcAmortized', 'calcSimple',
      'calcMonthlyPayment', 'calcTotalPayable', 'calcTotalInterest', 'calcRequiredMonthly',
      'calcFinalAmount', 'calcInterestEarned', 'calcContributed', 'calcEmptyHint',
      'gm1', 'gm2', 'gm3', 'gm4', 'gm5', 'gm6', 'gm7', 'gm8', 'gm9', 'gm10', 'gm11', 'gm12',
    ];
    for (final String key in required) {
      expect(en.containsKey(key), isTrue, reason: 'en $key');
      expect(fa.containsKey(key), isTrue, reason: 'fa $key');
      expect(tr.containsKey(key), isTrue, reason: 'tr $key');
    }
  });
}
