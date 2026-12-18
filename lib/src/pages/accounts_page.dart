// Accounts: cash, bank, wallet and card, each with its opening balance and a
// live balance computed from its transactions.

import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../data/models.dart';
import '../domain/money.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/choice_pill.dart';
import '../widgets/common.dart';
import '../widgets/glass.dart';
import '../widgets/page_frame.dart';

Future<bool?> showAccountEditor(BuildContext context, {Account? existing}) {
  return showGlassSheet<bool>(
    context,
    (BuildContext ctx) => AccountEditorSheet(existing: existing),
  );
}

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;

    return PageFrame(
      title: l10n.accounts,
      trailing: GlassIconButton(
        icon: Icons.add_rounded,
        tooltip: l10n.newAccount,
        onTap: () => showAccountEditor(context),
      ),
      child: ledger.accounts.isEmpty
          ? SingleChildScrollView(
              child: EmptyState(icon: Icons.account_balance_wallet_rounded, title: l10n.noAccountsYet, subtitle: l10n.noAccountsHint),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: <Widget>[
                for (final Account a in ledger.accounts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      padding: const EdgeInsets.all(16),
                      onTap: () => showAccountEditor(context, existing: a),
                      child: Row(
                        children: <Widget>[
                          IconBadge(icon: accountIcon(a.iconKey), color: Color(a.color), size: 46),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  localizedAccountName(l10n, a),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  accountTypeLabel(l10n, a.type),
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: <Widget>[
                              Text(
                                l10n.accountBalance,
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textMuted),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatAmount(ledger.balances[a.id] ?? 0, l10n: l10n, fa: fa, unit: ledger.unit),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

String accountTypeLabel(AppLocalizations l10n, String type) {
  switch (type) {
    case 'bank':
      return l10n.typeBank;
    case 'wallet':
      return l10n.typeWallet;
    case 'card':
      return l10n.typeCard;
    default:
      return l10n.typeCash;
  }
}

class AccountEditorSheet extends StatefulWidget {
  const AccountEditorSheet({super.key, this.existing});

  final Account? existing;

  @override
  State<AccountEditorSheet> createState() => _AccountEditorSheetState();
}

class _AccountEditorSheetState extends State<AccountEditorSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _openingCtrl = TextEditingController();
  String _type = 'cash';
  String _iconKey = 'cash';
  int _color = 0xFFFFB547;
  bool _saving = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final Account? a = widget.existing;
    if (a != null) {
      _nameCtrl.text = localizedAccountName(context.l10n, a);
      _type = a.type;
      _iconKey = a.iconKey;
      _color = a.color;
      if (a.openingBalance != 0) {
        _openingCtrl.text = editableAmount(a.openingBalance, context.ledger.unit);
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _openingCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final ledger = context.ledger;
    final String name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      AppSnack.show(context, l10n.nameRequired, error: true);
      return;
    }
    int opening = 0;
    if (_openingCtrl.text.trim().isNotEmpty) {
      final int? typed = parseAmountMinor(_openingCtrl.text, 0);
      if (typed == null) {
        AppSnack.show(context, l10n.enterAmount, error: true);
        return;
      }
      opening = ledger.unit == 'rial' ? typed : typed * 10;
    }
    final Account? existing = widget.existing;
    final String? oldKey = existing?.builtinKey;
    final bool keepBuiltin = oldKey != null && existing != null && name == localizedAccountName(l10n, existing);
    setState(() => _saving = true);
    try {
      await ledger.saveAccount(Account(
        id: existing?.id,
        name: name,
        builtinKey: keepBuiltin ? oldKey : null,
        type: _type,
        iconKey: _iconKey,
        color: _color,
        openingBalance: opening,
        archived: widget.existing?.archived ?? false,
        sortOrder: widget.existing?.sortOrder ?? 0,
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
    final Account? a = widget.existing;
    if (a?.id == null) {
      return;
    }
    if (context.ledger.accountInUse(a!.id!)) {
      AppSnack.show(context, l10n.accountInUse, error: true);
      return;
    }
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.deleteAccountQuestion,
      message: l10n.deleteAccountMessage,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !mounted) {
      return;
    }
    await context.ledger.deleteAccount(a.id!);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final Color accent = Theme.of(context).colorScheme.primary;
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
                    widget.existing == null ? l10n.newAccount : l10n.editAccount,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
                GlassIconButton(icon: Icons.close_rounded, size: 36, onTap: () => Navigator.of(context).pop()),
              ],
            ),
            const SizedBox(height: 16),
            Text(l10n.accountName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white.withAlpha(12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withAlpha(22))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accent, width: 1.5)),
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.accountType, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ChoicePill(label: l10n.typeCash, selected: _type == 'cash', dense: true, icon: Icons.payments_rounded, onTap: () => setState(() { _type = 'cash'; _iconKey = 'cash'; })),
                ChoicePill(label: l10n.typeBank, selected: _type == 'bank', dense: true, icon: Icons.account_balance_rounded, onTap: () => setState(() { _type = 'bank'; _iconKey = 'bank'; })),
                ChoicePill(label: l10n.typeWallet, selected: _type == 'wallet', dense: true, icon: Icons.account_balance_wallet_rounded, onTap: () => setState(() { _type = 'wallet'; _iconKey = 'wallet'; })),
                ChoicePill(label: l10n.typeCard, selected: _type == 'card', dense: true, icon: Icons.credit_card_rounded, onTap: () => setState(() { _type = 'card'; _iconKey = 'card'; })),
              ],
            ),
            const SizedBox(height: 16),
            Text(l10n.icon, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String key in kAccountIcons.keys)
                  PressScale(
                    onTap: () => setState(() => _iconKey = key),
                    child: IconBadge(
                      icon: accountIcon(key),
                      color: _iconKey == key ? Color(_color) : AppColors.textSecondary,
                      size: 42,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(l10n.color, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final int c in kSwatchColors) _colorDot(c),
              ],
            ),
            const SizedBox(height: 16),
            Text('${l10n.openingBalance} (${unitLabel(l10n, ledger.unit)})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            TextField(
              controller: _openingCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: '0',
                hintStyle: const TextStyle(color: AppColors.textMuted),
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

  Widget _colorDot(int color) {
    final bool selected = _color == color;
    return GestureDetector(
      onTap: () => setState(() => _color = color),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Color(color),
          shape: BoxShape.circle,
          border: Border.all(color: selected ? Colors.white : Colors.transparent, width: 2.5),
          boxShadow: selected ? <BoxShadow>[BoxShadow(color: Color(color).withAlpha(120), blurRadius: 10)] : null,
        ),
        child: selected ? const Icon(Icons.check_rounded, size: 18, color: Color(0xFF10131A)) : null,
      ),
    );
  }
}
