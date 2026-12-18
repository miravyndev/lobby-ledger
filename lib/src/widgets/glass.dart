// The liquid-glass building blocks: the shared backdrop and GlassCard.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Ink background with two soft accent glows. Painted once per screen; no
/// blur filter, just radial gradients, so it stays smooth on weak phones.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.accent, required this.child});

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        const Positioned.fill(child: ColoredBox(color: AppColors.ink)),
        Positioned(
          top: -160,
          right: -120,
          child: IgnorePointer(
            child: Container(
              width: 380,
              height: 380,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: <Color>[accent.withAlpha(46), accent.withAlpha(0)],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -180,
          left: -140,
          child: IgnorePointer(
            child: Container(
              width: 420,
              height: 420,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFFFF7A59).withAlpha(22),
                    const Color(0xFFFF7A59).withAlpha(0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

/// A translucent gradient card with a hairline border. [blur] adds a
/// BackdropFilter for the hero card and bottom sheets; list cards leave it off.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = AppRadius.card,
    this.blur = false,
    this.onTap,
    this.gradient,
    this.borderColor,
    this.margin,
    this.background,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool blur;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color? borderColor;
  final EdgeInsetsGeometry? margin;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(radius),
        gradient: gradient ??
            (background == null
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[Colors.white.withAlpha(20), Colors.white.withAlpha(6)],
                  )
                : null),
        border: Border.all(color: borderColor ?? Colors.white.withAlpha(22), width: 1),
      ),
      child: child,
    );
    if (blur) {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: content,
        ),
      );
    } else {
      content = ClipRRect(borderRadius: BorderRadius.circular(radius), child: content);
    }
    if (onTap != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: content,
      );
    }
    if (margin != null) {
      return Padding(padding: margin!, child: content);
    }
    return content;
  }
}

/// Scales its child down a touch while pressed. Used on cards and buttons so
/// taps feel physical without any dependency.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.onTap, this.scale = 0.97});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
