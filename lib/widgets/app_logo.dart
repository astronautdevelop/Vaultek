import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/vaultek_colors.dart';

class AppLogo extends StatelessWidget {
  final double size;
  final String assetPath;

  /// Se null, il logo assume automaticamente il colore del tema:
  /// bianco in dark, scuro in light.
  final Color? color;

  const AppLogo({
    super.key,
    this.size = 28,
    this.assetPath = 'assets/icons/logo_home.svg',
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? context.cText;
    return SizedBox(
      width: size,
      height: size,
      child: SvgPicture.asset(
        assetPath,
        fit: BoxFit.contain,
        colorFilter: ColorFilter.mode(effectiveColor, BlendMode.srcIn),
      ),
    );
  }
}