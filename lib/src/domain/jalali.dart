// Jalali (Solar Hijri) calendar maths.
//
// A Dart port of the well-known jalaali-js algorithm (Behrang Noruzi Niya,
// MIT). It uses the same arithmetic break years (a 33-year cycle plus a few
// corrections out to 3178) so the results match the Iranian civil calendar
// and every other jalaali-js based library. Pure Dart, no Flutter imports, so
// it can be unit tested on the VM.

/// A date in the Jalali (Solar Hijri) calendar.
class JalaliDate {
  const JalaliDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  @override
  String toString() => '$year-$month-$day';

  @override
  bool operator ==(Object other) =>
      other is JalaliDate && other.year == year && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);
}

const List<int> _breaks = <int>[
  -61, 9, 38, 199, 426, 686, 756, 818, 1111, 1181, 1210, 1635, 2060, 2097,
  2192, 2262, 2324, 2394, 2456, 3178,
];

int _div(int a, int b) => a ~/ b;

// Remainder with the sign of [a], matching the original algorithm.
int _mod(int a, int b) => a.remainder(b);

class _JalCal {
  const _JalCal(this.leap, this.gy, this.march);

  /// 0 means the year is a leap year; 1-4 is the position in the cycle.
  final int leap;
  final int gy;
  final int march;
}

_JalCal _jalCal(int jy, {bool withoutLeap = false}) {
  final int bl = _breaks.length;
  final int gy = jy + 621;
  int leapJ = -14;
  int jp = _breaks[0];
  int jump = 0;
  if (jy < jp || jy >= _breaks[bl - 1]) {
    throw ArgumentError('Invalid Jalali year $jy');
  }
  for (int i = 1; i < bl; i += 1) {
    final int jm = _breaks[i];
    jump = jm - jp;
    if (jy < jm) {
      break;
    }
    leapJ = leapJ + _div(jump, 33) * 8 + _div(_mod(jump, 33), 4);
    jp = jm;
  }
  int n = jy - jp;
  leapJ = leapJ + _div(n, 33) * 8 + _div(_mod(n, 33) + 3, 4);
  if (_mod(jump, 33) == 4 && jump - n == 4) {
    leapJ += 1;
  }
  final int leapG = _div(gy, 4) - _div((_div(gy, 100) + 1) * 3, 4) - 150;
  final int march = 20 + leapJ - leapG;
  int leap = 0;
  if (!withoutLeap) {
    if (jump - n < 6) {
      n = n - jump + _div(jump + 4, 33) * 33;
    }
    leap = _mod(_mod(n + 1, 33) - 1, 4);
    if (leap == -1) {
      leap = 4;
    }
  }
  return _JalCal(leap, gy, march);
}

int _g2d(int gy, int gm, int gd) {
  int d = _div((gy + _div(gm - 8, 6) + 100100) * 1461, 4) +
      _div(153 * _mod(gm + 9, 12) + 2, 5) +
      gd -
      34840408;
  d = d - _div(_div(gy + 100100 + _div(gm - 8, 6), 100) * 3, 4) + 752;
  return d;
}

int _d2gYear(int jdn) {
  int j = 4 * jdn + 139361631;
  j = j + _div(_div(4 * jdn + 183187720, 146097) * 3, 4) * 4 - 3908;
  final int i = _div(_mod(j, 1461), 4) * 5 + 308;
  final int gm = _mod(_div(i, 153), 12) + 1;
  return _div(j, 1461) - 100100 + _div(8 - gm, 6);
}

int _d2gMonth(int jdn) {
  int j = 4 * jdn + 139361631;
  j = j + _div(_div(4 * jdn + 183187720, 146097) * 3, 4) * 4 - 3908;
  final int i = _div(_mod(j, 1461), 4) * 5 + 308;
  return _mod(_div(i, 153), 12) + 1;
}

int _d2gDay(int jdn) {
  int j = 4 * jdn + 139361631;
  j = j + _div(_div(4 * jdn + 183187720, 146097) * 3, 4) * 4 - 3908;
  final int i = _div(_mod(j, 1461), 4) * 5 + 308;
  return _div(_mod(i, 153), 5) + 1;
}

int _j2d(int jy, int jm, int jd) {
  final _JalCal r = _jalCal(jy);
  return _g2d(r.gy, 3, r.march) + (jm - 1) * 31 - _div(jm, 7) * (jm - 7) + jd - 1;
}

JalaliDate _d2j(int jdn) {
  final int gy = _d2gYear(jdn);
  int jy = gy - 621;
  final _JalCal r = _jalCal(jy);
  final int jdn1f = _g2d(r.gy, 3, r.march);
  int k = jdn - jdn1f;
  if (k >= 0) {
    if (k <= 185) {
      final int jm = 1 + _div(k, 31);
      final int jd = _mod(k, 31) + 1;
      return JalaliDate(jy, jm, jd);
    } else {
      k -= 186;
    }
  } else {
    jy -= 1;
    k += 179;
    if (r.leap == 1) {
      k += 1;
    }
  }
  final int jm = 7 + _div(k, 30);
  final int jd = _mod(k, 30) + 1;
  return JalaliDate(jy, jm, jd);
}

/// Converts a Gregorian calendar date to Jalali. Only the year, month and day
/// of [date] are used.
JalaliDate gregorianToJalali(DateTime date) {
  return _d2j(_g2d(date.year, date.month, date.day));
}

/// Converts a Jalali date to a Gregorian [DateTime] (local, midnight).
DateTime jalaliToGregorian(int jy, int jm, int jd) {
  final int jdn = _j2d(jy, jm, jd);
  return DateTime(_d2gYear(jdn), _d2gMonth(jdn), _d2gDay(jdn));
}

/// True when Jalali year [jy] has 366 days (Esfand has 30 days).
bool isJalaliLeapYear(int jy) {
  return _jalCal(jy).leap == 0;
}

/// Number of days in Jalali month [jm] of year [jy].
int jalaliMonthLength(int jy, int jm) {
  if (jm <= 6) {
    return 31;
  }
  if (jm <= 11) {
    return 30;
  }
  return isJalaliLeapYear(jy) ? 30 : 29;
}

/// Column of a weekday in a Saturday-first Persian week: Saturday is 0 and
/// Friday is 6.
int persianWeekdayColumn(int weekday) {
  // DateTime.weekday: Monday = 1 ... Sunday = 7.
  return (weekday + 1) % 7;
}

/// Gregorian DateTime (midnight) of the first day of Jalali month [jm].
DateTime jalaliMonthStart(int jy, int jm) => jalaliToGregorian(jy, jm, 1);

/// Gregorian DateTime (midnight) of the first day of the Jalali month after
/// [jm], rolling the year over after Esfand.
DateTime jalaliNextMonthStart(int jy, int jm) {
  if (jm >= 12) {
    return jalaliToGregorian(jy + 1, 1, 1);
  }
  return jalaliToGregorian(jy, jm + 1, 1);
}

/// Gregorian DateTime (midnight) of 1 Farvardin [jy].
DateTime jalaliYearStart(int jy) => jalaliToGregorian(jy, 1, 1);

/// Gregorian DateTime (midnight) of 1 Farvardin of the following year.
DateTime jalaliNextYearStart(int jy) => jalaliToGregorian(jy + 1, 1, 1);

/// Normalises a Jalali (year, month) pair where the month may be outside 1-12.
List<int> normalizeJalaliMonth(int jy, int jm) {
  int y = jy;
  int m = jm;
  while (m < 1) {
    m += 12;
    y -= 1;
  }
  while (m > 12) {
    m -= 12;
    y += 1;
  }
  return <int>[y, m];
}
