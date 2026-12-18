// Amount conversion, formatting and parsing.

import 'package:flutter_test/flutter_test.dart';
import 'package:lobby_ledger/src/domain/money.dart';

void main() {
  group('currency conversion', () {
    test('Toman is always ten Rial', () {
      expect(effectiveRate(kIrt, 999), 10);
      expect(rialFromMinor(5000, kIrt, 0), 50000);
      expect(rialFromMinor(3, kIrr, 0), 3);
      expect(minorFromRial(50000, kIrt, 0), 5000);
    });

    test('foreign currencies use the typed rate', () {
      expect(effectiveRate(kUsd, 60000), 60000);
      expect(rialFromMinor(1250, kUsd, 60000), 750000);
      expect(minorFromRial(750000, kUsd, 60000), 1250);
      expect(rialFromMinor(100, kEur, 70000), 70000);
      expect(rialFromMinor(100, kAed, 16300), 16300);
    });

    test('Turkish lira keeps two decimals and uses the typed rate', () {
      expect(kTry.code, 'TRY');
      expect(kTry.decimals, 2);
      expect(currencyByCode('TRY').code, 'TRY');
      expect(kForeignCurrencies.any((LedgerCurrency c) => c.code == 'TRY'), isTrue);
      expect(effectiveRate(kTry, 2000), 2000);
      expect(rialFromMinor(1050, kTry, 2000), 21000);
      expect(minorFromRial(21000, kTry, 2000), 1050);
      expect(rialFromMinor(1, kTry, 2000), 20);
    });

    test('currencyByCode falls back to Rial', () {
      expect(currencyByCode('IRT').code, 'IRT');
      expect(currencyByCode('USD').code, 'USD');
      expect(currencyByCode('XYZ').code, 'IRR');
      expect(currencyCodeForUnit('rial'), 'IRR');
      expect(currencyCodeForUnit('toman'), 'IRT');
    });

    test('minorFromRial guards a zero rate', () {
      expect(minorFromRial(100000, kUsd, 0), 0);
    });
  });

  group('digits and parsing', () {
    test('normalizeDigits turns Persian and Arabic-Indic digits into ASCII', () {
      expect(normalizeDigits('۱۲۳۴۵۶۷۸۹۰'), '1234567890');
      expect(normalizeDigits('١٢٣'), '123');
      expect(normalizeDigits('abc 12'), 'abc 12');
    });

    test('toPersianDigits only touches ASCII digits', () {
      expect(toPersianDigits('1405/09/27'), '۱۴۰۵/۰۹/۲۷');
      expect(toPersianDigits('تومان'), 'تومان');
    });

    test('parseAmountMinor reads what people type', () {
      expect(parseAmountMinor('1250000', 0), 1250000);
      expect(parseAmountMinor('1,250,000', 0), 1250000);
      expect(parseAmountMinor('۱٬۲۵۰٬۰۰۰', 0), 1250000);
      expect(parseAmountMinor(' 2500 ', 0), 2500);
      expect(parseAmountMinor('12.5', 2), 1250);
      expect(parseAmountMinor('12٫5', 2), 1250);
      expect(parseAmountMinor('', 0), isNull);
      expect(parseAmountMinor('abc', 0), isNull);
      expect(parseAmountMinor('-5', 0), -5);
    });

    test('parseRate reads rates the same way', () {
      expect(parseRate('60000'), 60000);
      expect(parseRate('۶۰٬۰۰۰'), 60000);
      expect(parseRate('12.5'), 12.5);
      expect(parseRate('abc'), isNull);
      expect(parseRate('-1'), isNull);
      expect(parseRate(''), isNull);
    });
  });

  group('formatting', () {
    test('formatNumber groups and localizes', () {
      expect(formatNumber(1250000), '1,250,000');
      expect(formatNumber(1250000, persian: true), '۱٬۲۵۰٬۰۰۰');
      expect(formatNumber(12.50, maxDecimals: 2), '12.5');
      expect(formatNumber(10.05, maxDecimals: 2), '10.05');
      expect(formatNumber(1234.56, maxDecimals: 2), '1,234.56');
      expect(formatNumber(12.567, maxDecimals: 2), '12.57');
      expect(formatNumber(-1500), '-1,500');
    });

    test('formatRialNumber converts to the display unit', () {
      expect(formatRialNumber(12500000, unit: 'toman', persian: false), '1,250,000');
      expect(formatRialNumber(12500000, unit: 'rial', persian: false), '12,500,000');
      expect(formatRialNumber(125, unit: 'toman', persian: false), '12.5');
      expect(formatRialNumber(12500000, unit: 'toman', persian: true), '۱٬۲۵۰٬۰۰۰');
    });

    test('formatMoney appends the unit label', () {
      expect(formatMoney(12500000, unit: 'toman', persian: true, label: 'تومان'), '۱٬۲۵۰٬۰۰۰ تومان');
      expect(formatMoney(50000, unit: 'toman', persian: false, label: 'Toman'), '5,000 Toman');
    });

    test('formatCompactRial keeps chart labels short', () {
      expect(formatCompactRial(12600000, unit: 'toman', persian: false), '1.3 M');
      expect(formatCompactRial(250000000, unit: 'toman', persian: false), '25 M');
      expect(formatCompactRial(15000000000, unit: 'toman', persian: false), '1.5 B');
      expect(formatCompactRial(5000000, unit: 'toman', persian: false), '500 K');
      expect(formatCompactRial(500, unit: 'toman', persian: false), '50');
      expect(formatCompactRial(12600000, unit: 'toman', persian: true), '۱٫۳ میلیون');
    });
  });
}
