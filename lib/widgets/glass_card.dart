import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/vaultek_colors.dart';

class GlassCard extends StatelessWidget {
  final Widget child;
  final double blur;
  final double opacity;
  final double borderRadius;
  final double padding;

  /// Se specificato, sostituisce il colore del bordo standard.
  final Color? borderOverride;

  /// Se specificato, aggiunge un alone (glow) esterno.
  final Color? glowColor;

  const GlassCard({
    super.key,
    required this.child,
    this.blur = 15.0,
    this.opacity = 0.15,
    this.borderRadius = 20.0,
    this.padding = 20.0,
    this.borderOverride,
    this.glowColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    final effectiveOpacity = isDark
        ? opacity
        : (opacity + 0.4).clamp(0.0, 0.65);

    final borderColor = borderOverride ??
        (isDark
            ? Colors.white.withOpacity(0.2)
            : Colors.white.withOpacity(0.85));

    final shadowColor = isDark
        ? Colors.black.withOpacity(0.2)
        : const Color(0xFF3A5A8C).withOpacity(0.18);

    final highlight = isDark
        ? Colors.transparent
        : Colors.white.withOpacity(0.55);

    final shadows = <BoxShadow>[
      if (glowColor != null)
        BoxShadow(
          color: glowColor!.withOpacity(0.35),
          blurRadius: 18,
          spreadRadius: 2,
        ),
      BoxShadow(
        color: shadowColor,
        blurRadius: 20,
        spreadRadius: 2,
        offset: isDark ? Offset.zero : const Offset(0, 6),
      ),
      if (!isDark)
        BoxShadow(
          color: highlight,
          blurRadius: 8,
          spreadRadius: 0,
          offset: const Offset(0, -2),
        ),
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(effectiveOpacity),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: borderColor, width: 1.5),
            boxShadow: shadows,
          ),
          child: child,
        ),
      ),
    );
  }
}