// Every transaction, newest first, with search across notes/payee/tags/names
// and filters for kind, account, category and a date range.

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../domain/date_utils.dart';
import '../domain/ledger_math.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/choice_pill.dart';
import '../widgets/common.dart';
import '../widgets/glass.dart';
import '../widgets/jalali_picker.dart';
import '../widgets/tx_tile.dart';
import 'tx_editor_sheet.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _search = '';
  String _kind = 'all';
  int? _accountId;
  int? _categoryId;
  DateTime? _from;
  DateTime? _to;
  bool _showFilters = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _hasFilters =>
      _kind != 'all' || _accountId != null || _categoryId != null || _from != null || _to != null;

  void _clearFilters() {
    setState(() {
      _kind = 'all';
      _accountId = null;
      _categoryId = null;
      _from = null;
      _to = null;
    });
  }

  Future<void> _pickFrom() async {
    final DateTime? picked = await showJalaliDatePicker(context, initial: _from ?? DateTime.now());
    if (picked != null && mounted) {
      setState(() => _from = picked);
    }
  }

  Future<void> _pickTo() async {
    final DateTime? picked = await showJalaliDatePicker(context, initial: _to ?? DateTime.now());
    if (picked != null && mounted) {
      setState(() => _to = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;

    final List<LedgerTx> filtered = ledger.transactions.where((LedgerTx t) {
      if (_kind != 'all' && t.kind != _kind) {
        return false;
      }
      if (_accountId != null && t.accountId != _accountId && t.transferAccountId != _accountId) {
        return false;
      }
      if (_categoryId != null && t.categoryId != _categoryId) {
        return false;
      }
      if (_from != null && t.date.compareTo(dateKey(_from!)) < 0) {
        return false;
      }
      if (_to != null && t.date.compareTo(dateKey(_to!)) > 0) {
        return false;
      }
      return matchesQuery(
        t,
        _search,
        categoryName: (int? id) {
          final Category? c = ledger.categoryById(id);
          return c == null ? '' : localizedCategoryName(l10n, c);
        },
        accountName: (int id) {
          final Account? a = ledger.accountById(id);
          return a == null ? '' : localizedAccountName(l10n, a);
        },
      );
    }).toList();

    int income = 0;
    int expense = 0;
    for (final LedgerTx t in filtered) {
      if (t.kind == 'income') {
        income += t.amountRial;
      } else if (t.kind == 'expense') {
        expense += t.amountRial;
      }
    }

    final List<Category> catList = _kind == 'income' || _kind == 'expense'
        ? ledger.categoriesOf(_kind)
        : ledger.categories.where((Category c) => !c.archived).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 140),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.navTransactions,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
              ),
            ),
            GlassIconButton(
              icon: _showFilters ? Icons.filter_list_off_rounded : Icons.filter_list_rounded,
              color: _hasFilters ? accent : AppColors.textPrimary,
              tooltip: l10n.filter,
              onTap: () => setState(() => _showFilters = !_showFilters),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _searchCtrl,
          onChanged: (String value) => setState(() => _search = value),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.w500),
            prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textSecondary, size: 20),
            suffixIcon: _search.isEmpty
                ? null
                : GestureDetector(
                    onTap: () {
                      _searchCtrl.clear();
                      setState(() => _search = '');
                    },
                    child: const Icon(Icons.close_rounded, color: AppColors.textSecondary, size: 18),
                  ),
            filled: true,
            fillColor: Colors.white.withAlpha(12),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: Colors.white.withAlpha(22)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: accent, width: 1.4),
            ),
          ),
        ),
        if (_showFilters) ...<Widget>[
          const SizedBox(height: 12),
          GlassCard(
            padding: const EdgeInsets.all(14),
            radius: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ChoicePill(
                      label: l10n.allKinds,
                      selected: _kind == 'all',
                      dense: true,
                      onTap: () => setState(() => _kind = 'all'),
                    ),
                    ChoicePill(
                      label: l10n.expense,
                      selected: _kind == 'expense',
                      dense: true,
                      color: AppColors.negative,
                      onTap: () => setState(() {
                        _kind = 'expense';
                        _categoryId = null;
                      }),
                    ),
                    ChoicePill(
                      label: l10n.income,
                      selected: _kind == 'income',
                      dense: true,
                      color: AppColors.positive,
                      onTap: () => setState(() {
                        _kind = 'income';
                        _categoryId = null;
                      }),
                    ),
                    ChoicePill(
                      label: l10n.transfer,
                      selected: _kind == 'transfer',
                      dense: true,
                      onTap: () => setState(() => _kind = 'transfer'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(l10n.account, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ChoicePill(
                      label: l10n.anyAccount,
                      selected: _accountId == null,
                      dense: true,
                      onTap: () => setState(() => _accountId = null),
                    ),
                    for (final Account a in ledger.accounts)
                      ChoicePill(
                        label: localizedAccountName(l10n, a),
                        selected: _accountId == a.id,
                        dense: true,
                        color: Color(a.color),
                        icon: accountIcon(a.iconKey),
                        onTap: () => setState(() => _accountId = a.id),
                      ),
                  ],
                ),
                if (_kind != 'transfer') ...<Widget>[
                  const SizedBox(height: 12),
                  Text(l10n.category, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      ChoicePill(
                        label: l10n.anyCategory,
                        selected: _categoryId == null,
                        dense: true,
                        onTap: () => setState(() => _categoryId = null),
                      ),
                      for (final Category c in catList)
                        ChoicePill(
                          label: localizedCategoryName(l10n, c),
                          selected: _categoryId == c.id,
                          dense: true,
                          color: Color(c.color),
                          onTap: () => setState(() => _categoryId = c.id),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: PillButton(
                        label: _from == null
                            ? l10n.fromDate
                            : formatDateLabel(_from!, l10n: l10n, fa: fa, dateStyle: ledger.dateStyle),
                        icon: Icons.calendar_month_rounded,
                        filled: false,
                        expand: true,
                        onTap: _pickFrom,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PillButton(
                        label: _to == null
                            ? l10n.toDate
                            : formatDateLabel(_to!, l10n: l10n, fa: fa, dateStyle: ledger.dateStyle),
                        icon: Icons.event_rounded,
                        filled: false,
                        expand: true,
                        onTap: _pickTo,
                      ),
                    ),
                  ],
                ),
                if (_hasFilters)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: GestureDetector(
                        onTap: _clearFilters,
                        child: Text(
                          l10n.clearFilters,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: accent),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Text(
              l10n.resultsCount(filtered.length),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
            ),
            const Spacer(),
            if (filtered.isNotEmpty)
              Text(
                '+ ${formatCompact(income, fa: fa, unit: ledger.unit)}  ·  - ${formatCompact(expense, fa: fa, unit: ledger.unit)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: EmptyState(
              icon: Icons.search_off_rounded,
              title: ledger.transactions.isEmpty ? l10n.noTransactionsYet : l10n.noResults,
              subtitle: ledger.transactions.isEmpty ? l10n.noTransactionsHint : l10n.noResultsHint,
            ),
          )
        else
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              children: <Widget>[
                for (final LedgerTx tx in filtered)
                  TxTile(
                    tx: tx,
                    showDate: true,
                    onTap: () => showTxEditor(context, existing: tx),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
