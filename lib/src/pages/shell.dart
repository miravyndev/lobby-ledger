// The main shell: a glass bottom bar with five destinations, an animated
// page switch and the round add button.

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
      _Dest(Icons.pie_chart_rounded, l10n.navReports),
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
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (Widget child, Animation<double> animation) {
              final Animation<Offset> slide = Tween<Offset>(
                begin: const Offset(0, 0.02),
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
        floatingActionButton: SizedBox(
          width: 58,
          height: 58,
          child: FloatingActionButton(
            onPressed: () => showTxEditor(context),
            backgroundColor: accent,
            foregroundColor: const Color(0xFF1A1200),
            elevation: 4,
            shape: const CircleBorder(),
            child: const Icon(Icons.add_rounded, size: 30),
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        bottomNavigationBar: Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.surface.withAlpha(242),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white.withAlpha(24)),
            boxShadow: <BoxShadow>[
              BoxShadow(color: Colors.black.withAlpha(110), blurRadius: 26, offset: const Offset(0, 10)),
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
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: selected ? accent.withAlpha(32) : Colors.transparent,
          border: Border.all(color: selected ? accent.withAlpha(80) : Colors.transparent),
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
                fontSize: 9.5,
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
