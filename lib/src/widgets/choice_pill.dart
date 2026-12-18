// A tappable pill used for every "pick one of these" row: kind, account,
// category, currency, filters.

import 'package:flutter/material.dart';

import '../theme/theme.dart';

class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.color,
    this.dense = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final Color accent = color ?? Theme.of(context).colorScheme.primary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.symmetric(
          horizontal: dense ? 11 : 14,
          vertical: dense ? 8 : 10,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          color: selected ? accent.withAlpha(44) : Colors.white.withAlpha(12),
          border: Border.all(
            color: selected ? accent.withAlpha(170) : Colors.white.withAlpha(22),
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) Icon(icon, size: dense ? 15 : 17, color: selected ? accent : AppColors.textSecondary),
            if (icon != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: dense ? 12 : 13,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? accent : AppColors.textPrimary,
                  ),
                ),
              )
            else
              Text(
                label,
                style: TextStyle(
                  fontSize: dense ? 12 : 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? accent : AppColors.textPrimary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
