// The add/edit transaction sheet: kind, amount with a Toman/Rial (or foreign
// currency) toggle, account, category, calendar date, note, payee and tags.

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../domain/date_utils.dart';
import '../domain/money.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/choice_pill.dart';
import '../widgets/common.dart';
import '../widgets/glass.dart';
import '../widgets/jalali_picker.dart';

Future<bool?> showTxEditor(BuildContext context, {LedgerTx? existing, String? initialKind}) {
  return showGlassSheet<bool>(
    context,
    (BuildContext ctx) => TxEditorSheet(existing: existing, initialKind: initialKind),
  );
}

class TxEditorSheet extends StatefulWidget {
  const TxEditorSheet({super.key, this.existing, this.initialKind});

  final LedgerTx? existing;
  final String? initialKind;

  @override
  State<TxEditorSheet> createState() => _TxEditorSheetState();
}

class _TxEditorSheetState extends State<TxEditorSheet> {
  String _kind = 'expense';
  int? _accountId;
  int? _categoryId;
  int? _toAccountId;
  DateTime _date = DateTime.now();
  String _currencyCode = 'IRT';
  bool _saving = false;
  bool _initialized = false;

  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _rateCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  final TextEditingController _payeeCtrl = TextEditingController();
  final TextEditingController _tagsCtrl = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final ledger = context.ledger;
    final LedgerTx? existing = widget.existing;
    _kind = existing?.kind ?? widget.initialKind ?? 'expense';
    final List<Account> accounts = ledger.activeAccounts;
    _accountId = existing?.accountId ?? (accounts.isNotEmpty ? accounts.first.id : null);
    _toAccountId = existing?.transferAccountId ?? (accounts.length > 1 ? accounts[1].id : null);
    _categoryId = existing?.categoryId;
    if (_categoryId == null && _kind != 'transfer') {
      final List<Category> cats = ledger.categoriesOf(_kind);
      if (cats.isNotEmpty) {
        _categoryId = cats.first.id;
      }
    }
    _date = existing != null ? parseDateKey(existing.date) : DateTime.now();
    _currencyCode = existing != null ? existing.currency : currencyCodeForUnit(ledger.unit);
    if (existing != null) {
      final LedgerCurrency cur = currencyByCode(existing.currency);
      _amountCtrl.text = amountTextForEdit(existing.amount, cur);
      if (cur.decimals > 0) {
        _rateCtrl.text = trimRateText(existing.fxRate);
      }
    } else if (currencyByCode(_currencyCode).decimals > 0) {
      final double r = ledger.rateFor(_currencyCode);
      if (r > 0) {
        _rateCtrl.text = trimRateText(r);
      }
    }
    _noteCtrl.text = existing?.note ?? '';
    _payeeCtrl.text = existing?.payee ?? '';
    _tagsCtrl.text = existing?.tags ?? '';
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _rateCtrl.dispose();
    _noteCtrl.dispose();
    _payeeCtrl.dispose();
    _tagsCtrl.dispose();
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

  void _setCurrency(String code) {
    setState(() {
      _currencyCode = code;
      final LedgerCurrency cur = currencyByCode(code);
      if (cur.decimals > 0) {
        final double r = context.ledger.rateFor(code);
        if (r > 0) {
          _rateCtrl.text = trimRateText(r);
        }
      } else {
        _rateCtrl.clear();
      }
    });
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showJalaliDatePicker(context, initial: _date);
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  String _normalizeTags(String raw) {
    final List<String> parts = raw
        .split(RegExp(r'[,،]'))
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList();
    return parts.join(', ');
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
    double rate = cur.defaultRate;
    if (cur.decimals > 0) {
      final double? typed = parseRate(_rateCtrl.text);
      if (typed == null || typed <= 0) {
        AppSnack.show(context, l10n.rateRequired, error: true);
        return;
      }
      rate = typed;
    }
    setState(() => _saving = true);
    try {
      if (cur.decimals > 0 && !ledger.autoRates) {
        await ledger.setRateFor(cur.code, rate);
      }
      final int rial = rialFromMinor(minor, cur, rate);
      final LedgerTx tx = LedgerTx(
        id: widget.existing?.id,
        kind: _kind,
        accountId: _accountId!,
        categoryId: _kind == 'transfer' ? null : _categoryId,
        transferAccountId: _kind == 'transfer' ? _toAccountId : null,
        amount: minor,
        currency: cur.code,
        fxRate: effectiveRate(cur, rate),
        amountRial: rial,
        date: dateKey(_date),
        note: _noteCtrl.text.trim(),
        payee: _payeeCtrl.text.trim(),
        tags: _normalizeTags(_tagsCtrl.text),
        recurringId: widget.existing?.recurringId,
      );
      await ledger.saveTransaction(tx);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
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
      title: l10n.deleteTxQuestion,
      message: l10n.deleteTxMessage,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !mounted) {
      return;
    }
    await context.ledger.deleteTransaction(id);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  String _previewText() {
    final ledger = context.ledger;
    final l10n = context.l10n;
    final LedgerCurrency cur = currencyByCode(_currencyCode);
    final int? minor = parseAmountMinor(_amountCtrl.text, cur.decimals);
    if (minor == null || minor <= 0) {
      return '';
    }
    double rate = cur.defaultRate;
    if (cur.decimals > 0) {
      final double? typed = parseRate(_rateCtrl.text);
      if (typed == null || typed <= 0) {
        return '';
      }
      rate = typed;
    }
    final int rial = rialFromMinor(minor, cur, rate);
    return '≈ ${formatAmount(rial, l10n: l10n, fa: context.isFa, unit: ledger.unit)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;
    final List<Account> accounts = ledger.activeAccounts;
    final LedgerCurrency cur = currencyByCode(_currencyCode);

    final String title = widget.existing != null
        ? l10n.editTransaction
        : _kind == 'income'
            ? l10n.newIncome
            : _kind == 'transfer'
                ? l10n.newTransfer
                : l10n.newExpense;

    final List<ChoicePill> currencyChips = <ChoicePill>[
      ChoicePill(
        label: l10n.unitToman,
        selected: _currencyCode == 'IRT',
        dense: true,
        onTap: () => _setCurrency('IRT'),
      ),
      ChoicePill(
        label: l10n.unitRial,
        selected: _currencyCode == 'IRR',
        dense: true,
        onTap: () => _setCurrency('IRR'),
      ),
    ];
    if (ledger.multiCurrency) {
      for (final LedgerCurrency c in kForeignCurrencies) {
        currencyChips.add(ChoicePill(
          label: currencyName(l10n, c.code),
          selected: _currencyCode == c.code,
          dense: true,
          onTap: () => _setCurrency(c.code),
        ));
      }
    }

    final List<Category> catList = ledger.categoriesOf(_kind == 'income' ? 'income' : 'expense');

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
                    title,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                ),
                GlassIconButton(
                  icon: Icons.close_rounded,
                  size: 36,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: ChoicePill(
                    label: l10n.expense,
                    icon: Icons.arrow_downward_rounded,
                    selected: _kind == 'expense',
                    color: AppColors.negative,
                    onTap: () => _setKind('expense'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoicePill(
                    label: l10n.income,
                    icon: Icons.arrow_upward_rounded,
                    selected: _kind == 'income',
                    color: AppColors.positive,
                    onTap: () => _setKind('income'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoicePill(
                    label: l10n.transfer,
                    icon: Icons.swap_horiz_rounded,
                    selected: _kind == 'transfer',
                    color: accent,
                    onTap: () => _setKind('transfer'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: currencyChips,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.enterAmount,
                hintStyle: const TextStyle(fontSize: 18, color: AppColors.textMuted, fontWeight: FontWeight.w500),
                suffixText: cur.code == 'IRT' ? l10n.unitToman : cur.code == 'IRR' ? l10n.unitRial : cur.code,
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
            if (cur.decimals > 0) ...<Widget>[
              const SizedBox(height: 12),
              _field(
                context,
                label: l10n.rateLabel,
                hint: l10n.rateHint,
                controller: _rateCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
              ),
            ],
            if (_previewText().isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _previewText(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: 18),
            _label(l10n.account),
            if (accounts.isEmpty)
              Text(l10n.noAccountsYet, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))
            else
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
                      onTap: () => setState(() => _accountId = a.id),
                    ),
                ],
              ),
            if (_kind == 'transfer') ...<Widget>[
              const SizedBox(height: 18),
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
                        onTap: () => setState(() => _toAccountId = a.id),
                      ),
                ],
              ),
            ] else ...<Widget>[
              const SizedBox(height: 18),
              _label(l10n.category),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final Category c in catList)
                    ChoicePill(
                      label: localizedCategoryName(l10n, c),
                      icon: categoryIcon(c.iconKey),
                      color: Color(c.color),
                      selected: _categoryId == c.id,
                      onTap: () => setState(() => _categoryId = c.id),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            _label(l10n.date),
            GlassCard(
              onTap: _pickDate,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              radius: 18,
              child: Row(
                children: <Widget>[
                  Icon(Icons.calendar_month_rounded, color: accent, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          formatDateLabel(_date, l10n: l10n, fa: fa, dateStyle: ledger.dateStyle),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatDateLabel(
                            _date,
                            l10n: l10n,
                            fa: fa,
                            dateStyle: usesJalali(ledger.dateStyle, fa) ? 'gregorian' : 'jalali',
                          ),
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _field(context, label: l10n.note, controller: _noteCtrl),
            const SizedBox(height: 14),
            _field(context, label: l10n.payee, hint: l10n.payeeHint, controller: _payeeCtrl),
            const SizedBox(height: 14),
            _field(context, label: l10n.tags, hint: l10n.tagsHint, controller: _tagsCtrl),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                if (widget.existing != null) ...<Widget>[
                  GlassIconButton(
                    icon: Icons.delete_outline_rounded,
                    color: AppColors.negative,
                    onTap: _delete,
                    tooltip: l10n.delete,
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

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
      ),
    );
  }

  Widget _field(
    BuildContext context, {
    required String label,
    String? hint,
    required TextEditingController controller,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
  }) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _label(label),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w500),
            filled: true,
            fillColor: Colors.white.withAlpha(12),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.white.withAlpha(22)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: accent, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
