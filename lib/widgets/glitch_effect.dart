import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Effetto glitch RGB applicabile a un widget specifico (card, pannello,
/// banner...) in momenti specifici, tramite `fire()`.
///
/// Architettura:
///  - al `fire()`, un AnimationController avvia una breve animazione (500 ms
///    di default) con intensità a campana (0→1→0);
///  - durante l'animazione il child viene mostrato al centro, sdoppiato in
///    due "fantasmi" tinti (rosso + ciano) e traslati in direzioni opposte,
///    con jitter casuale e scanlines orizzontali;
///  - fuori dall'animazione ritorna il child diretto: ZERO costo.
///
/// Uso:
/// ```dart
/// final _glitchKey = GlobalKey<GlitchEffectState>();
///
/// GlitchEffect(key: _glitchKey, child: MyCard());
///
/// // Dove serve:
/// _glitchKey.currentState?.fire();
/// ```
class GlitchEffect extends StatefulWidget {
  final Widget child;

  /// Durata dell'animazione di glitch.
  final Duration duration;

  /// Spostamento massimo (px) dei fantasmi RGB a intensità massima.
  final double maxShift;

  /// Mostra le scanlines orizzontali durante il glitch.
  final bool showScanlines;

  const GlitchEffect({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 500),
    this.maxShift = 12,
    this.showScanlines = true,
  });

  @override
  State<GlitchEffect> createState() => GlitchEffectState();
}

class GlitchEffectState extends State<GlitchEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final math.Random _rng = math.Random();

  double _shiftX = 0;
  double _shiftY = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _controller.addListener(_onTick);
  }

  void _onTick() {
    final v = _controller.value;
    if (v <= 0 || v >= 1) return;
    final envelope = math.sin(v * math.pi);
    // Jitter casuale ogni frame: crea il "tremolio" del glitch.
    _shiftX = (_rng.nextDouble() * 2 - 1) * widget.maxShift * envelope;
    _shiftY =
        (_rng.nextDouble() * 2 - 1) * widget.maxShift * 0.35 * envelope;
  }

  /// Avvia un glitch.
  void fire() {
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final v = _controller.value;
        // Fuori dall'animazione: ritorna child diretto, nessun overhead.
        if (v <= 0.001 || v >= 0.999) return widget.child;

        final envelope = math.sin(v * math.pi);
        final ghostOpacity = 0.55 * envelope;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Base: child originale, intatto.
            widget.child,

            // Fantasma rosso (traslato a destra).
            Positioned.fill(
              child: IgnorePointer(
                child: Transform.translate(
                  offset: Offset(_shiftX, _shiftY),
                  child: Opacity(
                    opacity: ghostOpacity,
                    child: ColorFiltered(
                      colorFilter: ColorFilter.mode(
                        Colors.redAccent.withOpacity(0.55),
                        BlendMode.srcATop,
                      ),
                      child: widget.child,
                    ),
                  ),
                ),
              ),
            ),

            // Fantasma ciano (traslato a sinistra).
            Positioned.fill(
              child: IgnorePointer(
                child: Transform.translate(
                  offset: Offset(-_shiftX, -_shiftY),
                  child: Opacity(
                    opacity: ghostOpacity,
                    child: ColorFiltered(
                      colorFilter: ColorFilter.mode(
                        Colors.cyanAccent.withOpacity(0.55),
                        BlendMode.srcATop,
                      ),
                      child: widget.child,
                    ),
                  ),
                ),
              ),
            ),

            // Scanlines orizzontali.
            if (widget.showScanlines)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _ScanlinePainter(
                      opacity: envelope * 0.4,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ScanlinePainter extends CustomPainter {
  final double opacity;

  const _ScanlinePainter({required this.opacity});

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0.01 || size.isEmpty) return;
    final paint = Paint()
      ..color = Colors.black.withOpacity(opacity * 0.5)
      ..strokeWidth = 1;
    for (double y = 0; y < size.height; y += 3) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScanlinePainter old) =>
      old.opacity != opacity;
}