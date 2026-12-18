// Debts and loans: who owes whom, how much is paid and how much is left.

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../domain/date_utils.dart';
import '../domain/ledger_math.dart';
import '../domain/money.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/charts.dart';
import '../widgets/choice_pill.dart';
import '../widgets/common.dart';
import '../widgets/glass.dart';
import '../widgets/jalali_picker.dart';
import '../widgets/page_frame.dart';

Future<bool?> showDebtEditor(BuildContext context, {Debt? existing}) {
  return showGlassSheet<bool>(
    context,
    (BuildContext ctx) => DebtEditorSheet(existing: existing),
  );
}

class DebtsPage extends StatelessWidget {
  const DebtsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;
    final DebtTotals totals = debtTotals(ledger.debts);
    final List<Debt> open = ledger.debts.where((Debt d) => !d.closed && d.remainingRial > 0).toList();
    final List<Debt> settled = ledger.debts.where((Debt d) => d.closed || d.remainingRial <= 0).toList();

    return PageFrame(
      title: l10n.debts,
      trailing: GlassIconButton(
        icon: Icons.add_rounded,
        tooltip: l10n.newDebt,
        onTap: () => showDebtEditor(context),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          if (ledger.debts.isNotEmpty)
            GlassCard(
              blur: true,
              padding: const EdgeInsets.all(18),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[accent.withAlpha(46), Colors.white.withAlpha(10), Colors.white.withAlpha(4)],
              ),
              borderColor: accent.withAlpha(56),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _Total(
                      label: l10n.owedToMe,
                      value: formatAmount(totals.owedToMeRial, l10n: l10n, fa: fa, unit: ledger.unit),
                      color: AppColors.positive,
                      icon: Icons.call_received_rounded,
                    ),
                  ),
                  Container(width: 1, height: 40, color: Colors.white.withAlpha(20)),
                  Expanded(
                    child: _Total(
                      label: l10n.iOwe,
                      value: formatAmount(totals.iOweRial, l10n: l10n, fa: fa, unit: ledger.unit),
                      color: AppColors.negative,
                      icon: Icons.call_made_rounded,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          if (ledger.debts.isEmpty)
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: <Widget>[
                  EmptyState(icon: Icons.people_alt_rounded, title: l10n.noDebts, subtitle: l10n.noDebtsHint),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                    child: PillButton(
                      label: l10n.newDebt,
                      icon: Icons.add_rounded,
                      expand: true,
                      onTap: () => showDebtEditor(context),
                    ),
                  ),
                ],
              ),
            ),
          for (final Debt d in open)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _DebtCard(debt: d),
            ),
          if (settled.isNotEmpty) ...<Widget>[
            SectionTitle(title: l10n.settledTag),
            for (final Debt d in settled)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _DebtCard(debt: d),
              ),
          ],
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.value, required this.color, required this.icon});

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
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
            child: Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
          ),
        ],
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({required this.debt});

  final Debt debt;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final bool owe = debt.direction == 'i_owe';
    final Color tint = owe ? AppColors.negative : AppColors.positive;
    final double ratio = debt.amountRial > 0 ? debt.paidRial / debt.amountRial : 0;
    final bool done = debt.closed || debt.remainingRial <= 0;

    return GlassCard(
      padding: const EdgeInsets.all(16),
      onTap: () => showDebtEditor(context, existing: debt),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              IconBadge(
                icon: owe ? Icons.call_made_rounded : Icons.call_received_rounded,
                color: tint,
                size: 42,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      debt.person.isEmpty ? '-' : debt.person,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      owe ? l10n.iOweLabel : l10n.owedToMeLabel,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: tint),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    done ? l10n.settled : formatAmount(debt.remainingRial, l10n: l10n, fa: fa, unit: ledger.unit),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: done ? AppColors.textSecondary : AppColors.textPrimary,
                    ),
                  ),
                  if (!done)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '${l10n.paidAmount}: ${formatCompact(debt.paidRial, fa: fa, unit: ledger.unit)}',
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          ProgressBar(value: ratio.clamp(0.0, 1.0).toDouble(), color: tint, height: 7),
          if (debt.dueDate != null || debt.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                if (debt.dueDate != null) ...<Widget>[
                  const Icon(Icons.event_rounded, size: 13, color: AppColors.textMuted),
                  const SizedBox(width: 4),
                  Text(
                    formatDateLabel(parseDateKey(debt.dueDate!), l10n: l10n, fa: fa, dateStyle: ledger.dateStyle),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                  ),
                  if (debt.note.isNotEmpty) const SizedBox(width: 10),
                ],
                if (debt.note.isNotEmpty)
                  Expanded(
                    child: Text(
                      debt.note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class DebtEditorSheet extends StatefulWidget {
  const DebtEditorSheet({super.key, this.existing});

  final Debt? existing;

  @override
  State<DebtEditorSheet> createState() => _DebtEditorSheetState();
}

class _DebtEditorSheetState extends State<DebtEditorSheet> {
  final TextEditingController _personCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  String _direction = 'i_owe';
  DateTime? _dueDate;
  bool _saving = false;
  bool _initialized = false;
  Debt? _current;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final Debt? d = widget.existing;
    _current = d;
    if (d != null) {
      _personCtrl.text = d.person;
      _direction = d.direction;
      _noteCtrl.text = d.note;
      _amountCtrl.text = editableAmount(d.amountRial, context.ledger.unit);
      if (d.dueDate != null) {
        _dueDate = parseDateKey(d.dueDate!);
      }
    }
  }

  @override
  void dispose() {
    _personCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final DateTime? picked = await showJalaliDatePicker(context, initial: _dueDate ?? DateTime.now());
    if (picked != null && mounted) {
      setState(() => _dueDate = picked);
    }
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final ledger = context.ledger;
    final String person = _personCtrl.text.trim();
    if (person.isEmpty) {
      AppSnack.show(context, l10n.nameRequired, error: true);
      return;
    }
    final int? typed = parseAmountMinor(_amountCtrl.text, 0);
    if (typed == null || typed <= 0) {
      AppSnack.show(context, l10n.enterAmount, error: true);
      return;
    }
    final int totalRial = ledger.unit == 'rial' ? typed : typed * 10;
    final Debt? existing = _current;
    final int paid = existing?.paidRial ?? 0;
    setState(() => _saving = true);
    try {
      await ledger.saveDebt(Debt(
        id: existing?.id,
        person: person,
        direction: _direction,
        amountRial: totalRial,
        paidRial: paid > totalRial ? totalRial : paid,
        dueDate: _dueDate == null ? null : dateKey(_dueDate!),
        note: _noteCtrl.text.trim(),
        createdAt: existing?.createdAt ?? 0,
        closed: existing != null && paid >= totalRial,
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
    final Debt? d = _current;
    if (d?.id == null) {
      return;
    }
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.deleteDebtQuestion,
      message: l10n.deleteDebtMessage,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !mounted) {
      return;
    }
    await context.ledger.deleteDebt(d!.id!);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _recordPayment() async {
    final Debt? d = _current;
    if (d == null || d.id == null) {
      return;
    }
    final l10n = context.l10n;
    final ledger = context.ledger;
    final TextEditingController ctrl = TextEditingController();
    final int? result = await showDialog<int>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceHigh,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          title: Text(l10n.addPayment, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            decoration: InputDecoration(
              hintText: l10n.paymentAmount,
              suffixText: unitLabel(l10n, ledger.unit),
              filled: true,
              fillColor: Colors.white.withAlpha(12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.cancel, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
            ),
            TextButton(
              onPressed: () {
                final int? typed = parseAmountMinor(ctrl.text, 0);
                if (typed != null && typed > 0) {
                  Navigator.of(ctx).pop(typed);
                }
              },
              child: Text(l10n.save, style: TextStyle(fontWeight: FontWeight.w800, color: Theme.of(ctx).colorScheme.primary)),
            ),
          ],
        );
      },
    );
    if (result == null || !mounted) {
      return;
    }
    final int rial = ledger.unit == 'rial' ? result : result * 10;
    if (rial > d.remainingRial) {
      AppSnack.show(context, l10n.paymentTooBig, error: true);
      return;
    }
    await ledger.recordDebtPayment(d, rial);
    final Debt? updated = context.ledger.debts.where((Debt x) => x.id == d.id).isNotEmpty
        ? context.ledger.debts.firstWhere((Debt x) => x.id == d.id)
        : null;
    if (mounted) {
      setState(() {
        _current = updated;
      });
      AppSnack.show(context, l10n.paymentSaved);
    }
  }

  Future<void> _toggleSettled() async {
    final Debt? d = _current;
    if (d == null || d.id == null) {
      return;
    }
    await context.ledger.setDebtClosed(d, !d.closed);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;
    final Debt? current = _current;
    final bool isExisting = current != null && current.id != null;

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
                    isExisting ? l10n.editDebt : l10n.newDebt,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
                GlassIconButton(icon: Icons.close_rounded, size: 36, onTap: () => Navigator.of(context).pop()),
              ],
            ),
            const SizedBox(height: 16),
            Text(l10n.person, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            TextField(
              controller: _personCtrl,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.personHint,
                hintStyle: const TextStyle(color: AppColors.textMuted),
                filled: true,
                fillColor: Colors.white.withAlpha(12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withAlpha(22))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accent, width: 1.5)),
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.direction, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                ChoicePill(
                  label: l10n.iOweLabel,
                  icon: Icons.call_made_rounded,
                  color: AppColors.negative,
                  selected: _direction == 'i_owe',
                  dense: true,
                  onTap: () => setState(() => _direction = 'i_owe'),
                ),
                ChoicePill(
                  label: l10n.owedToMeLabel,
                  icon: Icons.call_received_rounded,
                  color: AppColors.positive,
                  selected: _direction == 'owed_to_me',
                  dense: true,
                  onTap: () => setState(() => _direction = 'owed_to_me'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('${l10n.totalAmount} (${unitLabel(l10n, ledger.unit)})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.enterAmount,
                hintStyle: const TextStyle(fontSize: 16, color: AppColors.textMuted),
                filled: true,
                fillColor: Colors.white.withAlpha(12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withAlpha(22))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accent, width: 1.5)),
              ),
            ),
            if (isExisting) ...<Widget>[
              const SizedBox(height: 12),
              GlassCard(
                padding: const EdgeInsets.all(14),
                radius: 18,
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(l10n.paidAmount, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
                        ),
                        Text(formatAmount(current.paidRial, l10n: l10n, fa: fa, unit: ledger.unit), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.positive)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(l10n.remainingAmount, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
                        ),
                        Text(formatAmount(current.remainingRial < 0 ? 0 : current.remainingRial, l10n: l10n, fa: fa, unit: ledger.unit), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: PillButton(
                      label: l10n.addPayment,
                      icon: Icons.payments_rounded,
                      filled: false,
                      expand: true,
                      onTap: current.closed ? null : _recordPayment,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PillButton(
                      label: current.closed ? l10n.reopen : l10n.markSettled,
                      icon: current.closed ? Icons.refresh_rounded : Icons.task_alt_rounded,
                      filled: false,
                      expand: true,
                      onTap: _toggleSettled,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Text(l10n.dueDate, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            GlassCard(
              onTap: _pickDueDate,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              radius: 16,
              child: Row(
                children: <Widget>[
                  Icon(Icons.event_rounded, size: 18, color: accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _dueDate == null
                          ? l10n.noDueDate
                          : formatDateLabel(_dueDate!, l10n: l10n, fa: fa, dateStyle: ledger.dateStyle),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (_dueDate != null)
                    GestureDetector(
                      onTap: () => setState(() => _dueDate = null),
                      child: const Icon(Icons.close_rounded, size: 18, color: AppColors.textSecondary),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.note, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            TextField(
              controller: _noteCtrl,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white.withAlpha(12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withAlpha(22))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accent, width: 1.5)),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                if (isExisting) ...<Widget>[
                  GlassIconButton(icon: Icons.delete_outline_rounded, color: AppColors.negative, onTap: _delete),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: PillButton(label: l10n.save, icon: Icons.check_rounded, expand: true, enabled: !_saving, onTap: _save),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
