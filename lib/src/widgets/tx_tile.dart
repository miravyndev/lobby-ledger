// One transaction row, shared by the home screen and the transactions list.

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import 'category_icon.dart';

class TxTile extends StatelessWidget {
  const TxTile({super.key, required this.tx, this.onTap, this.showDate = false});

  final LedgerTx tx;
  final VoidCallback? onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Category? cat = ledger.categoryById(tx.categoryId);
    final Account? acc = ledger.accountById(tx.accountId);
    final Color accent = Theme.of(context).colorScheme.primary;

    final bool isTransfer = tx.kind == 'transfer';
    final bool isIncome = tx.kind == 'income';
    final Color tint = isTransfer
        ? accent
        : (cat != null ? Color(cat.color) : AppColors.textMuted);
    final IconData icon = isTransfer
        ? Icons.swap_horiz_rounded
        : categoryIcon(cat?.iconKey ?? 'other');

    final String title = isTransfer ? l10n.transfer : (cat == null ? l10n.noCategory : localizedCategoryName(l10n, cat));
    final List<String> bits = <String>[];
    if (tx.payee.trim().isNotEmpty) {
      bits.add(tx.payee.trim());
    }
    if (tx.note.trim().isNotEmpty) {
      bits.add(tx.note.trim());
    }
    if (bits.isEmpty) {
      if (isTransfer) {
        final Account? to = ledger.accountById(tx.transferAccountId);
        bits.add('${acc == null ? '' : localizedAccountName(l10n, acc)} ← ${to == null ? '' : localizedAccountName(l10n, to)}');
      } else {
        bits.add(acc == null ? '' : localizedAccountName(l10n, acc));
      }
    }
    final String subtitle = bits.join(' · ');

    final String amountText = formatAmount(tx.amountRial, l10n: l10n, fa: fa, unit: ledger.unit);
    final String signed = isTransfer ? amountText : (isIncome ? '+ $amountText' : '- $amountText');
    final Color amountColor = isTransfer
        ? AppColors.textSecondary
        : (isIncome ? AppColors.positive : AppColors.textPrimary);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: <Widget>[
            IconBadge(icon: icon, color: tint, size: 46, radius: 15),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                  if (subtitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  signed,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: amountColor,
                    fontFeatures: AppText.tabular,
                  ),
                ),
                if (showDate)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      shortDate(dateFromKey(tx.date), fa: fa, dateStyle: ledger.dateStyle),
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontFeatures: AppText.tabular),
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
