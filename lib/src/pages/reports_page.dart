// Reports by Jalali month or Jalali year: income vs expense, a donut of
// spending by category, the biggest categories, and a six-month trend.

import 'package:flutter/material.dart';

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
  late int _jy;
  late int _jm;

  @override
  void initState() {
    super.initState();
    final JalaliDate j = gregorianToJalali(DateTime.now());
    _jy = j.year;
    _jm = j.month;
  }

  void _shift(int delta) {
    setState(() {
      if (_mode == 'month') {
        final List<int> next = normalizeJalaliMonth(_jy, _jm + delta);
        _jy = next[0];
        _jm = next[1];
      } else {
        _jy += delta;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;

    final String fromKey = _mode == 'month'
        ? dateKey(jalaliMonthStart(_jy, _jm))
        : dateKey(jalaliYearStart(_jy));
    final String toKey = _mode == 'month'
        ? dateKey(jalaliNextMonthStart(_jy, _jm))
        : dateKey(jalaliNextYearStart(_jy));

    final Totals totals = totalsBetween(ledger.transactions, fromKey, toKey);
    final List<CategoryTotal> expCats =
        categoryTotals(ledger.transactions, kind: 'expense', fromKey: fromKey, toKey: toKey);
    final List<CategoryTotal> incCats =
        categoryTotals(ledger.transactions, kind: 'income', fromKey: fromKey, toKey: toKey);
    final bool hasData = totals.incomeRial > 0 || totals.expenseRial > 0;

    final String title = _mode == 'month'
        ? jalaliMonthYear(JalaliDate(_jy, _jm, 1), l10n: l10n, fa: fa)
        : (fa ? toPersianDigits('$_jy') : '$_jy');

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
          name: cat?.name ?? l10n.noCategory,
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
      for (int i = 5; i >= 0; i--) {
        final List<int> ym = normalizeJalaliMonth(_jy, _jm - i);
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
      for (int m = 1; m <= 12; m++) {
        final Totals t = totalsBetween(
          ledger.transactions,
          dateKey(jalaliMonthStart(_jy, m)),
          dateKey(jalaliNextMonthStart(_jy, m)),
        );
        bars.add(BarGroup(
          label: shortMonthName(jalaliMonthName(l10n, m)),
          income: t.incomeRial.toDouble(),
          expense: t.expenseRial.toDouble(),
        ));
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
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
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
                    labelStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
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
                              ledger.categoryById(incCats[i].categoryId)?.name ?? l10n.noCategory,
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
