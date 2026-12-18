// Jalali calendar vectors and the date helpers the ledger stores dates with.

import 'package:flutter_test/flutter_test.dart';
import 'package:lobby_ledger/src/domain/date_utils.dart';
import 'package:lobby_ledger/src/domain/jalali.dart';

void main() {
  group('gregorianToJalali', () {
    test('Nowruz starts of 1403, 1404 and 1405', () {
      expect(gregorianToJalali(DateTime(2024, 3, 20)), const JalaliDate(1403, 1, 1));
      expect(gregorianToJalali(DateTime(2025, 3, 21)), const JalaliDate(1404, 1, 1));
      expect(gregorianToJalali(DateTime(2026, 3, 21)), const JalaliDate(1405, 1, 1));
    });

    test('the day before Nowruz is the last of Esfand', () {
      expect(gregorianToJalali(DateTime(2024, 3, 19)), const JalaliDate(1402, 12, 29));
      expect(gregorianToJalali(DateTime(2025, 3, 20)), const JalaliDate(1403, 12, 30));
      expect(gregorianToJalali(DateTime(2026, 3, 20)), const JalaliDate(1404, 12, 29));
    });

    test('18 December 2026 is 27 Azar 1405', () {
      expect(gregorianToJalali(DateTime(2026, 12, 18)), const JalaliDate(1405, 9, 27));
    });

    test('the time of day is ignored', () {
      expect(gregorianToJalali(DateTime(2026, 12, 18, 23, 59)), const JalaliDate(1405, 9, 27));
    });
  });

  group('jalaliToGregorian', () {
    test('round trips the Nowruz dates', () {
      expect(jalaliToGregorian(1403, 1, 1), DateTime(2024, 3, 20));
      expect(jalaliToGregorian(1404, 1, 1), DateTime(2025, 3, 21));
      expect(jalaliToGregorian(1405, 1, 1), DateTime(2026, 3, 21));
      expect(jalaliToGregorian(1405, 9, 27), DateTime(2026, 12, 18));
    });

    test('every day from 1900 to 2100 comes back to itself', () {
      DateTime cursor = DateTime(1900, 1, 1);
      final DateTime end = DateTime(2100, 1, 1);
      int checked = 0;
      while (cursor.isBefore(end)) {
        final JalaliDate j = gregorianToJalali(cursor);
        final DateTime back = jalaliToGregorian(j.year, j.month, j.day);
        if (back != cursor) {
          fail('Round trip failed for ${cursor.year}-${cursor.month}-${cursor.day} -> $j');
        }
        cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
        checked++;
      }
      expect(checked, greaterThan(73000));
    });
  });

  group('leap years and month lengths', () {
    test('1403 is leap, 1404 and 1405 are not', () {
      expect(isJalaliLeapYear(1403), isTrue);
      expect(isJalaliLeapYear(1404), isFalse);
      expect(isJalaliLeapYear(1405), isFalse);
      expect(isJalaliLeapYear(1408), isTrue);
    });

    test('month lengths follow the 31/30/29-30 rule', () {
      expect(jalaliMonthLength(1405, 1), 31);
      expect(jalaliMonthLength(1405, 6), 31);
      expect(jalaliMonthLength(1405, 7), 30);
      expect(jalaliMonthLength(1405, 11), 30);
      expect(jalaliMonthLength(1404, 12), 29);
      expect(jalaliMonthLength(1403, 12), 30);
    });
  });

  group('month arithmetic', () {
    test('persianWeekdayColumn puts Saturday at 0 and Friday at 6', () {
      expect(persianWeekdayColumn(DateTime.saturday), 0);
      expect(persianWeekdayColumn(DateTime.sunday), 1);
      expect(persianWeekdayColumn(DateTime.friday), 6);
      // 18 December 2026 is a Friday.
      expect(persianWeekdayColumn(DateTime(2026, 12, 18).weekday), 6);
    });

    test('month starts roll over the year after Esfand', () {
      expect(jalaliNextMonthStart(1405, 11), DateTime(2027, 2, 20));
      expect(jalaliNextMonthStart(1405, 12), DateTime(2027, 3, 21));
      expect(jalaliYearStart(1405), DateTime(2026, 3, 21));
      expect(jalaliNextYearStart(1405), DateTime(2027, 3, 21));
      expect(jalaliMonthStart(1405, 9), DateTime(2026, 11, 22));
    });

    test('normalizeJalaliMonth folds out of range months', () {
      expect(normalizeJalaliMonth(1405, 13), <int>[1406, 1]);
      expect(normalizeJalaliMonth(1405, 0), <int>[1404, 12]);
      expect(normalizeJalaliMonth(1405, 24), <int>[1406, 12]);
      expect(normalizeJalaliMonth(1405, -1), <int>[1404, 11]);
    });
  });

  group('default calendar', () {
    test('Persian starts on Jalali, English and Turkish on Gregorian', () {
      expect(defaultCalendarUsesJalali('fa'), isTrue);
      expect(defaultCalendarUsesJalali('en'), isFalse);
      expect(defaultCalendarUsesJalali('tr'), isFalse);
    });
  });

  group('date keys', () {
    test('dateKey pads to yyyy-MM-dd', () {
      expect(dateKey(DateTime(2026, 1, 5)), '2026-01-05');
      expect(dateKey(DateTime(2026, 12, 18)), '2026-12-18');
    });

    test('parseDateKey reads the key back', () {
      expect(parseDateKey('2026-12-18'), DateTime(2026, 12, 18));
      expect(parseDateKey('2024-02-29'), DateTime(2024, 2, 29));
    });

    test('month helpers', () {
      expect(monthStart(DateTime(2026, 12, 18)), DateTime(2026, 12, 1));
      expect(nextMonthStart(DateTime(2026, 12, 18)), DateTime(2027, 1, 1));
      expect(dayStart(DateTime(2026, 12, 18, 15, 30)), DateTime(2026, 12, 18));
    });

    test('addMonths clamps the day to the target month', () {
      expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
      expect(addMonths(DateTime(2024, 1, 31), 1), DateTime(2024, 2, 29));
      expect(addMonths(DateTime(2026, 12, 15), 1), DateTime(2027, 1, 15));
      expect(addMonths(DateTime(2026, 3, 31), -1), DateTime(2026, 2, 28));
    });
  });
}
