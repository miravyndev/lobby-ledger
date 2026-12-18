// Hand-painted charts: no chart package, just CustomPainter so they stay
// light and match the theme exactly.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/theme.dart';

class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 10,
    this.trackColor,
  });

  final double value;
  final Color color;
  final double height;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final double clamped = value.isNaN ? 0 : value.clamp(0.0, 1.0).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double target = constraints.maxWidth * clamped;
          return Stack(
            children: <Widget>[
              Container(height: height, color: trackColor ?? Colors.white.withAlpha(16)),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: target),
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double width, Widget? child) {
                  return Container(
                    width: width,
                    height: height,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(height),
                      gradient: LinearGradient(
                        colors: <Color>[color.withAlpha(190), color],
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class DonutSliceData {
  const DonutSliceData({required this.value, required this.color});

  final double value;
  final Color color;
}

class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.slices,
    required this.center,
    this.size = 172,
    this.stroke = 22,
  });

  final List<DonutSliceData> slices;
  final Widget center;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 750),
        curve: Curves.easeOutCubic,
        builder: (BuildContext context, double t, Widget? child) {
          return CustomPaint(
            painter: _DonutPainter(slices: slices, stroke: stroke, progress: t),
            child: Center(child: center),
          );
        },
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.slices, required this.stroke, required this.progress});

  final List<DonutSliceData> slices;
  final double stroke;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (size.shortestSide - stroke) / 2;
    if (radius <= 0) {
      return;
    }
    final Rect rect = Rect.fromCircle(center: center, radius: radius);
    final Paint track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = Colors.white.withAlpha(14);
    canvas.drawCircle(center, radius, track);
    double total = 0;
    int visible = 0;
    for (final DonutSliceData s in slices) {
      if (s.value > 0) {
        total += s.value;
        visible++;
      }
    }
    if (total <= 0) {
      return;
    }
    final double gap = visible > 1 ? 0.035 : 0;
    double start = -math.pi / 2;
    for (final DonutSliceData s in slices) {
      if (s.value <= 0) {
        continue;
      }
      final double sweep = (s.value / total) * 2 * math.pi * progress;
      final double drawSweep = sweep - gap > 0 ? sweep - gap : 0;
      final Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = s.color;
      canvas.drawArc(rect, start, drawSweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.stroke != stroke ||
        oldDelegate.slices != slices;
  }
}

class BarGroup {
  const BarGroup({required this.label, required this.income, required this.expense});

  final String label;
  final double income;
  final double expense;
}

class GroupedBars extends StatelessWidget {
  const GroupedBars({
    super.key,
    required this.groups,
    required this.labelStyle,
    this.height = 150,
    this.incomeColor = AppColors.positive,
    this.expenseColor = AppColors.negative,
  });

  final List<BarGroup> groups;
  final TextStyle labelStyle;
  final double height;
  final Color incomeColor;
  final Color expenseColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        SizedBox(
          height: height,
          width: double.infinity,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (BuildContext context, double t, Widget? child) {
              return CustomPaint(
                painter: _BarsPainter(
                  groups: groups,
                  progress: t,
                  incomeColor: incomeColor,
                  expenseColor: expenseColor,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            for (final BarGroup g in groups)
              Expanded(
                child: Text(
                  g.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: labelStyle,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.groups,
    required this.progress,
    required this.incomeColor,
    required this.expenseColor,
  });

  final List<BarGroup> groups;
  final double progress;
  final Color incomeColor;
  final Color expenseColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (groups.isEmpty) {
      return;
    }
    double maxValue = 0;
    for (final BarGroup g in groups) {
      maxValue = math.max(maxValue, math.max(g.income, g.expense));
    }
    if (maxValue <= 0) {
      maxValue = 1;
    }
    final double baseline = size.height;
    final double slot = size.width / groups.length;
    final double barWidth = math.min(12.0, slot * 0.24);
    final Paint paint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < groups.length; i++) {
      final BarGroup g = groups[i];
      final double cx = slot * i + slot / 2;
      final double incomeHeight = (g.income / maxValue) * (size.height - 6) * progress;
      final double expenseHeight = (g.expense / maxValue) * (size.height - 6) * progress;
      paint.color = incomeColor;
      if (incomeHeight > 0.5) {
        final Rect rect = Rect.fromLTWH(cx - barWidth - 2, baseline - incomeHeight, barWidth, incomeHeight);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), paint);
      }
      paint.color = expenseColor;
      if (expenseHeight > 0.5) {
        final Rect rect = Rect.fromLTWH(cx + 2, baseline - expenseHeight, barWidth, expenseHeight);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.groups != groups;
  }
}

class LegendItem extends StatelessWidget {
  const LegendItem({super.key, required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
      ],
    );
  }
}
