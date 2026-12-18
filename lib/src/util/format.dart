// Date labels in either calendar and either language, and amount helpers that
// take the current language and display unit into account.

import '../../l10n/gen/app_localizations.dart';
import '../domain/date_utils.dart';
import '../domain/jalali.dart';
import '../domain/money.dart';
import 'l10n_ext.dart';

String jalaliMonthName(AppLocalizations l10n, int month) {
  switch (month) {
    case 1:
      return l10n.jm1;
    case 2:
      return l10n.jm2;
    case 3:
      return l10n.jm3;
    case 4:
      return l10n.jm4;
    case 5:
      return l10n.jm5;
    case 6:
      return l10n.jm6;
    case 7:
      return l10n.jm7;
    case 8:
      return l10n.jm8;
    case 9:
      return l10n.jm9;
    case 10:
      return l10n.jm10;
    case 11:
      return l10n.jm11;
    default:
      return l10n.jm12;
  }
}

/// Short Gregorian month name in the current language ("Dec", "دسامبر",
/// "Ara").
String gregorianMonthName(AppLocalizations l10n, int month) {
  switch (month) {
    case 1:
      return l10n.gm1;
    case 2:
      return l10n.gm2;
    case 3:
      return l10n.gm3;
    case 4:
      return l10n.gm4;
    case 5:
      return l10n.gm5;
    case 6:
      return l10n.gm6;
    case 7:
      return l10n.gm7;
    case 8:
      return l10n.gm8;
    case 9:
      return l10n.gm9;
    case 10:
      return l10n.gm10;
    case 11:
      return l10n.gm11;
    default:
      return l10n.gm12;
  }
}

/// Short weekday name for a Saturday-first column (0 = Saturday, 6 = Friday).
String weekdayShort(AppLocalizations l10n, int column) {
  switch (column % 7) {
    case 0:
      return l10n.wdSat;
    case 1:
      return l10n.wdSun;
    case 2:
      return l10n.wdMon;
    case 3:
      return l10n.wdTue;
    case 4:
      return l10n.wdWed;
    case 5:
      return l10n.wdThu;
    default:
      return l10n.wdFri;
  }
}

/// Whether dates are shown in the Jalali calendar right now. 'auto' follows
/// the language: Persian gets Jalali, English and Turkish get Gregorian.
bool usesJalali(String dateStyle, bool isFa) {
  if (dateStyle == 'jalali') {
    return true;
  }
  if (dateStyle == 'gregorian') {
    return false;
  }
  return isFa;
}

/// The calendar actually in use right now: 'jalali' or 'gregorian'.
String effectiveDateStyle(String dateStyle, bool isFa) {
  return usesJalali(dateStyle, isFa) ? 'jalali' : 'gregorian';
}

/// "۲۷ آذر ۱۴۰۵" in Jalali or "18 Dec 2026" in Gregorian.
String formatDateLabel(
  DateTime date, {
  required AppLocalizations l10n,
  required bool fa,
  required String dateStyle,
}) {
  if (usesJalali(dateStyle, fa)) {
    final JalaliDate j = gregorianToJalali(date);
    final String month = jalaliMonthName(l10n, j.month);
    final String day = fa ? toPersianDigits('${j.day}') : '${j.day}';
    final String year = fa ? toPersianDigits('${j.year}') : '${j.year}';
    return '$day $month $year';
  }
  final String month = gregorianMonthName(l10n, date.month);
  final String day = fa ? toPersianDigits('${date.day}') : '${date.day}';
  final String year = fa ? toPersianDigits('${date.year}') : '${date.year}';
  return '$day $month $year';
}

/// Date and time together, for "source time" lines: "۱۸ آذر، ۰۳:۳۲" or
/// "18 Dec, 03:32".
String formatDateTimeShort(
  DateTime date, {
  required AppLocalizations l10n,
  required bool fa,
  required String dateStyle,
}) {
  final String day = formatDateLabel(date, l10n: l10n, fa: fa, dateStyle: dateStyle);
  final String hh = date.hour.toString().padLeft(2, '0');
  final String mm = date.minute.toString().padLeft(2, '0');
  final String time = fa ? toPersianDigits('$hh:$mm') : '$hh:$mm';
  return fa ? '$day، $time' : '$day, $time';
}

/// Compact month label for charts: "آذر" or "Dec".
String formatMonthLabel(
  int year,
  int month, {
  required AppLocalizations l10n,
  required bool fa,
  required String dateStyle,
}) {
  if (usesJalali(dateStyle, fa)) {
    final JalaliDate j = gregorianToJalali(DateTime(year, month, 15));
    return jalaliMonthName(l10n, j.month);
  }
  return gregorianMonthName(l10n, month);
}

/// Month name of a Jalali (year, month) pair; used by the reports header.
String jalaliMonthYear(JalaliDate d, {required AppLocalizations l10n, required bool fa}) {
  final String year = fa ? toPersianDigits('${d.year}') : '${d.year}';
  return '${jalaliMonthName(l10n, d.month)} $year';
}

/// The month-and-year label for headers, in whichever calendar is shown:
/// "آذر ۱۴۰۵" or "Dec 2026".
String monthYearLabel(
  DateTime date, {
  required AppLocalizations l10n,
  required bool fa,
  required String dateStyle,
}) {
  if (usesJalali(dateStyle, fa)) {
    return jalaliMonthYear(gregorianToJalali(date), l10n: l10n, fa: fa);
  }
  final String year = fa ? toPersianDigits('${date.year}') : '${date.year}';
  return '${gregorianMonthName(l10n, date.month)} $year';
}

/// "1405/09/27" style numeric date for dense lists.
String shortDate(DateTime date, {required bool fa, required String dateStyle}) {
  if (usesJalali(dateStyle, fa)) {
    final JalaliDate j = gregorianToJalali(date);
    String two(int v) => v.toString().padLeft(2, '0');
    final String text = '${j.year}/${two(j.month)}/${two(j.day)}';
    return fa ? toPersianDigits(text) : text;
  }
  String two(int v) => v.toString().padLeft(2, '0');
  final String text = '${date.year}/${two(date.month)}/${two(date.day)}';
  return fa ? toPersianDigits(text) : text;
}

String formatAmount(int rial, {required AppLocalizations l10n, required bool fa, required String unit}) {
  return formatMoney(rial, unit: unit, persian: fa, label: unitLabel(l10n, unit));
}

String formatCompact(int rial, {required bool fa, required String unit}) {
  return formatCompactRial(rial, unit: unit, persian: fa);
}

/// Parses a yyyy-MM-dd key into a DateTime (never null).
DateTime dateFromKey(String key) => parseDateKey(key);

/// A stored Rial amount as editable text in the display unit (no grouping).
String editableAmount(int rial, String unit) {
  if (unit == 'rial') {
    return '$rial';
  }
  if (rial % 10 == 0) {
    return '${rial ~/ 10}';
  }
  return (rial / 10).toStringAsFixed(1);
}

/// A stored amount in the minor unit of [currency] as editable text.
String amountTextForEdit(int minor, LedgerCurrency currency) {
  if (currency.decimals == 0) {
    return '$minor';
  }
  return (minor / 100).toStringAsFixed(currency.decimals);
}

/// An exchange rate without trailing zeros.
String trimRateText(double rate) {
  if (rate == rate.roundToDouble()) {
    return rate.round().toString();
  }
  return rate.toString();
}

/// A 0..1 share as a whole percentage: "٪۴۲" in Persian, "42%" in English.
String formatPercent(double share, bool fa) {
  final int pct = (share * 100).round();
  final String text = fa ? '${toPersianDigits('$pct')}٪' : '$pct%';
  return text;
}
