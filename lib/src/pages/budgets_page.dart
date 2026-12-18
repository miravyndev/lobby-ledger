// Monthly budgets per category with live progress for the current month.

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../domain/ledger_math.dart';
import '../domain/money.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/charts.dart';
import '../widgets/choice_pill.dart';
import '../widgets/common.dart';
import '../widgets/fade_slide.dart';
import '../widgets/glass.dart';

Future<bool?> showBudgetEditor(BuildContext context, {Budget? existing}) {
  return showGlassSheet<bool>(
    context,
    (BuildContext ctx) => BudgetEditorSheet(existing: existing),
  );
}

class BudgetsPage extends StatelessWidget {
  const BudgetsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;
    final DateTime now = DateTime.now();

    final List<BudgetProgress> progress = ledger.budgets
        .map((Budget b) => budgetProgress(b, ledger.transactions, now))
        .toList()
      ..sort((BudgetProgress a, BudgetProgress b) => b.ratio.compareTo(a.ratio));

    int totalLimit = 0;
    int totalSpent = 0;
    for (final BudgetProgress p in progress) {
      totalLimit += p.limitRial;
      totalSpent += p.spentRial;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 140),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.budgets,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
              ),
            ),
            GlassIconButton(
              icon: Icons.add_rounded,
              tooltip: l10n.newBudget,
              onTap: () => showBudgetEditor(context),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          monthYearLabel(now, l10n: l10n, fa: fa, dateStyle: ledger.dateStyle),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        if (progress.isEmpty)
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: <Widget>[
                EmptyState(
                  icon: Icons.savings_rounded,
                  title: l10n.noBudgetsYet,
                  subtitle: l10n.noBudgetsHint,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                  child: PillButton(
                    label: l10n.newBudget,
                    icon: Icons.add_rounded,
                    expand: true,
                    onTap: () => showBudgetEditor(context),
                  ),
                ),
              ],
            ),
          )
        else ...<Widget>[
          FadeSlideIn(
            child: GlassCard(
              blur: true,
              padding: const EdgeInsets.all(20),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[accent.withAlpha(50), Colors.white.withAlpha(10), Colors.white.withAlpha(4)],
              ),
              borderColor: accent.withAlpha(60),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.totalBudgeted,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${formatAmount(totalSpent, l10n: l10n, fa: fa, unit: ledger.unit)} / ${formatAmount(totalLimit, l10n: l10n, fa: fa, unit: ledger.unit)}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 12),
                  ProgressBar(
                    value: totalLimit > 0 ? totalSpent / totalLimit : 0,
                    color: totalSpent > totalLimit ? AppColors.negative : accent,
                    height: 10,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < progress.length; i++)
            FadeSlideIn(
              delayMs: 50 + i * 40,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _BudgetCard(progress: progress[i]),
              ),
            ),
        ],
      ],
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.progress});

  final BudgetProgress progress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Category? cat = ledger.categoryById(progress.budget.categoryId);
    final Color base = cat != null ? Color(cat.color) : AppColors.gold;
    final Color barColor = progress.isOver ? AppColors.negative : base;
    return GlassCard(
      onTap: () => showBudgetEditor(context, existing: progress.budget),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              IconBadge(
                icon: categoryIcon(cat?.iconKey ?? 'other'),
                color: base,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      cat == null ? l10n.noCategory : localizedCategoryName(l10n, cat),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatAmount(progress.spentRial, l10n: l10n, fa: fa, unit: ledger.unit)} / ${formatAmount(progress.limitRial, l10n: l10n, fa: fa, unit: ledger.unit)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Text(
                formatPercent(progress.ratio, fa),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: progress.isOver ? AppColors.negative : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ProgressBar(value: progress.ratio, color: barColor, height: 9),
          const SizedBox(height: 8),
          Text(
            progress.isOver
                ? l10n.overBudgetBy(formatAmount(progress.spentRial - progress.limitRial, l10n: l10n, fa: fa, unit: ledger.unit))
                : '${l10n.remaining}: ${formatAmount(progress.remainingRial, l10n: l10n, fa: fa, unit: ledger.unit)}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: progress.isOver ? AppColors.negative : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class BudgetEditorSheet extends StatefulWidget {
  const BudgetEditorSheet({super.key, this.existing});

  final Budget? existing;

  @override
  State<BudgetEditorSheet> createState() => _BudgetEditorSheetState();
}

class _BudgetEditorSheetState extends State<BudgetEditorSheet> {
  int? _categoryId;
  bool _saving = false;
  bool _initialized = false;
  final TextEditingController _amountCtrl = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final ledger = context.ledger;
    final Budget? existing = widget.existing;
    if (existing != null) {
      _categoryId = existing.categoryId;
      _amountCtrl.text = editableAmount(existing.amountRial, ledger.unit);
    } else {
      final List<Category> cats = ledger.categoriesOf('expense')
          .where((Category c) => ledger.budgetForCategory(c.id ?? -1) == null)
          .toList();
      _categoryId = cats.isNotEmpty ? cats.first.id : null;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final ledger = context.ledger;
    if (_categoryId == null) {
      AppSnack.show(context, l10n.chooseCategoryFirst, error: true);
      return;
    }
    final int decimals = ledger.unit == 'rial' ? 0 : 0;
    final int? typed = parseAmountMinor(_amountCtrl.text, decimals);
    if (typed == null || typed <= 0) {
      AppSnack.show(context, l10n.enterAmount, error: true);
      return;
    }
    final int limitRial = ledger.unit == 'rial' ? typed : typed * 10;
    final Budget? existingForCategory = ledger.budgetForCategory(_categoryId!);
    if (existingForCategory != null && existingForCategory.id != widget.existing?.id) {
      AppSnack.show(context, l10n.categoryHasBudget, error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await ledger.saveBudget(Budget(
        id: widget.existing?.id,
        categoryId: _categoryId!,
        amountRial: limitRial,
        period: 'monthly',
        createdAt: widget.existing?.createdAt ?? DateTime.now().millisecondsSinceEpoch,
      ));
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        AppSnack.show(context, l10n.errorGeneric, error: true);
      }
    }
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final int? id = widget.existing?.id;
    if (id == null) {
      return;
    }
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.deleteBudgetQuestion,
      message: l10n.deleteBudgetMessage,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !mounted) {
      return;
    }
    await context.ledger.deleteBudget(id);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final Color accent = Theme.of(context).colorScheme.primary;
    final List<Category> cats = ledger.categoriesOf('expense');

    return SheetSurface(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    widget.existing == null ? l10n.newBudget : l10n.editBudget,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
                GlassIconButton(icon: Icons.close_rounded, size: 36, onTap: () => Navigator.of(context).pop()),
              ],
            ),
            const SizedBox(height: 16),
            Text(l10n.category, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final Category c in cats)
                  ChoicePill(
                    label: localizedCategoryName(l10n, c),
                    icon: categoryIcon(c.iconKey),
                    color: Color(c.color),
                    selected: _categoryId == c.id,
                    onTap: () => setState(() => _categoryId = c.id),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(l10n.monthlyLimit, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.enterAmount,
                hintStyle: const TextStyle(fontSize: 16, color: AppColors.textMuted, fontWeight: FontWeight.w500),
                suffixText: unitLabel(l10n, ledger.unit),
                suffixStyle: const TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w700),
                filled: true,
                fillColor: Colors.white.withAlpha(12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: Colors.white.withAlpha(24)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: accent, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                if (widget.existing != null) ...<Widget>[
                  GlassIconButton(
                    icon: Icons.delete_outline_rounded,
                    color: AppColors.negative,
                    onTap: _delete,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: PillButton(
                    label: l10n.save,
                    icon: Icons.check_rounded,
                    expand: true,
                    enabled: !_saving,
                    onTap: _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
