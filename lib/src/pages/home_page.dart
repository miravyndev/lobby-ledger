// Dashboard, v0.3.0: the balance hero with an arch watermark, this month's
// flow, a 7-day spend strip, quick actions, budget pace, debts at a glance
// and the latest transactions.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../domain/ledger_math.dart';
import '../domain/money.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/fade_slide.dart';
import '../widgets/glass.dart';
import '../widgets/lobby_mark.dart';
import '../widgets/tx_tile.dart';
import 'rates_page.dart';
import 'tx_editor_sheet.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;
    final Color deep = accentDeepColor(ledger.accentIndex);
    final DateTime now = DateTime.now();
    final Totals month = monthTotals(ledger.transactions, now);
    final int total = totalBalance(ledger.accounts, ledger.transactions);
    final int net = month.incomeRial - month.expenseRial;
    final DebtTotals debts = debtTotals(ledger.debts);
    final List<LedgerTx> recent = ledger.transactions.take(6).toList();
    final List<BudgetProgress> progress = ledger.budgets
        .map((Budget b) => budgetProgress(b, ledger.transactions, now))
        .toList()
      ..sort((BudgetProgress a, BudgetProgress b) => b.ratio.compareTo(a.ratio));

    // Last seven days of spending, oldest first.
    final DateTime today = DateTime(now.year, now.month, now.day);
    final List<int> week = List<int>.filled(7, 0);
    for (final LedgerTx tx in ledger.transactions) {
      if (tx.kind != 'expense') {
        continue;
      }
      final DateTime d = dateFromKey(tx.date);
      final int diff = today.difference(DateTime(d.year, d.month, d.day)).inDays;
      if (diff >= 0 && diff < 7) {
        week[6 - diff] += tx.amountRial;
      }
    }
    final int weekMax = week.fold<int>(0, (int a, int b) => math.max(a, b));
    final int flowTotal = month.incomeRial + month.expenseRial;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 150),
      children: <Widget>[
        FadeSlideIn(
          child: Row(
            children: <Widget>[
              LobbyBadge(size: 44, accent: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(l10n.appName, style: AppText.screenTitle.copyWith(fontSize: 22)),
                    const SizedBox(height: 2),
                    Text(l10n.appTagline, style: AppText.caption.copyWith(fontSize: 11.5)),
                  ],
                ),
              ),
              if (ledger.lockEnabled && ledger.pinHash.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: GlassIconButton(
                    icon: Icons.lock_rounded,
                    tooltip: l10n.lock,
                    onTap: () => ledger.lockNow(),
                  ),
                ),
              GlassIconButton(
                icon: Icons.settings_rounded,
                tooltip: l10n.settings,
                onTap: () => onOpenTab(4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FadeSlideIn(
          delayMs: 50,
          child: GlassCard(
            blur: true,
            elevated: true,
            radius: 32,
            padding: const EdgeInsets.all(22),
            gradient: LobbyGradients.accent(accent, deep, top: 0.34),
            borderColor: accent.withAlpha(78),
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                PositionedDirectional(
                  top: -44,
                  end: -34,
                  child: ArchWatermark(size: 210, color: accent, opacity: 0.13),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            l10n.totalBalance,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black.withAlpha(70),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.white.withAlpha(24)),
                          ),
                          child: Text(
                            monthYearLabel(now, l10n: l10n, fa: fa, dateStyle: ledger.dateStyle),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: total.toDouble()),
                      duration: const Duration(milliseconds: 950),
                      curve: Curves.easeOutCubic,
                      builder: (BuildContext context, double value, Widget? child) {
                        return FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: <Widget>[
                              Text(
                                formatRialNumber(value.round(), unit: ledger.unit, persian: fa),
                                style: AppText.display,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                unitLabel(l10n, ledger.unit),
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: accent),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    if (flowTotal > 0) ...<Widget>[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: SizedBox(
                          height: 8,
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                flex: math.max(1, (month.incomeRial * 1000 / flowTotal).round()),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(colors: <Color>[Color(0xFF1FA97A), AppColors.positive]),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                flex: math.max(1, (month.expenseRial * 1000 / flowTotal).round()),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(colors: <Color>[Color(0xFFB5424E), AppColors.negative]),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _FlowStat(
                            label: l10n.income,
                            value: formatCompact(month.incomeRial, fa: fa, unit: ledger.unit),
                            icon: Icons.south_west_rounded,
                            color: AppColors.positive,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _FlowStat(
                            label: l10n.expense,
                            value: formatCompact(month.expenseRial, fa: fa, unit: ledger.unit),
                            icon: Icons.north_east_rounded,
                            color: AppColors.negative,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _FlowStat(
                            label: l10n.homeNet,
                            value: formatCompact(net, fa: fa, unit: ledger.unit),
                            icon: net >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                            color: net >= 0 ? accent : AppColors.negative,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          delayMs: 100,
          child: GlassCard(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        l10n.homeWeek,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
                      ),
                    ),
                    Text(
                      formatCompact(week.fold<int>(0, (int a, int b) => a + b), fa: fa, unit: ledger.unit),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 54,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (BuildContext context, double t, Widget? child) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          for (int i = 0; i < 7; i++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: <Widget>[
                                    Container(
                                      height: weekMax > 0 ? math.max(4.0, 38.0 * week[i] / weekMax * t) : 4.0,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(6),
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: i == 6
                                              ? <Color>[accent, accentDeepColor(ledger.accentIndex)]
                                              : <Color>[Colors.white.withAlpha(64), Colors.white.withAlpha(22)],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      weekdayShort(l10n, (today.subtract(Duration(days: 6 - i)).weekday + 1) % 7),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: i == 6 ? accent : AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          delayMs: 140,
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _QuickAction(
                    label: l10n.expense,
                    icon: Icons.north_east_rounded,
                    color: AppColors.negative,
                    onTap: () => showTxEditor(context, initialKind: 'expense'),
                  ),
                ),
                Expanded(
                  child: _QuickAction(
                    label: l10n.income,
                    icon: Icons.south_west_rounded,
                    color: AppColors.positive,
                    onTap: () => showTxEditor(context, initialKind: 'income'),
                  ),
                ),
                Expanded(
                  child: _QuickAction(
                    label: l10n.transfer,
                    icon: Icons.swap_horiz_rounded,
                    color: accent,
                    onTap: () => showTxEditor(context, initialKind: 'transfer'),
                  ),
                ),
                Expanded(
                  child: _QuickAction(
                    label: l10n.navRates,
                    icon: Icons.currency_exchange_rounded,
                    color: AppColors.gold,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (BuildContext ctx) => const RatesPage()),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (progress.isNotEmpty) ...<Widget>[
          SectionTitle(
            title: l10n.budgetsThisMonth,
            actionLabel: l10n.manageBudgets,
            onAction: () => onOpenTab(3),
          ),
          FadeSlideIn(
            delayMs: 180,
            child: GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < progress.length && i < 3; i++) ...<Widget>[
                    if (i > 0) const SizedBox(height: 16),
                    _BudgetLine(progress: progress[i]),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (debts.owedToMeRial > 0 || debts.iOweRial > 0) ...<Widget>[
          SectionTitle(
            title: l10n.debts,
            actionLabel: l10n.viewAll,
            onAction: () => onOpenTab(4),
          ),
          FadeSlideIn(
            delayMs: 200,
            child: GlassCard(
              padding: const EdgeInsets.all(16),
              onTap: () => onOpenTab(4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _DebtStat(
                      label: l10n.owedToMe,
                      value: formatAmount(debts.owedToMeRial, l10n: l10n, fa: fa, unit: ledger.unit),
                      icon: Icons.call_received_rounded,
                      color: AppColors.positive,
                    ),
                  ),
                  Container(width: 1, height: 38, color: Colors.white.withAlpha(20)),
                  Expanded(
                    child: _DebtStat(
                      label: l10n.iOwe,
                      value: formatAmount(debts.iOweRial, l10n: l10n, fa: fa, unit: ledger.unit),
                      icon: Icons.call_made_rounded,
                      color: AppColors.negative,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        SectionTitle(
          title: l10n.recentTransactions,
          actionLabel: l10n.viewAll,
          onAction: () => onOpenTab(1),
        ),
        FadeSlideIn(
          delayMs: 220,
          child: recent.isEmpty
              ? GlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: EmptyState(
                    icon: Icons.receipt_long_rounded,
                    title: l10n.noTransactionsYet,
                    subtitle: l10n.noTransactionsHint,
                  ),
                )
              : GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < recent.length; i++) ...<Widget>[
                        if (i > 0) Divider(height: 1, color: Colors.white.withAlpha(14)),
                        TxTile(
                          tx: recent[i],
                          showDate: true,
                          onTap: () => showTxEditor(context, existing: recent[i]),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _FlowStat extends StatelessWidget {
  const _FlowStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(64),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withAlpha(40),
                ),
                child: Icon(icon, size: 12, color: color),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color, fontFeatures: AppText.tabular),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[color.withAlpha(60), color.withAlpha(18)],
                ),
                border: Border.all(color: color.withAlpha(96)),
              ),
              child: Icon(icon, size: 22, color: color),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _BudgetLine extends StatelessWidget {
  const _BudgetLine({required this.progress});

  final BudgetProgress progress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Category? cat = ledger.categoryById(progress.budget.categoryId);
    final Color base = cat != null ? Color(cat.color) : AppColors.gold;
    final Color bar = progress.isOver ? AppColors.negative : base;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            if (cat != null) ...<Widget>[
              IconBadge(icon: categoryIcon(cat.iconKey), color: base, size: 30, radius: 10, iconSize: 15),
              const SizedBox(width: 9),
            ],
            Expanded(
              child: Text(
                cat == null ? l10n.noCategory : localizedCategoryName(l10n, cat),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              formatPercent(progress.ratio, fa),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: bar),
            ),
          ],
        ),
        const SizedBox(height: 9),
        ProgressBar(value: progress.ratio, color: bar, height: 8),
        const SizedBox(height: 7),
        Text(
          progress.isOver
              ? l10n.overBudgetBy(formatAmount(progress.spentRial - progress.limitRial, l10n: l10n, fa: fa, unit: ledger.unit))
              : '${formatCompact(progress.spentRial, fa: fa, unit: ledger.unit)} / ${formatCompact(progress.limitRial, fa: fa, unit: ledger.unit)}',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: progress.isOver ? AppColors.negative : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _DebtStat extends StatelessWidget {
  const _DebtStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color)),
          ),
        ],
      ),
    );
  }
}
