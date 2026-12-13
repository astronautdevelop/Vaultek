import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:window_manager/window_manager.dart';
import '../services/settings_service.dart';
import '../theme/vaultek_colors.dart';

class AppBackground extends StatelessWidget {
  final Widget child;

  final double gridOpacity;
  final double cellSize;
  final Color? gridColor;
  final bool showIdleGrid;
  final double flashDensity;
  final int maxActiveFlashes;
  final int? targetFps;
  final bool? forceAnimate;
  final double? idleOpacity;
  final double? flashOpacityMultiplier;

  /// Se true, disegna due bande nere sfumate sui lati esterni
  /// (vignetta orizzontale). Utile su Dashboard in fullscreen.
  final bool sideVignette;

  /// Larghezza massima del contenuto della Dashboard: le bande occupano
  /// solo lo spazio esterno a questo valore.
  final double vignetteContentWidth;

  const AppBackground({
    super.key,
    required this.child,
    this.gridOpacity = 0.35,
    this.cellSize = 12,
    this.gridColor,
    this.showIdleGrid = true,
    this.flashDensity = 0.05,
    this.maxActiveFlashes = 1500,
    this.targetFps = 30,
    this.forceAnimate,
    this.idleOpacity,
    this.flashOpacityMultiplier,
    this.sideVignette = false,
    this.vignetteContentWidth = 1200,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final effectiveGridColor = gridColor ?? context.cGridColor;
    final effectiveOpacity =
        isDark ? gridOpacity : (gridOpacity * 1.05).clamp(0.0, 0.6);
    final effectiveIdle = idleOpacity ?? (isDark ? 0.04 : 0.10);
    final effectiveFlashMult =
        flashOpacityMultiplier ?? (isDark ? 1.0 : 1.2);

    return AnimatedBuilder(
      animation: Listenable.merge([
        SettingsService.instance.animatedBackgroundEnabled,
        SettingsService.instance.backgroundStyleIndex,
        SettingsService.instance.themeMode,
      ]),
      builder: (context, _) {
        final gradient = context.cGradient;
        final animatedPref =
            SettingsService.instance.animatedBackgroundEnabled.value;
        final shouldAnimate = forceAnimate ?? animatedPref;

        return Stack(
          fit: StackFit.expand,
          children: [
            // 1. Gradiente di base.
            DecoratedBox(
              decoration: BoxDecoration(gradient: gradient),
            ),

            // 2. Glow radiale (solo light).
            if (!isDark)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-0.55, -0.7),
                        radius: 1.1,
                        colors: [
                          Colors.white.withOpacity(0.55),
                          Colors.white.withOpacity(0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // 3. Griglia flick.
            if (shouldAnimate)
              Positioned.fill(
                child: IgnorePointer(
                  child: _GridFlickLayer(
                    cellSize: cellSize,
                    maxOpacity: effectiveOpacity,
                    idleOpacity: effectiveIdle,
                    flashMultiplier: effectiveFlashMult,
                    color: effectiveGridColor,
                    showIdleGrid: showIdleGrid,
                    flashDensity: flashDensity,
                    maxActiveFlashes: maxActiveFlashes,
                    targetFps: targetFps,
                  ),
                ),
              ),

            // 4. Bande laterali (opzionale).
            if (sideVignette)
              Positioned.fill(
                child: IgnorePointer(
                  child: LayoutBuilder(
                    builder: (ctx, constraints) {
                      final bandWidth =
                          (constraints.maxWidth - vignetteContentWidth) / 2;
                      if (bandWidth <= 0) return const SizedBox.shrink();
                      return Row(
                        children: [
                          Container(
                            width: bandWidth,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  Colors.black.withOpacity(0.9),
                                  Colors.black.withOpacity(0.0),
                                ],
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: bandWidth,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerRight,
                                end: Alignment.centerLeft,
                                colors: [
                                  Colors.black.withOpacity(0.9),
                                  Colors.black.withOpacity(0.0),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),

            child,
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Griglia flick (rifattorizzata con Timer.periodic)
// ---------------------------------------------------------------------------

class _GridFlickLayer extends StatefulWidget {
  final double cellSize;
  final double maxOpacity;
  final double idleOpacity;
  final double flashMultiplier;
  final Color color;
  final bool showIdleGrid;
  final double flashDensity;
  final int maxActiveFlashes;
  final int? targetFps;

  const _GridFlickLayer({
    required this.cellSize,
    required this.maxOpacity,
    required this.idleOpacity,
    required this.flashMultiplier,
    required this.color,
    required this.showIdleGrid,
    required this.flashDensity,
    required this.maxActiveFlashes,
    required this.targetFps,
  });

  @override
  State<_GridFlickLayer> createState() => _GridFlickLayerState();
}

class _GridFlickLayerState extends State<_GridFlickLayer> {
  final ValueNotifier<double> _t = ValueNotifier<double>(0);
  Timer? _tickTimer;
  Timer? _visibilityTimer;
  bool _windowVisible = true;

  @override
  void initState() {
    super.initState();
    _startTickTimer();

    // Su Windows controlliamo la visibilità della finestra una volta al
    // secondo: se è in tray (nascosta), sospendiamo l'aggiornamento per
    // evitare lavoro inutile.
    if (Platform.isWindows) {
      _visibilityTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _checkVisibility(),
      );
    }
  }

  void _startTickTimer() {
    _tickTimer?.cancel();
    final fps = widget.targetFps ?? 30;
    final period = Duration(milliseconds: (1000 / fps).round());
    _tickTimer = Timer.periodic(period, (_) => _tick());
  }

  Future<void> _checkVisibility() async {
    if (!mounted) return;
    try {
      _windowVisible = await windowManager.isVisible();
    } catch (_) {
      _windowVisible = true;
    }
  }

  void _tick() {
    if (!mounted || !_windowVisible) return;
    _t.value = DateTime.now().millisecondsSinceEpoch / 1000.0;
    // Forza Flutter a produrre un frame anche quando la finestra
    // ha perso il focus (altrimenti il Ticker classico si ferma).
    SchedulerBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _visibilityTimer?.cancel();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.showIdleGrid)
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _IdleGridPainter(
                  cellSize: widget.cellSize,
                  color: widget.color,
                  opacity: widget.idleOpacity,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _FlashesPainter(
                t: _t,
                cellSize: widget.cellSize,
                maxOpacity: widget.maxOpacity,
                flashMultiplier: widget.flashMultiplier,
                color: widget.color,
                flashDensity: widget.flashDensity,
                maxActiveFlashes: widget.maxActiveFlashes,
              ),
              size: Size.infinite,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Griglia statica
// ---------------------------------------------------------------------------

class _IdleGridPainter extends CustomPainter {
  final double cellSize;
  final Color color;
  final double opacity;

  const _IdleGridPainter({
    required this.cellSize,
    required this.color,
    required this.opacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color.withOpacity(opacity);

    for (double x = 0; x <= size.width; x += cellSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += cellSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _IdleGridPainter old) {
    return old.cellSize != cellSize ||
        old.color != color ||
        old.opacity != opacity;
  }
}

// ---------------------------------------------------------------------------
// Flash animati
// ---------------------------------------------------------------------------

class _Flash {
  final int c;
  final int r;
  final double start;
  final double dur;

  const _Flash({
    required this.c,
    required this.r,
    required this.start,
    required this.dur,
  });
}

class _FlashesPainter extends CustomPainter {
  final ValueNotifier<double> t;
  final double cellSize;
  final double maxOpacity;
  final double flashMultiplier;
  final Color color;
  final double flashDensity;
  final int maxActiveFlashes;

  final List<_Flash> _active = <_Flash>[];
  final Set<int> _occupied = <int>{};
  final math.Random _rng = math.Random();

  Size _cachedSize = Size.zero;
  int _cols = 0;
  int _rows = 0;

  _FlashesPainter({
    required this.t,
    required this.cellSize,
    required this.maxOpacity,
    required this.flashMultiplier,
    required this.color,
    required this.flashDensity,
    required this.maxActiveFlashes,
  }) : super(repaint: t);

  int get _targetActive {
    final total = _cols * _rows;
    if (total <= 0) return 0;
    final byDensity = (total * flashDensity).round();
    return math.min(byDensity, maxActiveFlashes);
  }

  void _initForSize(Size size) {
    _cols = (size.width / cellSize).ceil();
    _rows = (size.height / cellSize).ceil();
    _cachedSize = size;
    _active.clear();
    _occupied.clear();
    _seed();
  }

  void _seed() {
    final target = _targetActive;
    if (target <= 0) return;
    final now = t.value;
    int budget = (target * 1.5).round() + 10;
    int spawned = 0;
    while (spawned < target && budget-- > 0) {
      if (_trySpawn(now, spread: true)) spawned++;
    }
  }

  bool _trySpawn(double time, {bool spread = false}) {
    if (_cols <= 0 || _rows <= 0) return false;
    for (int attempt = 0; attempt < 20; attempt++) {
      final c = _rng.nextInt(_cols);
      final r = _rng.nextInt(_rows);
      final key = r * _cols + c;
      if (_occupied.contains(key)) continue;

      final dur = 0.15 + _rng.nextDouble() * 0.45;
      final start = spread ? time - _rng.nextDouble() * dur : time;

      _occupied.add(key);
      _active.add(_Flash(c: c, r: r, start: start, dur: dur));
      return true;
    }
    return false;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size != _cachedSize) _initForSize(size);
    if (_cols <= 0 || _rows <= 0) return;

    final time = t.value;

    if (_active.isNotEmpty) {
      _active.removeWhere((f) {
        final done = (time - f.start) >= f.dur;
        if (done) _occupied.remove(f.r * _cols + f.c);
        return done;
      });
    }

    final target = _targetActive;
    int spawnBudget = 100;
    while (_active.length < target && spawnBudget-- > 0) {
      if (!_trySpawn(time)) break;
    }

    final paint = Paint()..style = PaintingStyle.fill;
    final w = cellSize - 3;
    final h = cellSize - 3;
    if (w <= 0 || h <= 0) return;

    for (final f in _active) {
      final local = (time - f.start) / f.dur;
      if (local < 0 || local >= 1) continue;
      final baseA = math.sin(local * math.pi) * maxOpacity;
      final a = (baseA * flashMultiplier).clamp(0.0, 1.0);
      if (a < 0.01) continue;
      paint.color = color.withOpacity(a);
      canvas.drawRect(
        Rect.fromLTWH(
          f.c * cellSize + 1.5,
          f.r * cellSize + 1.5,
          w,
          h,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FlashesPainter old) {
    return old.cellSize != cellSize ||
        old.maxOpacity != maxOpacity ||
        old.flashMultiplier != flashMultiplier ||
        old.color != color ||
        old.flashDensity != flashDensity ||
        old.maxActiveFlashes != maxActiveFlashes;
  }
}