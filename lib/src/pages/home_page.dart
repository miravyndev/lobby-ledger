// Dashboard: total balance, this month's income and expense, quick add,
// budget progress, debts at a glance and the latest transactions.

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../domain/date_utils.dart';
import '../domain/jalali.dart';
import '../domain/ledger_math.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/fade_slide.dart';
import '../widgets/glass.dart';
import '../widgets/tx_tile.dart';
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
    final DateTime now = DateTime.now();
    final Totals month = monthTotals(ledger.transactions, now);
    final int total = totalBalance(ledger.accounts, ledger.transactions);
    final DebtTotals debts = debtTotals(ledger.debts);
    final List<LedgerTx> recent = ledger.transactions.take(6).toList();
    final List<BudgetProgress> progress = ledger.budgets
        .map((Budget b) => budgetProgress(b, ledger.transactions, now))
        .toList()
      ..sort((BudgetProgress a, BudgetProgress b) => b.ratio.compareTo(a.ratio));
    final JalaliDate jNow = gregorianToJalali(now);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 140),
      children: <Widget>[
        FadeSlideIn(
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.appName,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.appTagline,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (ledger.lockEnabled && ledger.pinHash.isNotEmpty)
                GlassIconButton(
                  icon: Icons.lock_rounded,
                  tooltip: l10n.lock,
                  onTap: () => ledger.lockNow(),
                ),
              const SizedBox(width: 8),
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
          delayMs: 60,
          child: GlassCard(
            blur: true,
            padding: const EdgeInsets.all(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                accent.withAlpha(58),
                Colors.white.withAlpha(12),
                Colors.white.withAlpha(4),
              ],
            ),
            borderColor: accent.withAlpha(70),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        l10n.totalBalance,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                      ),
                    ),
                    Text(
                      jalaliMonthYear(jNow, l10n: l10n, fa: fa),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: total.toDouble()),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (BuildContext context, double value, Widget? child) {
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        formatAmount(value.round(), l10n: l10n, fa: fa, unit: ledger.unit),
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                          letterSpacing: 0.2,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _MiniStat(
                        label: l10n.income,
                        value: formatAmount(month.incomeRial, l10n: l10n, fa: fa, unit: ledger.unit),
                        icon: Icons.arrow_upward_rounded,
                        color: AppColors.positive,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MiniStat(
                        label: l10n.expense,
                        value: formatAmount(month.expenseRial, l10n: l10n, fa: fa, unit: ledger.unit),
                        icon: Icons.arrow_downward_rounded,
                        color: AppColors.negative,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          delayMs: 120,
          child: Row(
            children: <Widget>[
              Expanded(
                child: PillButton(
                  label: l10n.expense,
                  icon: Icons.arrow_downward_rounded,
                  color: AppColors.negative,
                  expand: true,
                  onTap: () => showTxEditor(context, initialKind: 'expense'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PillButton(
                  label: l10n.income,
                  icon: Icons.arrow_upward_rounded,
                  color: AppColors.positive,
                  expand: true,
                  onTap: () => showTxEditor(context, initialKind: 'income'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PillButton(
                  label: l10n.transfer,
                  icon: Icons.swap_horiz_rounded,
                  filled: false,
                  expand: true,
                  onTap: () => showTxEditor(context, initialKind: 'transfer'),
                ),
              ),
            ],
          ),
        ),
        if (progress.isNotEmpty) ...<Widget>[
          SectionTitle(
            title: l10n.budgetsThisMonth,
            actionLabel: l10n.manageBudgets,
            onAction: () => onOpenTab(3),
          ),
          FadeSlideIn(
            delayMs: 160,
            child: GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < progress.length && i < 3; i++) ...<Widget>[
                    if (i > 0) const SizedBox(height: 14),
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
            delayMs: 180,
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
                  Container(width: 1, height: 36, color: Colors.white.withAlpha(20)),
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
                  padding: const EdgeInsets.symmetric(vertical: 8),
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
                      for (final LedgerTx tx in recent)
                        TxTile(
                          tx: tx,
                          showDate: true,
                          onTap: () => showTxEditor(context, existing: tx),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(46),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color),
            ),
          ),
        ],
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
            Expanded(
              child: Text(
                cat?.name ?? l10n.noCategory,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              progress.isOver
                  ? l10n.overBudgetBy(formatAmount(progress.spentRial - progress.limitRial, l10n: l10n, fa: fa, unit: ledger.unit))
                  : '${formatCompact(progress.spentRial, fa: fa, unit: ledger.unit)} / ${formatCompact(progress.limitRial, fa: fa, unit: ledger.unit)}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: progress.isOver ? AppColors.negative : AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ProgressBar(value: progress.ratio, color: bar, height: 8),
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
