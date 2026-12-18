// The liquid-glass building blocks: the shared backdrop and GlassCard.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Obsidian backdrop with three soft radial lights (accent top-right, coral
/// bottom-left, a violet hint) and a very faint grain-free sheen. Painted
/// with gradients only, no blur filter, so it stays smooth on weak phones.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.accent, required this.child});

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        const Positioned.fill(child: ColoredBox(color: AppColors.ink)),
        PositionedDirectional(
          top: -210,
          end: -150,
          child: IgnorePointer(
            child: Container(
              width: 460,
              height: 460,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: <Color>[accent.withAlpha(52), accent.withAlpha(0)],
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          bottom: -220,
          start: -170,
          child: IgnorePointer(
            child: Container(
              width: 500,
              height: 500,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFFFF7A59).withAlpha(26),
                    const Color(0xFFFF7A59).withAlpha(0),
                  ],
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: 260,
          start: -220,
          child: IgnorePointer(
            child: Container(
              width: 420,
              height: 420,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFF7C6BF5).withAlpha(20),
                    const Color(0xFF7C6BF5).withAlpha(0),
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

/// A translucent gradient card with a bright top edge and a hairline border.
/// [blur] adds a BackdropFilter for the hero cards and bottom sheets; list
/// cards leave it off so scrolling stays cheap.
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
    this.elevated = false,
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
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(radius),
        gradient: gradient ??
            (background == null
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[Color(0x16FFFFFF), Color(0x08FFFFFF)],
                  )
                : null),
        border: Border.all(color: borderColor ?? Colors.white.withAlpha(24), width: 1),
        boxShadow: elevated
            ? <BoxShadow>[
                BoxShadow(color: Colors.black.withAlpha(90), blurRadius: 30, offset: const Offset(0, 16)),
              ]
            : null,
      ),
      child: child,
    );
    if (blur) {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: content,
        ),
      );
    } else {
      content = ClipRRect(borderRadius: BorderRadius.circular(radius), child: content);
    }
    if (onTap != null) {
      content = PressScale(onTap: onTap, child: content);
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
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
