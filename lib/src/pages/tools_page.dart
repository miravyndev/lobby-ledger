// The Tools hub (v0.4.0): currency converter, loan/savings and percentage
// calculators, with a shortcut back to the live rates screen.

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/common.dart';
import '../widgets/fade_slide.dart';
import '../widgets/glass.dart';
import '../widgets/lobby_mark.dart';
import '../widgets/page_frame.dart';
import 'calculators_page.dart';
import 'converter_page.dart';
import 'rates_page.dart';

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (BuildContext ctx) => page));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Color accent = Theme.of(context).colorScheme.primary;
    final List<_ToolEntry> entries = <_ToolEntry>[
      _ToolEntry(
        Icons.swap_horiz_rounded,
        AppColors.gold,
        l10n.toolConverter,
        l10n.toolConverterDesc,
        () => _push(context, const ConverterPage()),
      ),
      _ToolEntry(
        Icons.account_balance_rounded,
        AppColors.violet,
        l10n.toolCalculators,
        l10n.toolCalculatorsDesc,
        () => _push(context, const CalculatorsPage(initialMode: 0)),
      ),
      _ToolEntry(
        Icons.percent_rounded,
        const Color(0xFF38BDF8),
        l10n.toolPercent,
        l10n.toolPercentDesc,
        () => _push(context, const CalculatorsPage(initialMode: 1)),
      ),
      _ToolEntry(
        Icons.savings_rounded,
        AppColors.positive,
        l10n.calcSavings,
        l10n.toolCalculatorsDesc,
        () => _push(context, const CalculatorsPage(initialMode: 2)),
      ),
      _ToolEntry(
        Icons.currency_exchange_rounded,
        AppColors.coral,
        l10n.ratesTitle,
        l10n.ratesSubtitle,
        () => _push(context, const RatesPage()),
      ),
    ];

    return PageFrame(
      title: l10n.toolsTitle,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 44),
        children: <Widget>[
          FadeSlideIn(
            child: GlassCard(
              blur: true,
              elevated: true,
              radius: 28,
              padding: const EdgeInsets.all(18),
              gradient: LobbyGradients.accent(accent, accentDeepColor(context.ledger.accentIndex)),
              borderColor: accent.withAlpha(80),
              child: Row(
                children: <Widget>[
                  const LobbyMark(size: 34, color: AppColors.gold),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          l10n.toolsTitle,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          l10n.toolsSubtitle,
                          style: const TextStyle(fontSize: 12.5, height: 1.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            delayMs: 60,
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < entries.length; i++) ...<Widget>[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 74),
                        child: Divider(height: 1, color: Colors.white.withAlpha(14)),
                      ),
                    _ToolRow(entry: entries[i]),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({required this.entry});

  final _ToolEntry entry;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: entry.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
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
                  Text(entry.subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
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

class _ToolEntry {
  const _ToolEntry(this.icon, this.color, this.title, this.subtitle, this.onTap);

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}
