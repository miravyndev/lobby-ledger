// Lobby Ledger's look: The Lobby's ink-dark backdrop with a warm accent, soft
// "liquid glass" cards (translucent gradient + hairline border, blurred only
// where it pays off), big rounded corners and generous spacing.

import 'package:flutter/material.dart';

class AppColors {
  static const Color ink = Color(0xFF06080C);
  static const Color inkSoft = Color(0xFF0B0E15);
  static const Color surface = Color(0xFF11151E);
  static const Color surfaceHigh = Color(0xFF171C27);
  static const Color outline = Color(0xFF262D3B);
  static const Color textPrimary = Color(0xFFF7F3EA);
  static const Color textSecondary = Color(0xFFA3ABBA);
  static const Color textMuted = Color(0xFF6B7382);
  static const Color gold = Color(0xFFFFB547);
  static const Color positive = Color(0xFF3DDC97);
  static const Color negative = Color(0xFFFF6B6B);
  static const Color warning = Color(0xFFFFC857);
}

class AccentOption {
  const AccentOption(this.key, this.color);

  final String key;
  final Color color;
}

const List<AccentOption> kAccents = <AccentOption>[
  AccentOption('gold', Color(0xFFFFB547)),
  AccentOption('coral', Color(0xFFFF7A59)),
  AccentOption('rose', Color(0xFFF472B6)),
  AccentOption('mint', Color(0xFF43D6A0)),
  AccentOption('violet', Color(0xFFA78BFA)),
];

Color accentColor(int index) {
  if (index < 0 || index >= kAccents.length) {
    return kAccents[0].color;
  }
  return kAccents[index].color;
}

/// Category and account colours the pickers offer.
const List<int> kSwatchColors = <int>[
  0xFFFFB547,
  0xFFFF7A59,
  0xFFF472B6,
  0xFFFB7185,
  0xFFA78BFA,
  0xFF60A5FA,
  0xFF38BDF8,
  0xFF2DD4BF,
  0xFF34D399,
  0xFFFBBF24,
  0xFF94A3B8,
];

class AppRadius {
  static const double card = 26;
  static const double panel = 22;
  static const double field = 16;
  static const double pill = 999;
}

class AppSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

ThemeData buildAppTheme(int accentIndex) {
  final Color accent = accentColor(accentIndex);
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: Brightness.dark,
  ).copyWith(
    primary: accent,
    onPrimary: const Color(0xFF1A1200),
    secondary: accent,
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    error: AppColors.negative,
  );
  final ThemeData base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
  );
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.ink,
    canvasColor: AppColors.ink,
    splashColor: accent.withAlpha(28),
    highlightColor: accent.withAlpha(10),
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    ),
    iconTheme: const IconThemeData(color: AppColors.textPrimary),
    dividerColor: AppColors.outline,
  );
}
