// Reports by month or year in whichever calendar the app is showing: income
// vs expense, a donut of spending by category, the biggest categories, and a
// six-month trend.

import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../data/models.dart';
import '../domain/date_utils.dart';
import '../domain/jalali.dart';
import '../domain/ledger_math.dart';
import '../domain/money.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import '../widgets/charts.dart';
import '../widgets/choice_pill.dart';
import '../widgets/common.dart';
import '../widgets/fade_slide.dart';
import '../widgets/glass.dart';

String shortMonthName(String name) {
  if (name.length > 3) {
    return name.substring(0, 3);
  }
  return name;
}

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  String _mode = 'month';
  DateTime _anchor = DateTime.now();

  bool _jalaliNow() {
    final ledger = context.ledger;
    return usesJalali(ledger.dateStyle, context.isFa);
  }

  void _shift(int delta) {
    setState(() {
      if (_jalaliNow()) {
        final JalaliDate j = gregorianToJalali(_anchor);
        if (_mode == 'month') {
          final List<int> next = normalizeJalaliMonth(j.year, j.month + delta);
          _anchor = jalaliToGregorian(next[0], next[1], 1);
        } else {
          _anchor = jalaliToGregorian(j.year + delta, j.month, 1);
        }
      } else {
        if (_mode == 'month') {
          _anchor = DateTime(_anchor.year, _anchor.month + delta, 1);
        } else {
          _anchor = DateTime(_anchor.year + delta, _anchor.month, 1);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;
    final bool jalali = usesJalali(ledger.dateStyle, fa);

    final int year;
    final int month;
    if (jalali) {
      final JalaliDate j = gregorianToJalali(_anchor);
      year = j.year;
      month = j.month;
    } else {
      year = _anchor.year;
      month = _anchor.month;
    }

    final String fromKey;
    final String toKey;
    final String title;
    if (jalali) {
      if (_mode == 'month') {
        fromKey = dateKey(jalaliMonthStart(year, month));
        toKey = dateKey(jalaliNextMonthStart(year, month));
        title = jalaliMonthYear(JalaliDate(year, month, 1), l10n: l10n, fa: fa);
      } else {
        fromKey = dateKey(jalaliYearStart(year));
        toKey = dateKey(jalaliNextYearStart(year));
        title = fa ? toPersianDigits('$year') : '$year';
      }
    } else {
      if (_mode == 'month') {
        fromKey = dateKey(DateTime(year, month, 1));
        toKey = dateKey(DateTime(year, month + 1, 1));
        title = '${gregorianMonthName(l10n, month)} ${fa ? toPersianDigits('$year') : '$year'}';
      } else {
        fromKey = dateKey(DateTime(year, 1, 1));
        toKey = dateKey(DateTime(year + 1, 1, 1));
        title = fa ? toPersianDigits('$year') : '$year';
      }
    }

    final Totals totals = totalsBetween(ledger.transactions, fromKey, toKey);
    final List<CategoryTotal> expCats =
        categoryTotals(ledger.transactions, kind: 'expense', fromKey: fromKey, toKey: toKey);
    final List<CategoryTotal> incCats =
        categoryTotals(ledger.transactions, kind: 'income', fromKey: fromKey, toKey: toKey);
    final bool hasData = totals.incomeRial > 0 || totals.expenseRial > 0;

    // Donut slices: top five categories, the rest folded into "Other".
    final List<DonutSliceData> slices = <DonutSliceData>[];
    final List<_CatLine> lines = <_CatLine>[];
    int otherTotal = 0;
    for (int i = 0; i < expCats.length; i++) {
      final CategoryTotal ct = expCats[i];
      final Category? cat = ledger.categoryById(ct.categoryId);
      final Color color = cat != null ? Color(cat.color) : AppColors.gold;
      if (i < 5) {
        slices.add(DonutSliceData(value: ct.totalRial.toDouble(), color: color));
        lines.add(_CatLine(
          name: cat == null ? l10n.noCategory : localizedCategoryName(l10n, cat),
          color: color,
          icon: cat?.iconKey ?? 'other',
          amountRial: ct.totalRial,
          share: totals.expenseRial > 0 ? ct.totalRial / totals.expenseRial : 0,
        ));
      } else {
        otherTotal += ct.totalRial;
      }
    }
    if (otherTotal > 0) {
      slices.add(DonutSliceData(value: otherTotal.toDouble(), color: AppColors.textMuted));
      lines.add(_CatLine(
        name: l10n.otherCategories,
        color: AppColors.textMuted,
        icon: 'other',
        amountRial: otherTotal,
        share: totals.expenseRial > 0 ? otherTotal / totals.expenseRial : 0,
      ));
    }

    // Trend bars.
    final List<BarGroup> bars = <BarGroup>[];
    if (_mode == 'month') {
      if (jalali) {
        final JalaliDate j = gregorianToJalali(_anchor);
        for (int i = 5; i >= 0; i--) {
          final List<int> ym = normalizeJalaliMonth(j.year, j.month - i);
          final Totals t = totalsBetween(
            ledger.transactions,
            dateKey(jalaliMonthStart(ym[0], ym[1])),
            dateKey(jalaliNextMonthStart(ym[0], ym[1])),
          );
          bars.add(BarGroup(
            label: shortMonthName(jalaliMonthName(l10n, ym[1])),
            income: t.incomeRial.toDouble(),
            expense: t.expenseRial.toDouble(),
          ));
        }
      } else {
        for (int i = 5; i >= 0; i--) {
          final DateTime m = DateTime(_anchor.year, _anchor.month - i, 1);
          final Totals t = totalsBetween(
            ledger.transactions,
            dateKey(m),
            dateKey(DateTime(m.year, m.month + 1, 1)),
          );
          bars.add(BarGroup(
            label: shortMonthName(gregorianMonthName(l10n, m.month)),
            income: t.incomeRial.toDouble(),
            expense: t.expenseRial.toDouble(),
          ));
        }
      }
    } else {
      if (jalali) {
        for (int m = 1; m <= 12; m++) {
          final Totals t = totalsBetween(
            ledger.transactions,
            dateKey(jalaliMonthStart(year, m)),
            dateKey(jalaliNextMonthStart(year, m)),
          );
          bars.add(BarGroup(
            label: shortMonthName(jalaliMonthName(l10n, m)),
            income: t.incomeRial.toDouble(),
            expense: t.expenseRial.toDouble(),
          ));
        }
      } else {
        for (int m = 1; m <= 12; m++) {
          final Totals t = totalsBetween(
            ledger.transactions,
            dateKey(DateTime(year, m, 1)),
            dateKey(DateTime(year, m + 1, 1)),
          );
          bars.add(BarGroup(
            label: shortMonthName(gregorianMonthName(l10n, m)),
            income: t.incomeRial.toDouble(),
            expense: t.expenseRial.toDouble(),
          ));
        }
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 140),
      children: <Widget>[
        Text(
          l10n.reports,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            ChoicePill(
              label: l10n.month,
              selected: _mode == 'month',
              dense: true,
              onTap: () => setState(() => _mode = 'month'),
            ),
            const SizedBox(width: 8),
            ChoicePill(
              label: l10n.year,
              selected: _mode == 'year',
              dense: true,
              onTap: () => setState(() => _mode = 'year'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          radius: 20,
          child: Row(
            children: <Widget>[
              GlassIconButton(icon: Icons.chevron_left_rounded, size: 36, onTap: () => _shift(-1)),
              Expanded(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              GlassIconButton(icon: Icons.chevron_right_rounded, size: 36, onTap: () => _shift(1)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (!hasData)
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: EmptyState(
              icon: Icons.pie_chart_rounded,
              title: l10n.noData,
              subtitle: l10n.noDataHint,
            ),
          )
        else ...<Widget>[
          FadeSlideIn(
            child: GlassCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _ReportStat(
                          label: l10n.income,
                          value: formatAmount(totals.incomeRial, l10n: l10n, fa: fa, unit: ledger.unit),
                          color: AppColors.positive,
                        ),
                      ),
                      Expanded(
                        child: _ReportStat(
                          label: l10n.expense,
                          value: formatAmount(totals.expenseRial, l10n: l10n, fa: fa, unit: ledger.unit),
                          color: AppColors.negative,
                        ),
                      ),
                      Expanded(
                        child: _ReportStat(
                          label: l10n.net,
                          value: formatAmount(totals.netRial, l10n: l10n, fa: fa, unit: ledger.unit),
                          color: totals.netRial >= 0 ? AppColors.positive : AppColors.negative,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (expCats.isNotEmpty) ...<Widget>[
            SectionTitle(title: l10n.byCategory),
            FadeSlideIn(
              delayMs: 80,
              child: GlassCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        DonutChart(
                          slices: slices,
                          size: 138,
                          stroke: 18,
                          center: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                l10n.expense,
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatCompact(totals.expenseRial, fa: fa, unit: ledger.unit),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              for (int i = 0; i < lines.length && i < 5; i++) ...<Widget>[
                                if (i > 0) const SizedBox(height: 8),
                                Row(
                                  children: <Widget>[
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(color: lines[i].color, shape: BoxShape.circle),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        lines[i].name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                      ),
                                    ),
                                    Text(
                                      formatPercent(lines[i].share, fa),
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    for (int i = 0; i < lines.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          Expanded(
                            flex: 3,
                            child: Text(
                              lines[i].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Expanded(
                            flex: 4,
                            child: ProgressBar(value: lines[i].share, color: lines[i].color, height: 8),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            formatAmount(lines[i].amountRial, l10n: l10n, fa: fa, unit: ledger.unit),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          SectionTitle(title: _mode == 'month' ? l10n.lastSixMonths : l10n.monthlyTrend),
          FadeSlideIn(
            delayMs: 120,
            child: GlassCard(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
              child: Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      LegendItem(color: AppColors.positive, label: l10n.income),
                      const SizedBox(width: 16),
                      LegendItem(color: AppColors.negative, label: l10n.expense),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GroupedBars(
                    groups: bars,
                    height: 140,
                    labelStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          if (incCats.isNotEmpty) ...<Widget>[
            SectionTitle(title: l10n.incomeByCategory),
            FadeSlideIn(
              delayMs: 160,
              child: GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < incCats.length && i < 5; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              _categoryLabel(ledger.categoryById(incCats[i].categoryId), l10n),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            formatAmount(incCats[i].totalRial, l10n: l10n, fa: fa, unit: ledger.unit),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.positive),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  String _categoryLabel(Category? cat, AppLocalizations l10n) {
    if (cat == null) {
      return l10n.noCategory;
    }
    return localizedCategoryName(l10n, cat);
  }
}

class _CatLine {
  const _CatLine({
    required this.name,
    required this.color,
    required this.icon,
    required this.amountRial,
    required this.share,
  });

  final String name;
  final Color color;
  final String icon;
  final int amountRial;
  final double share;
}

class _ReportStat extends StatelessWidget {
  const _ReportStat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
        ),
      ],
    );
  }
}
