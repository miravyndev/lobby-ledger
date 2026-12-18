// Branded loading screen shown for the moment it takes to open the database.

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../util/l10n_ext.dart';
import '../widgets/glass.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Color accent = Theme.of(context).colorScheme.primary;
    return AppBackground(
      accent: accent,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.04).animate(
                CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Image.asset('assets/app_icon.png', width: 108, height: 108),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              l10n.appName,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.appTagline,
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: accent),
            ),
          ],
        ),
      ),
    );
  }
}
