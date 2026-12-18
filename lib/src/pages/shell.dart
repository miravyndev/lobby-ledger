// The main shell: a floating glass dock with five destinations, an animated
// page switch and the glowing add button.

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../util/l10n_ext.dart';
import '../widgets/glass.dart';
import 'budgets_page.dart';
import 'home_page.dart';
import 'more_page.dart';
import 'reports_page.dart';
import 'transactions_page.dart';
import 'tx_editor_sheet.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _openTab(int index) {
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Color accent = Theme.of(context).colorScheme.primary;
    final Color deep = accentDeepColor(context.ledger.accentIndex);
    final List<Widget> pages = <Widget>[
      HomePage(onOpenTab: _openTab),
      const TransactionsPage(),
      const ReportsPage(),
      const BudgetsPage(),
      MorePage(onOpenTab: _openTab),
    ];
    final List<_Dest> dests = <_Dest>[
      _Dest(Icons.home_rounded, l10n.navHome),
      _Dest(Icons.receipt_long_rounded, l10n.navTransactions),
      _Dest(Icons.donut_large_rounded, l10n.navReports),
      _Dest(Icons.savings_rounded, l10n.navBudgets),
      _Dest(Icons.grid_view_rounded, l10n.navMore),
    ];

    return AppBackground(
      accent: accent,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (Widget child, Animation<double> animation) {
              final Animation<Offset> slide = Tween<Offset>(
                begin: const Offset(0, 0.025),
                end: Offset.zero,
              ).animate(animation);
              return FadeTransition(opacity: animation, child: SlideTransition(position: slide, child: child));
            },
            child: KeyedSubtree(
              key: ValueKey<int>(_index),
              child: pages[_index],
            ),
          ),
        ),
        floatingActionButton: PressScale(
          scale: 0.92,
          onTap: () => showTxEditor(context),
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(21),
              gradient: LobbyGradients.button(accent, deep),
              border: Border.all(color: Colors.white.withAlpha(70)),
              boxShadow: <BoxShadow>[
                BoxShadow(color: accent.withAlpha(110), blurRadius: 24, offset: const Offset(0, 10)),
              ],
            ),
            child: const Icon(Icons.add_rounded, size: 32, color: Color(0xFF171007)),
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        bottomNavigationBar: Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          decoration: BoxDecoration(
            gradient: LobbyGradients.dock,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white.withAlpha(28)),
            boxShadow: <BoxShadow>[
              BoxShadow(color: Colors.black.withAlpha(150), blurRadius: 30, offset: const Offset(0, 14)),
            ],
          ),
          child: Row(
            children: <Widget>[
              for (int i = 0; i < dests.length; i++)
                Expanded(
                  child: _NavItem(
                    icon: dests[i].icon,
                    label: dests[i].label,
                    selected: _index == i,
                    onTap: () => _openTab(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dest {
  const _Dest(this.icon, this.label);

  final IconData icon;
  final String label;
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[accent.withAlpha(46), accent.withAlpha(14)],
                )
              : null,
          border: Border.all(color: selected ? accent.withAlpha(100) : Colors.transparent),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 22, color: selected ? accent : AppColors.textSecondary),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? accent : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
