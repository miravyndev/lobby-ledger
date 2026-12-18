// A calendar dialog that speaks both calendars: a Jalali (Solar Hijri) month
// grid and a Gregorian one, with a switch between them. Tapping a day selects
// it; the footer always shows the selection in both calendars.

import 'package:flutter/material.dart';

import '../domain/date_utils.dart';
import '../domain/jalali.dart';
import '../domain/money.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import 'common.dart';

Future<DateTime?> showJalaliDatePicker(BuildContext context, {required DateTime initial}) {
  final bool startJalali = usesJalali(context.ledger.dateStyle, context.isFa);
  return showDialog<DateTime>(
    context: context,
    barrierColor: Colors.black.withAlpha(140),
    builder: (BuildContext ctx) => _JalaliPickerDialog(initial: initial, startJalali: startJalali),
  );
}

class _JalaliPickerDialog extends StatefulWidget {
  const _JalaliPickerDialog({required this.initial, required this.startJalali});

  final DateTime initial;
  final bool startJalali;

  @override
  State<_JalaliPickerDialog> createState() => _JalaliPickerDialogState();
}

class _JalaliPickerDialogState extends State<_JalaliPickerDialog> {
  late DateTime _selected;
  late int _jy;
  late int _jm;
  late int _gy;
  late int _gm;
  late bool _jalali;

  @override
  void initState() {
    super.initState();
    _selected = DateTime(widget.initial.year, widget.initial.month, widget.initial.day);
    _jalali = widget.startJalali;
    _syncView();
  }

  void _syncView() {
    final JalaliDate j = gregorianToJalali(_selected);
    _jy = j.year;
    _jm = j.month;
    _gy = _selected.year;
    _gm = _selected.month;
  }

  void _shiftMonth(int delta) {
    setState(() {
      if (_jalali) {
        int m = _jm + delta;
        int y = _jy;
        while (m < 1) {
          m += 12;
          y -= 1;
        }
        while (m > 12) {
          m -= 12;
          y += 1;
        }
        _jy = y;
        _jm = m;
      } else {
        final DateTime d = DateTime(_gy, _gm + delta, 1);
        _gy = d.year;
        _gm = d.month;
      }
    });
  }

  void _shiftYear(int delta) {
    setState(() {
      if (_jalali) {
        _jy += delta;
      } else {
        _gy += delta;
      }
    });
  }

  String _num(int value) {
    final String text = '$value';
    return context.isFa ? toPersianDigits(text) : text;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;

    final String title = _jalali
        ? '${jalaliMonthName(l10n, _jm)} ${_num(_jy)}'
        : '${gregorianMonthName(l10n, _gm)} ${_num(_gy)}';

    final List<Widget> cells = <Widget>[];
    if (_jalali) {
      final DateTime first = jalaliToGregorian(_jy, _jm, 1);
      final int offset = persianWeekdayColumn(first.weekday);
      for (int i = 0; i < offset; i++) {
        cells.add(const SizedBox.shrink());
      }
      final int len = jalaliMonthLength(_jy, _jm);
      for (int d = 1; d <= len; d++) {
        cells.add(_dayCell(jalaliToGregorian(_jy, _jm, d), _num(d)));
      }
    } else {
      final DateTime first = DateTime(_gy, _gm, 1);
      final int offset = persianWeekdayColumn(first.weekday);
      for (int i = 0; i < offset; i++) {
        cells.add(const SizedBox.shrink());
      }
      final int len = DateTime(_gy, _gm + 1, 0).day;
      for (int d = 1; d <= len; d++) {
        cells.add(_dayCell(DateTime(_gy, _gm, d), _num(d)));
      }
    }

    final String selectedLabel = formatDateLabel(
      _selected,
      l10n: l10n,
      fa: fa,
      dateStyle: _jalali ? 'jalali' : 'gregorian',
    );
    final String otherLabel = formatDateLabel(
      _selected,
      l10n: l10n,
      fa: fa,
      dateStyle: _jalali ? 'gregorian' : 'jalali',
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        width: 348,
        decoration: BoxDecoration(
          color: AppColors.inkSoft,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white.withAlpha(26)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    selectedLabel,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    otherLabel,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      _modeChip(l10n.dateJalali, _jalali, accent, () => setState(() {
                            _jalali = true;
                            _syncView();
                          })),
                      const SizedBox(width: 6),
                      _modeChip(l10n.dateGregorian, !_jalali, accent, () => setState(() {
                            _jalali = false;
                            _syncView();
                          })),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: <Widget>[
                    IconButton(
                      onPressed: () => _shiftYear(-1),
                      icon: const Icon(Icons.first_page_rounded, size: 20),
                      color: AppColors.textSecondary,
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      onPressed: () => _shiftMonth(-1),
                      icon: const Icon(Icons.chevron_left_rounded, size: 24),
                      color: AppColors.textPrimary,
                      visualDensity: VisualDensity.compact,
                    ),
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _shiftMonth(1),
                      icon: const Icon(Icons.chevron_right_rounded, size: 24),
                      color: AppColors.textPrimary,
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      onPressed: () => _shiftYear(1),
                      icon: const Icon(Icons.last_page_rounded, size: 20),
                      color: AppColors.textSecondary,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  for (int c = 0; c < 7; c++)
                    Expanded(
                      child: Center(
                        child: Text(
                          weekdayShort(l10n, c),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
                children: cells,
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  TextButton(
                    onPressed: () => setState(() {
                      final DateTime now = DateTime.now();
                      _selected = DateTime(now.year, now.month, now.day);
                      _syncView();
                    }),
                    child: Text(l10n.today, style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(_selected),
                    child: Text(l10n.done, style: TextStyle(color: accent, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeChip(String label, bool active, Color accent, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          color: active ? accent.withAlpha(40) : Colors.white.withAlpha(10),
          border: Border.all(color: active ? accent.withAlpha(150) : Colors.white.withAlpha(22)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? accent : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _dayCell(DateTime date, String label) {
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;
    final bool selected =
        date.year == _selected.year && date.month == _selected.month && date.day == _selected.day;
    final DateTime now = DateTime.now();
    final bool isToday = date.year == now.year && date.month == now.month && date.day == now.day;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          _selected = date;
        }),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? accent : (isToday ? accent.withAlpha(28) : null),
            border: isToday && !selected ? Border.all(color: accent.withAlpha(150)) : null,
          ),
          child: Text(
            label,
            textDirection: fa ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? const Color(0xFF1A1200) : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
