// The "More" hub: every section that is not a main tab.

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/common.dart';
import '../widgets/fade_slide.dart';
import '../widgets/glass.dart';
import 'accounts_page.dart';
import 'backup_page.dart';
import 'categories_page.dart';
import 'debts_page.dart';
import 'recurring_page.dart';
import 'settings_page.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (BuildContext ctx) => page));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Color accent = Theme.of(context).colorScheme.primary;
    final List<_MoreEntry> money = <_MoreEntry>[
      _MoreEntry(Icons.account_balance_wallet_rounded, accent, l10n.accounts, l10n.accountsSubtitle, () => _push(context, const AccountsPage())),
      _MoreEntry(Icons.category_rounded, const Color(0xFF60A5FA), l10n.categories, l10n.categoriesSubtitle, () => _push(context, const CategoriesPage())),
      _MoreEntry(Icons.savings_rounded, const Color(0xFF34D399), l10n.budgets, l10n.budgetsSubtitle, () => onOpenTab(3)),
      _MoreEntry(Icons.people_alt_rounded, const Color(0xFFF472B6), l10n.debts, l10n.debtsSubtitle, () => _push(context, const DebtsPage())),
      _MoreEntry(Icons.event_repeat_rounded, const Color(0xFFA78BFA), l10n.recurring, l10n.recurringSubtitle, () => _push(context, const RecurringPage())),
      _MoreEntry(Icons.pie_chart_rounded, const Color(0xFFFBBF24), l10n.reports, l10n.reportsSubtitle, () => onOpenTab(2)),
    ];
    final List<_MoreEntry> data = <_MoreEntry>[
      _MoreEntry(Icons.backup_rounded, const Color(0xFF2DD4BF), l10n.backup, l10n.backupSubtitle, () => _push(context, const BackupPage())),
    ];
    final List<_MoreEntry> app = <_MoreEntry>[
      _MoreEntry(Icons.tune_rounded, accent, l10n.settings, l10n.settingsSubtitle, () => _push(context, const SettingsPage())),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 140),
      children: <Widget>[
        Text(
          l10n.moreTitle,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
        ),
        SectionTitle(title: l10n.sectionMoney),
        _group(money),
        SectionTitle(title: l10n.sectionData),
        _group(data),
        SectionTitle(title: l10n.sectionApp),
        _group(app),
      ],
    );
  }

  Widget _group(List<_MoreEntry> entries) {
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < entries.length; i++) {
      final _MoreEntry e = entries[i];
      rows.add(
        FadeSlideIn(
          delayMs: 40 + i * 35,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              onTap: e.onTap,
              child: Row(
                children: <Widget>[
                  IconBadge(icon: e.icon, color: e.color, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(e.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(e.subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textMuted),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

class _MoreEntry {
  const _MoreEntry(this.icon, this.color, this.title, this.subtitle, this.onTap);

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}
