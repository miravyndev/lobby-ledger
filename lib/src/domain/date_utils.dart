// Small helpers for the yyyy-MM-dd date keys stored in SQLite.

/// Formats a date as the yyyy-MM-dd key used in the database. ISO keys sort
/// and compare as plain strings, which keeps range queries simple.
String dateKey(DateTime date) {
  final String y = date.year.toString().padLeft(4, '0');
  final String m = date.month.toString().padLeft(2, '0');
  final String d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Parses a yyyy-MM-dd key back into a local DateTime (midnight).
DateTime parseDateKey(String key) {
  final List<String> parts = key.split('-');
  if (parts.length != 3) {
    return DateTime.now();
  }
  final int? y = int.tryParse(parts[0]);
  final int? m = int.tryParse(parts[1]);
  final int? d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) {
    return DateTime.now();
  }
  return DateTime(y, m, d);
}

/// Midnight of the day [date] falls on.
DateTime dayStart(DateTime date) => DateTime(date.year, date.month, date.day);

/// First day of the Gregorian month [date] falls in.
DateTime monthStart(DateTime date) => DateTime(date.year, date.month, 1);

/// First day of the month after the one [date] falls in.
DateTime nextMonthStart(DateTime date) => DateTime(date.year, date.month + 1, 1);

/// Adds [months] calendar months, clamping the day to the target month.
DateTime addMonths(DateTime date, int months) {
  final int targetMonth = date.month + months;
  final DateTime first = DateTime(date.year, targetMonth, 1);
  final DateTime lastDay = DateTime(first.year, first.month + 1, 0);
  final int day = date.day > lastDay.day ? lastDay.day : date.day;
  return DateTime(first.year, first.month, day);
}

/// The Persian calendar is the default for Persian; every other language
/// (English, Turkish) starts on the Gregorian one.
bool defaultCalendarUsesJalali(String languageCode) => languageCode == 'fa';
