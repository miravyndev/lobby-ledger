// The Lobby mark drawn with a CustomPainter so it stays crisp at any size and
// follows the current accent: a pointed Persian arch on a plinth, three rising
// ledger bars inside it and a coral spark. Same geometry as the launcher icon.

import 'dart:math' as math;
import 'dart:ui' show MaskFilter;

import 'package:flutter/material.dart';

import '../theme/theme.dart';

class LobbyMark extends StatelessWidget {
  const LobbyMark({
    super.key,
    this.size = 32,
    this.color = AppColors.gold,
    this.sparkColor = AppColors.coral,
    this.glow = false,
  });

  final double size;
  final Color color;
  final Color sparkColor;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _LobbyMarkPainter(color: color, sparkColor: sparkColor, glow: glow),
      ),
    );
  }
}

class _LobbyMarkPainter extends CustomPainter {
  _LobbyMarkPainter({required this.color, required this.sparkColor, this.glow = false});

  final Color color;
  final Color sparkColor;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = math.min(size.width, size.height);
    final double ox = (size.width - s) / 2;
    final double oy = (size.height - s) / 2;
    canvas.save();
    canvas.translate(ox, oy);

    if (glow) {
      final Paint halo = Paint()
        ..color = color.withAlpha(46)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
      canvas.drawCircle(Offset(0.5 * s, 0.5 * s), 0.28 * s, halo);
    }

    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.052 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint fill = Paint()..color = color;

    // Arch legs and pointed shoulders.
    final Path arch = Path()
      ..moveTo(0.290 * s, 0.756 * s)
      ..lineTo(0.290 * s, 0.452 * s)
      ..cubicTo(0.290 * s, 0.330 * s, 0.405 * s, 0.250 * s, 0.500 * s, 0.216 * s)
      ..cubicTo(0.595 * s, 0.250 * s, 0.710 * s, 0.330 * s, 0.710 * s, 0.452 * s)
      ..lineTo(0.710 * s, 0.756 * s);
    canvas.drawPath(arch, stroke);

    // Plinth.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(0.205 * s, 0.744 * s, 0.795 * s, 0.800 * s),
        Radius.circular(0.028 * s),
      ),
      fill,
    );

    // Three rising bars.
    const List<List<double>> bars = <List<double>>[
      <double>[0.408, 0.582],
      <double>[0.500, 0.500],
      <double>[0.592, 0.418],
    ];
    final double barW = 0.068 * s;
    for (final List<double> bar in bars) {
      final double cx = bar[0] * s;
      final double top = bar[1] * s;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(cx - barW / 2, top, cx + barW / 2, 0.772 * s),
          Radius.circular(barW / 2),
        ),
        fill,
      );
    }

    // Coral spark.
    final double cx = 0.803 * s;
    final double cy = 0.232 * s;
    final double r = 0.056 * s;
    final double k = r * 0.16;
    final Path spark = Path()
      ..moveTo(cx, cy - r)
      ..quadraticBezierTo(cx + k, cy - k, cx + r, cy)
      ..quadraticBezierTo(cx + k, cy + k, cx, cy + r)
      ..quadraticBezierTo(cx - k, cy + k, cx - r, cy)
      ..quadraticBezierTo(cx - k, cy - k, cx, cy - r)
      ..close();
    canvas.drawPath(spark, Paint()..color = sparkColor);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LobbyMarkPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.sparkColor != sparkColor || oldDelegate.glow != glow;
  }
}

/// The mark on a rounded glass squircle tile: the app's badge in headers.
class LobbyBadge extends StatelessWidget {
  const LobbyBadge({super.key, this.size = 44, this.accent = AppColors.gold});

  final double size;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.32),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF243048), Color(0xFF0C111B)],
        ),
        border: Border.all(color: accent.withAlpha(110), width: 1.2),
        boxShadow: <BoxShadow>[
          BoxShadow(color: accent.withAlpha(34), blurRadius: size * 0.42, offset: const Offset(0, size * 0.14)),
        ],
      ),
      padding: EdgeInsets.all(size * 0.16),
      child: LobbyMark(size: size * 0.68, color: accent),
    );
  }
}

/// A large, very quiet pointed arch used as a watermark behind hero cards.
class ArchWatermark extends StatelessWidget {
  const ArchWatermark({super.key, this.size = 190, this.color = AppColors.gold, this.opacity = 0.09});

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: size,
        height: size * 1.18,
        child: CustomPaint(
          painter: _ArchWatermarkPainter(color: color.withAlpha((opacity * 255).round())),
        ),
      ),
    );
  }
}

class _ArchWatermarkPainter extends CustomPainter {
  _ArchWatermarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    for (int i = 0; i < 4; i++) {
      final double inset = i * 0.11;
      final double l = (0.06 + inset) * w;
      final double r = (0.94 - inset) * w;
      final double bottom = (0.98 - i * 0.02) * h;
      final double shoulder = (0.46 + inset * 0.5) * h;
      final double apex = (0.10 + inset * 0.9) * h;
      final Path p = Path()
        ..moveTo(l, bottom)
        ..lineTo(l, shoulder)
        ..cubicTo(l, shoulder - 0.18 * h, w * 0.36, apex + 0.06 * h, w * 0.5, apex)
        ..cubicTo(w * 0.64, apex + 0.06 * h, r, shoulder - 0.18 * h, r, shoulder)
        ..lineTo(r, bottom);
      final Paint paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = i == 0 ? 2.4 : 1.2
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(p, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ArchWatermarkPainter oldDelegate) => oldDelegate.color != color;
}
