// Lobby Ledger's look, v0.3.0: deep obsidian glass with The Lobby's warm
// gold and a coral spark. Three surface levels, one type scale, tabular
// figures for money, and gradients that read as light rather than paint.

import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

class AppColors {
  static const Color ink = Color(0xFF04060A);
  static const Color inkSoft = Color(0xFF0A0E16);
  static const Color surface = Color(0xFF10151F);
  static const Color surfaceHigh = Color(0xFF182031);
  static const Color outline = Color(0xFF253046);
  static const Color textPrimary = Color(0xFFF8F4EA);
  static const Color textSecondary = Color(0xFFA9B2C3);
  static const Color textMuted = Color(0xFF6C7688);
  static const Color gold = Color(0xFFF7C26B);
  static const Color goldDeep = Color(0xFFE08E2B);
  static const Color goldLight = Color(0xFFFFE7BD);
  static const Color coral = Color(0xFFFF7A59);
  static const Color positive = Color(0xFF3EE0A1);
  static const Color negative = Color(0xFFFF6B7A);
  static const Color warning = Color(0xFFFFD166);
  static const Color violet = Color(0xFFA78BFA);
}

class AccentOption {
  const AccentOption(this.key, this.color, this.deep);

  final String key;
  final Color color;
  final Color deep;
}

const List<AccentOption> kAccents = <AccentOption>[
  AccentOption('gold', Color(0xFFF7C26B), Color(0xFFE08E2B)),
  AccentOption('coral', Color(0xFFFF7A59), Color(0xFFD9482B)),
  AccentOption('rose', Color(0xFFF472B6), Color(0xFFC2427F)),
  AccentOption('mint', Color(0xFF43D6A0), Color(0xFF1E9C70)),
  AccentOption('violet', Color(0xFFA78BFA), Color(0xFF7455D6)),
];

Color accentColor(int index) {
  if (index < 0 || index >= kAccents.length) {
    return kAccents[0].color;
  }
  return kAccents[index].color;
}

Color accentDeepColor(int index) {
  if (index < 0 || index >= kAccents.length) {
    return kAccents[0].deep;
  }
  return kAccents[index].deep;
}

/// Category and account colours the pickers offer.
const List<int> kSwatchColors = <int>[
  0xFFF7C26B,
  0xFFFF7A59,
  0xFFF472B6,
  0xFFFB7185,
  0xFFA78BFA,
  0xFF60A5FA,
  0xFF38BDF8,
  0xFF2DD4BF,
  0xFF34D399,
  0xFFFFD166,
  0xFF94A3B8,
];

class AppRadius {
  static const double card = 28;
  static const double panel = 22;
  static const double field = 18;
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

/// The type scale every screen draws from.
class AppText {
  static const List<FontFeature> tabular = <FontFeature>[FontFeature.tabularFigures()];

  static const TextStyle display = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.7,
    height: 1.08,
    color: AppColors.textPrimary,
    fontFeatures: tabular,
  );

  static const TextStyle screenTitle = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.5,
    height: 1.12,
    color: AppColors.textPrimary,
  );

  static const TextStyle title = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
    color: AppColors.textPrimary,
  );

  static const TextStyle section = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.1,
    color: AppColors.textPrimary,
  );

  static const TextStyle body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.5,
    color: AppColors.textPrimary,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.5,
    color: AppColors.textSecondary,
  );

  static const TextStyle label = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.3,
    color: AppColors.textSecondary,
  );

  static const TextStyle amount = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.1,
    color: AppColors.textPrimary,
    fontFeatures: tabular,
  );
}

/// Reusable gradient recipes so cards share the same light.
class LobbyGradients {
  static LinearGradient accent(Color accent, Color deep, {double top = 0.42}) {
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        accent.withAlpha((top * 255).round()),
        Colors.white.withAlpha(14),
        Colors.white.withAlpha(4),
      ],
      stops: const <double>[0.0, 0.55, 1.0],
    );
  }

  static LinearGradient button(Color accent, Color deep) {
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[accent, Color.lerp(accent, deep, 0.65) ?? deep],
    );
  }

  static const LinearGradient glass = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0x1AFFFFFF), Color(0x0AFFFFFF)],
  );

  static const LinearGradient dock = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0xF2212938), Color(0xF20C111B)],
  );
}

ThemeData buildAppTheme(int accentIndex) {
  final Color accent = accentColor(accentIndex);
  final Color deep = accentDeepColor(accentIndex);
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: Brightness.dark,
  ).copyWith(
    primary: accent,
    onPrimary: const Color(0xFF171007),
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
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
        return states.contains(WidgetState.selected) ? const Color(0xFF171007) : AppColors.textSecondary;
      }),
      trackColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
        return states.contains(WidgetState.selected) ? accent : Colors.white.withAlpha(28);
      }),
      trackOutlineColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: accent,
      selectionColor: accent.withAlpha(70),
      selectionHandleColor: accent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
      labelStyle: const TextStyle(color: AppColors.textSecondary),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceHigh,
      contentTextStyle: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 13),
    ),
  );
}
