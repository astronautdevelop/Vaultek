import 'package:flutter/material.dart';
import '../theme/vaultek_colors.dart';
import '../widgets/app_background.dart';
import '../widgets/app_logo.dart';
import 'unlock_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _controller.forward().whenComplete(_goToUnlock);
  }

  void _goToUnlock() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const UnlockScreen(),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Colore coerente col tema: bianco in dark, scuro in light.
    final brandColor = context.cText;
    final subColor = context.cTextSecondary;

    return Scaffold(
      body: AppBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.rectangle,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: brandColor.withOpacity(0.08),
                      blurRadius: 60,
                      spreadRadius: 20,
                    ),
                  ],
                ),
                // AppLogo ora è auto-tema: bianco in dark, scuro in light.
                child: const AppLogo(
                  size: 220,
                  assetPath: 'assets/icons/logo_splash.svg',
                ),
              ),
              const SizedBox(height: 32),
              Text(
                'A R C H I V I O   S I C U R O',
                style: TextStyle(
                  fontSize: 12,
                  color: subColor,
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(height: 72),
              SizedBox(
                width: 260,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (_, __) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: _controller.value,
                        minHeight: 4,
                        backgroundColor: brandColor.withOpacity(0.1),
                        valueColor:
                            AlwaysStoppedAnimation(subColor),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}