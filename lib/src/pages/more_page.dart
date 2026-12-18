// The "More" hub: every section that is not a main tab, grouped into glass
// cards with a squircle icon, title and one-line subtitle.

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/common.dart';
import '../widgets/fade_slide.dart';
import '../widgets/glass.dart';
import '../widgets/lobby_mark.dart';
import 'accounts_page.dart';
import 'backup_page.dart';
import 'categories_page.dart';
import 'debts_page.dart';
import 'rates_page.dart';
import 'recurring_page.dart';
import 'settings_page.dart';
import 'tools_page.dart';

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
      _MoreEntry(Icons.currency_exchange_rounded, AppColors.gold, l10n.ratesTitle, l10n.ratesSubtitle, () => _push(context, const RatesPage())),
      _MoreEntry(Icons.calculate_rounded, const Color(0xFF38BDF8), l10n.toolsTitle, l10n.toolsSubtitle, () => _push(context, const ToolsPage())),
      _MoreEntry(Icons.donut_large_rounded, const Color(0xFFFFD166), l10n.reports, l10n.reportsSubtitle, () => onOpenTab(2)),
    ];
    final List<_MoreEntry> data = <_MoreEntry>[
      _MoreEntry(Icons.backup_rounded, const Color(0xFF2DD4BF), l10n.backup, l10n.backupSubtitle, () => _push(context, const BackupPage())),
    ];
    final List<_MoreEntry> app = <_MoreEntry>[
      _MoreEntry(Icons.tune_rounded, accent, l10n.settings, l10n.settingsSubtitle, () => _push(context, const SettingsPage())),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 150),
      children: <Widget>[
        FadeSlideIn(
          child: Row(
            children: <Widget>[
              const LobbyBadge(size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(l10n.moreTitle, style: AppText.screenTitle.copyWith(fontSize: 22)),
                    const SizedBox(height: 2),
                    Text(l10n.appName, style: AppText.caption.copyWith(fontSize: 11.5)),
                  ],
                ),
              ),
            ],
          ),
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
    return FadeSlideIn(
      delayMs: 60,
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Column(
          children: <Widget>[
            for (int i = 0; i < entries.length; i++) ...<Widget>[
              if (i > 0) Padding(
                padding: const EdgeInsetsDirectional.only(start: 74),
                child: Divider(height: 1, color: Colors.white.withAlpha(14)),
              ),
              _MoreRow(entry: entries[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({required this.entry});

  final _MoreEntry entry;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: entry.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        child: Row(
          children: <Widget>[
            IconBadge(icon: entry.icon, color: entry.color, size: 42, radius: 14),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(entry.title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(entry.subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textMuted),
          ],
        ),
      ),
    );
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
