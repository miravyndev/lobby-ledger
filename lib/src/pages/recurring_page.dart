// Recurring transactions: rent, salary, subscriptions. Each active rule
// records itself when the app opens on or after its next date.

import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../data/models.dart';
import '../domain/date_utils.dart';
import '../domain/ledger_math.dart';
import '../domain/money.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/choice_pill.dart';
import '../widgets/common.dart';
import '../widgets/glass.dart';
import '../widgets/jalali_picker.dart';
import '../widgets/page_frame.dart';

Future<bool?> showRecurringEditor(BuildContext context, {RecurringRule? existing}) {
  return showGlassSheet<bool>(
    context,
    (BuildContext ctx) => RecurringEditorSheet(existing: existing),
  );
}

String frequencyLabel(AppLocalizations l10n, String frequency) {
  switch (frequency) {
    case 'daily':
      return l10n.freqDaily;
    case 'weekly':
      return l10n.freqWeekly;
    case 'yearly':
      return l10n.freqYearly;
    default:
      return l10n.freqMonthly;
  }
}

class RecurringPage extends StatelessWidget {
  const RecurringPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;

    return PageFrame(
      title: l10n.recurring,
      trailing: GlassIconButton(
        icon: Icons.add_rounded,
        tooltip: l10n.newRecurring,
        onTap: () => showRecurringEditor(context),
      ),
      child: ledger.recurring.isEmpty
          ? SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  EmptyState(icon: Icons.event_repeat_rounded, title: l10n.noRecurring, subtitle: l10n.noRecurringHint),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: PillButton(
                      label: l10n.newRecurring,
                      icon: Icons.add_rounded,
                      expand: true,
                      onTap: () => showRecurringEditor(context),
                    ),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: <Widget>[
                for (final RecurringRule r in ledger.recurring)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _RecurringCard(rule: r),
                  ),
              ],
            ),
    );
  }
}

class _RecurringCard extends StatelessWidget {
  const _RecurringCard({required this.rule});

  final RecurringRule rule;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;
    final Category? cat = ledger.categoryById(rule.categoryId);
    final bool isTransfer = rule.kind == 'transfer';
    final bool isIncome = rule.kind == 'income';
    final Color tint = isTransfer
        ? accent
        : (cat != null ? Color(cat.color) : (isIncome ? AppColors.positive : AppColors.negative));
    final String title = isTransfer ? l10n.transfer : (cat == null ? l10n.noCategory : localizedCategoryName(l10n, cat));
    final String freq = '${l10n.every} ${rule.interval > 1 ? '${fa ? toPersianDigits('${rule.interval}') : rule.interval} ' : ''}${frequencyLabel(l10n, rule.frequency)}';
    final LedgerCurrency cur = currencyByCode(rule.currency);
    final int rial = rialFromMinor(rule.amount, cur, rule.fxRate);
    final String amountText = formatAmount(rial, l10n: l10n, fa: fa, unit: ledger.unit);
    final String nextText = formatDateLabel(parseDateKey(rule.nextDate), l10n: l10n, fa: fa, dateStyle: ledger.dateStyle);

    return Opacity(
      opacity: rule.active ? 1 : 0.55,
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        onTap: () => showRecurringEditor(context, existing: rule),
        child: Row(
          children: <Widget>[
            IconBadge(
              icon: isTransfer ? Icons.swap_horiz_rounded : categoryIcon(cat?.iconKey ?? 'other'),
              color: tint,
              size: 44,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$freq · ${isIncome ? '+' : (isTransfer ? '' : '-')}$amountText',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${l10n.nextRun}: $nextText',
                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PressScale(
              onTap: () => ledger.setRecurringActive(rule, !rule.active),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  color: rule.active ? AppColors.positive.withAlpha(30) : Colors.white.withAlpha(14),
                  border: Border.all(color: rule.active ? AppColors.positive.withAlpha(90) : Colors.white.withAlpha(24)),
                ),
                child: Text(
                  rule.active ? l10n.pause : l10n.resume,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: rule.active ? AppColors.positive : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RecurringEditorSheet extends StatefulWidget {
  const RecurringEditorSheet({super.key, this.existing});

  final RecurringRule? existing;

  @override
  State<RecurringEditorSheet> createState() => _RecurringEditorSheetState();
}

class _RecurringEditorSheetState extends State<RecurringEditorSheet> {
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _intervalCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  final TextEditingController _payeeCtrl = TextEditingController();
  String _kind = 'expense';
  String _frequency = 'monthly';
  String _currencyCode = 'IRT';
  int? _accountId;
  int? _categoryId;
  int? _toAccountId;
  DateTime _nextDate = DateTime.now();
  bool _saving = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final ledger = context.ledger;
    final RecurringRule? r = widget.existing;
    final List<Account> accounts = ledger.activeAccounts;
    if (r != null) {
      _kind = r.kind;
      _frequency = r.frequency;
      _currencyCode = r.currency;
      _accountId = r.accountId;
      _categoryId = r.categoryId;
      _toAccountId = r.transferAccountId;
      _nextDate = parseDateKey(r.nextDate);
      _intervalCtrl.text = '${r.interval}';
      _amountCtrl.text = amountTextForEdit(r.amount, currencyByCode(r.currency));
      _noteCtrl.text = r.note;
      _payeeCtrl.text = r.payee;
    } else {
      _accountId = accounts.isNotEmpty ? accounts.first.id : null;
      _toAccountId = accounts.length > 1 ? accounts[1].id : null;
      final List<Category> cats = ledger.categoriesOf('expense');
      _categoryId = cats.isNotEmpty ? cats.first.id : null;
      _currencyCode = currencyCodeForUnit(ledger.unit);
      _intervalCtrl.text = '1';
      final DateTime now = DateTime.now();
      _nextDate = DateTime(now.year, now.month, now.day);
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _intervalCtrl.dispose();
    _noteCtrl.dispose();
    _payeeCtrl.dispose();
    super.dispose();
  }

  void _setKind(String kind) {
    setState(() {
      _kind = kind;
      if (kind != 'transfer') {
        final Category? current = context.ledger.categoryById(_categoryId);
        if (current == null || current.kind != kind) {
          final List<Category> cats = context.ledger.categoriesOf(kind);
          _categoryId = cats.isNotEmpty ? cats.first.id : null;
        }
      }
    });
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showJalaliDatePicker(context, initial: _nextDate);
    if (picked != null && mounted) {
      setState(() => _nextDate = picked);
    }
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final ledger = context.ledger;
    final LedgerCurrency cur = currencyByCode(_currencyCode);
    final int? minor = parseAmountMinor(_amountCtrl.text, cur.decimals);
    if (minor == null || minor <= 0) {
      AppSnack.show(context, l10n.enterAmount, error: true);
      return;
    }
    if (_accountId == null) {
      AppSnack.show(context, l10n.chooseAccountFirst, error: true);
      return;
    }
    if (_kind == 'transfer') {
      if (_toAccountId == null || _toAccountId == _accountId) {
        AppSnack.show(context, l10n.transferSameAccount, error: true);
        return;
      }
    } else if (_categoryId == null) {
      AppSnack.show(context, l10n.chooseCategoryFirst, error: true);
      return;
    }
    final int interval = int.tryParse(normalizeDigits(_intervalCtrl.text.trim())) ?? 1;
    setState(() => _saving = true);
    try {
      await ledger.saveRecurring(RecurringRule(
        id: widget.existing?.id,
        kind: _kind,
        accountId: _accountId!,
        categoryId: _kind == 'transfer' ? null : _categoryId,
        transferAccountId: _kind == 'transfer' ? _toAccountId : null,
        amount: minor,
        currency: cur.code,
        fxRate: effectiveRate(cur, cur.defaultRate),
        note: _noteCtrl.text.trim(),
        payee: _payeeCtrl.text.trim(),
        tags: widget.existing?.tags ?? '',
        frequency: _frequency,
        interval: interval < 1 ? 1 : interval,
        nextDate: dateKey(_nextDate),
        active: widget.existing?.active ?? true,
        lastRun: widget.existing?.lastRun,
        createdAt: widget.existing?.createdAt ?? 0,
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
      title: l10n.deleteRecurringQuestion,
      message: l10n.deleteRecurringMessage,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !mounted) {
      return;
    }
    await context.ledger.deleteRecurring(id);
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
    final List<Account> accounts = ledger.activeAccounts;
    final List<Category> cats = ledger.categoriesOf(_kind == 'income' ? 'income' : 'expense');
    final String unit = ledger.unit;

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
                    widget.existing == null ? l10n.newRecurring : l10n.editRecurring,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
                GlassIconButton(icon: Icons.close_rounded, size: 36, onTap: () => Navigator.of(context).pop()),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: ChoicePill(
                    label: l10n.expense,
                    icon: Icons.arrow_downward_rounded,
                    color: AppColors.negative,
                    selected: _kind == 'expense',
                    dense: true,
                    onTap: () => _setKind('expense'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoicePill(
                    label: l10n.income,
                    icon: Icons.arrow_upward_rounded,
                    color: AppColors.positive,
                    selected: _kind == 'income',
                    dense: true,
                    onTap: () => _setKind('income'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoicePill(
                    label: l10n.transfer,
                    icon: Icons.swap_horiz_rounded,
                    color: accent,
                    selected: _kind == 'transfer',
                    dense: true,
                    onTap: () => _setKind('transfer'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _label('${l10n.amount} (${unitLabel(l10n, unit)})'),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              decoration: _inputDecoration(accent, hint: l10n.enterAmount),
            ),
            const SizedBox(height: 16),
            _label(l10n.account),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final Account a in accounts)
                  ChoicePill(
                    label: localizedAccountName(l10n, a),
                    icon: accountIcon(a.iconKey),
                    color: Color(a.color),
                    selected: _accountId == a.id,
                    dense: true,
                    onTap: () => setState(() => _accountId = a.id),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_kind == 'transfer') ...<Widget>[
              _label(l10n.toAccount),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final Account a in accounts)
                    if (a.id != _accountId)
                      ChoicePill(
                        label: localizedAccountName(l10n, a),
                        icon: accountIcon(a.iconKey),
                        color: Color(a.color),
                        selected: _toAccountId == a.id,
                        dense: true,
                        onTap: () => setState(() => _toAccountId = a.id),
                      ),
                ],
              ),
            ] else ...<Widget>[
              _label(l10n.category),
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
                      dense: true,
                      onTap: () => setState(() => _categoryId = c.id),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            _label(l10n.frequency),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String f in <String>['daily', 'weekly', 'monthly', 'yearly'])
                  ChoicePill(
                    label: frequencyLabel(l10n, f),
                    selected: _frequency == f,
                    dense: true,
                    onTap: () => setState(() => _frequency = f),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _label(l10n.every),
                      TextField(
                        controller: _intervalCtrl,
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                        decoration: _inputDecoration(accent),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _label(l10n.nextRun),
                      GlassCard(
                        onTap: _pickDate,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        radius: 16,
                        child: Row(
                          children: <Widget>[
                            Icon(Icons.event_rounded, size: 17, color: accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                formatDateLabel(_nextDate, l10n: l10n, fa: fa, dateStyle: ledger.dateStyle),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _label(l10n.note),
            TextField(
              controller: _noteCtrl,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              decoration: _inputDecoration(accent),
            ),
            const SizedBox(height: 14),
            _label(l10n.payee),
            TextField(
              controller: _payeeCtrl,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              decoration: _inputDecoration(accent, hint: l10n.payeeHint),
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                if (widget.existing != null) ...<Widget>[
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

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
      child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
    );
  }

  InputDecoration _inputDecoration(Color accent, {String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 14, color: AppColors.textMuted, fontWeight: FontWeight.w500),
      filled: true,
      fillColor: Colors.white.withAlpha(12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withAlpha(22))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accent, width: 1.5)),
    );
  }
}
