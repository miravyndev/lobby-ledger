// Currency, amount conversion and number formatting.
//
// Every amount in the database is stored twice: the amount the user typed
// (`amount`, in the minor unit of `currency`) and `amountRial`, the value in
// Rial, which is what every total, budget and report adds up. Rial is the
// base because it is the official currency and because Toman is simply ten
// Rial, so converting once on save keeps every later sum exact.

import 'dart:math' as math;

class LedgerCurrency {
  const LedgerCurrency(this.code, this.decimals, this.defaultRate);

  /// Database code. IRR (Rial) is the base; IRT is Toman (1 Toman = 10 Rial);
  /// the rest are optional foreign currencies.
  final String code;
  final int decimals;

  /// Rial per one whole unit of this currency.
  final double defaultRate;
}

const LedgerCurrency kIrr = LedgerCurrency('IRR', 0, 1);
const LedgerCurrency kIrt = LedgerCurrency('IRT', 0, 10);
const LedgerCurrency kUsd = LedgerCurrency('USD', 2, 0);
const LedgerCurrency kEur = LedgerCurrency('EUR', 2, 0);
const LedgerCurrency kAed = LedgerCurrency('AED', 2, 0);
const LedgerCurrency kTry = LedgerCurrency('TRY', 2, 0);

const List<LedgerCurrency> kBaseCurrencies = <LedgerCurrency>[kIrt, kIrr];
const List<LedgerCurrency> kForeignCurrencies = <LedgerCurrency>[kUsd, kEur, kAed, kTry];

/// The currency code used when the user types an amount in the display unit.
String currencyCodeForUnit(String unit) => unit == 'rial' ? 'IRR' : 'IRT';

LedgerCurrency currencyByCode(String code) {
  for (final LedgerCurrency c in kBaseCurrencies) {
    if (c.code == code) {
      return c;
    }
  }
  for (final LedgerCurrency c in kForeignCurrencies) {
    if (c.code == code) {
      return c;
    }
  }
  return kIrr;
}

/// Rial per one whole unit of [currency] given the rate the user typed in the
/// editor. Base currencies ignore the field: Toman is always ten Rial.
double effectiveRate(LedgerCurrency currency, double typedRate) {
  if (currency.code == 'IRT') {
    return 10;
  }
  if (currency.code == 'IRR') {
    return 1;
  }
  return typedRate;
}

/// Converts an amount in the minor unit of [currency] to Rial.
int rialFromMinor(int minor, LedgerCurrency currency, double typedRate) {
  final double rate = effectiveRate(currency, typedRate);
  if (currency.decimals == 0) {
    return (minor * rate).round();
  }
  final double factor = math.pow(10, currency.decimals).toDouble();
  return (minor / factor * rate).round();
}

/// Converts Rial back to the minor unit of [currency] (used to prefill the
/// editor when a transaction is reopened).
int minorFromRial(int rial, LedgerCurrency currency, double typedRate) {
  final double rate = effectiveRate(currency, typedRate);
  if (rate <= 0) {
    return 0;
  }
  if (currency.decimals == 0) {
    return (rial / rate).round();
  }
  final double factor = math.pow(10, currency.decimals).toDouble();
  return (rial / rate * factor).round();
}

const List<String> _faDigits = <String>['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

/// Replaces Persian (۰-۹) and Arabic-Indic (٠-٩) digits with ASCII digits.
String normalizeDigits(String input) {
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < input.length; i++) {
    final int code = input.codeUnitAt(i);
    if (code >= 0x06F0 && code <= 0x06F9) {
      out.writeCharCode(0x30 + (code - 0x06F0));
    } else if (code >= 0x0660 && code <= 0x0669) {
      out.writeCharCode(0x30 + (code - 0x0660));
    } else {
      out.writeCharCode(code);
    }
  }
  return out.toString();
}

String toPersianDigits(String input) {
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < input.length; i++) {
    final int code = input.codeUnitAt(i);
    if (code >= 0x30 && code <= 0x39) {
      out.write(_faDigits[code - 0x30]);
    } else {
      out.writeCharCode(code);
    }
  }
  return out.toString();
}

String _groupDigits(String digits, String separator) {
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      out.write(separator);
    }
    out.write(digits[i]);
  }
  return out.toString();
}

/// Groups and localizes a number. Persian gets Persian digits, the ٬ thousands
/// separator and the ٫ decimal mark.
String formatNumber(num value, {bool persian = false, int maxDecimals = 0}) {
  final bool negative = value < 0;
  final num abs = value.abs();
  String text;
  if (maxDecimals <= 0) {
    text = abs.round().toString();
  } else {
    String fixed = abs.toStringAsFixed(maxDecimals);
    if (fixed.contains('.')) {
      while (fixed.endsWith('0')) {
        fixed = fixed.substring(0, fixed.length - 1);
      }
      if (fixed.endsWith('.')) {
        fixed = fixed.substring(0, fixed.length - 1);
      }
    }
    text = fixed;
  }
  final int dot = text.indexOf('.');
  final String intPart = dot < 0 ? text : text.substring(0, dot);
  final String frac = dot < 0 ? '' : text.substring(dot + 1);
  final String sep = persian ? '٬' : ',';
  String out = _groupDigits(intPart, sep);
  if (frac.isNotEmpty) {
    out = '$out${persian ? '٫' : '.'}$frac';
  }
  if (persian) {
    out = toPersianDigits(out);
  }
  return negative ? '-$out' : out;
}

/// The number part of an amount in Rial shown in [unit] ('toman' or 'rial').
/// Toman is Rial / 10; a value that does not divide evenly keeps one decimal
/// instead of being rounded away.
String formatRialNumber(int rial, {required String unit, required bool persian}) {
  if (unit == 'rial') {
    return formatNumber(rial, persian: persian, maxDecimals: 0);
  }
  if (rial % 10 == 0) {
    return formatNumber(rial ~/ 10, persian: persian, maxDecimals: 0);
  }
  return formatNumber(rial / 10, persian: persian, maxDecimals: 1);
}

/// Full amount with its unit label, e.g. "۱٬۲۵۰٬۰۰۰ تومان".
String formatMoney(
  int rial, {
  required String unit,
  required bool persian,
  required String label,
}) {
  return '${formatRialNumber(rial, unit: unit, persian: persian)} $label';
}

/// Short form for chart labels and tight spots: 1.2B / 1.2M / 850K, or
/// میلیارد / میلیون / هزار in Persian.
String formatCompactRial(int rial, {required String unit, required bool persian}) {
  final double value = unit == 'rial' ? rial.toDouble() : rial / 10.0;
  final double abs = value.abs();
  final String sign = value < 0 ? '-' : '';
  if (abs >= 1000000000) {
    final String n = formatNumber(abs / 1000000000, persian: persian, maxDecimals: 1);
    return '$sign$n ${persian ? 'میلیارد' : 'B'}';
  }
  if (abs >= 1000000) {
    final String n = formatNumber(abs / 1000000, persian: persian, maxDecimals: 1);
    return '$sign$n ${persian ? 'میلیون' : 'M'}';
  }
  if (abs >= 1000) {
    final String n = formatNumber(abs / 1000, persian: persian, maxDecimals: 1);
    return '$sign$n ${persian ? 'هزار' : 'K'}';
  }
  return '$sign${formatNumber(abs, persian: persian, maxDecimals: 0)}';
}

/// Parses what the user typed (Persian digits, separators and all) into an
/// amount in the minor unit of a currency with [decimals] decimal places.
/// Returns null when the text is not a number.
int? parseAmountMinor(String input, int decimals) {
  String s = normalizeDigits(input).trim();
  s = s.replaceAll(',', '').replaceAll('٬', '').replaceAll(' ', '').replaceAll('_', '');
  s = s.replaceAll('٫', '.');
  if (s.isEmpty) {
    return null;
  }
  final double? value = double.tryParse(s);
  if (value == null || value.isNaN || value.isInfinite) {
    return null;
  }
  int factor = 1;
  for (int i = 0; i < decimals; i++) {
    factor *= 10;
  }
  return (value * factor).round();
}

/// Parses a plain positive number such as an exchange rate or a budget.
double? parseRate(String input) {
  String s = normalizeDigits(input).trim();
  s = s.replaceAll(',', '').replaceAll('٬', '').replaceAll(' ', '').replaceAll('_', '');
  s = s.replaceAll('٫', '.');
  if (s.isEmpty) {
    return null;
  }
  final double? value = double.tryParse(s);
  if (value == null || value.isNaN || value.isInfinite || value < 0) {
    return null;
  }
  return value;
}
