import 'package:flutter/material.dart';

/// Widget riutilizzabile: ingrandisce leggermente il figlio quando
/// il mouse ci passa sopra. Usato sulle card della Dashboard.
///
/// Non modifica il layout (usa Transform.scale internamente), quindi
/// non causa reflow né salti nella GridView.
class HoverScale extends StatefulWidget {
  final Widget child;
  final double scale;
  final Duration duration;
  final Curve curve;
  final bool enableCursor;

  const HoverScale({
    super.key,
    required this.child,
    this.scale = 1.03,
    this.duration = const Duration(milliseconds: 160),
    this.curve = Curves.easeOut,
    this.enableCursor = true,
  });

  @override
  State<HoverScale> createState() => _HoverScaleState();
}

class _HoverScaleState extends State<HoverScale> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor:
          widget.enableCursor ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedScale(
        scale: _hovering ? widget.scale : 1.0,
        duration: widget.duration,
        curve: widget.curve,
        alignment: Alignment.center,
        child: widget.child,
      ),
    );
  }
}