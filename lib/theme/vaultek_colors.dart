import 'package:flutter/material.dart';

class VaultekColors {
  VaultekColors._();

  /// Gradiente scuro di default (viola attuale).
  static const LinearGradient darkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1E1E2C),
      Color(0xFF2D2D44),
      Color(0xFF4A4A6A),
    ],
  );

  /// Palette di sfondi dark selezionabili dall'utente.
  /// L'indice 0 corrisponde al gradiente attuale (viola).
  static const List<LinearGradient> darkColorGradients = [
    // 0 - Viola (default)
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF1E1E2C),
        Color(0xFF2D2D44),
        Color(0xFF4A4A6A),
      ],
    ),
    // 1 - Blu
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF0F1B2D),
        Color(0xFF1E3350),
        Color(0xFF3A6B9C),
      ],
    ),
    // 2 - Verde
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF0F2620),
        Color(0xFF1E4A3A),
        Color(0xFF3A8C6B),
      ],
    ),
    // 3 - Bordeaux
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF2A0F14),
        Color(0xFF4A1E28),
        Color(0xFF8C3A4A),
      ],
    ),
    // 4 - Rosa
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF2A0F1E),
        Color(0xFF4A1E35),
        Color(0xFF8C3A6B),
      ],
    ),
  ];

  /// Nomi mostrati sotto i pallini in Impostazioni.
  static const List<String> darkColorNames = [
    'Viola',
    'Blu',
    'Verde',
    'Bordeaux',
    'Rosa',
  ];

  /// Gradiente chiaro: invariato (la scelta colore vale solo in dark).
  static const LinearGradient lightGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFDDE7F5),
      Color(0xFFC6D2E8),
      Color(0xFFA8B8D8),
    ],
  );
}

extension VaultekContext on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  Color get cText =>
      isDark ? Colors.white : const Color(0xFF1E1E2C);
  Color get cTextSecondary =>
      isDark ? Colors.white70 : const Color(0xFF3A3A55);
  Color get cTextTertiary =>
      isDark ? Colors.white60 : const Color(0xFF5A5A7A);
  Color get cTextMuted =>
      isDark ? Colors.white54 : const Color(0xFF7A7A95);

  Color get cInputFill => isDark
      ? Colors.black.withOpacity(0.2)
      : Colors.white.withOpacity(0.75);

  Color get cBorder => isDark
      ? Colors.white.withOpacity(0.2)
      : Colors.white.withOpacity(0.85);

  Color get cDivider => isDark
      ? Colors.white.withOpacity(0.1)
      : const Color(0xFF1E1E2C).withOpacity(0.1);

  LinearGradient get cGradient => isDark
      ? VaultekColors.darkColorGradients[
          _clampIndex(_selectedColorIndexStatic)]
      : VaultekColors.lightGradient;

  Color get cGridColor => isDark
      ? const Color(0xFFC9D9FF)
      : const Color(0xFF4A7BC8);

  Color get cAccent => isDark
      ? Colors.white.withOpacity(0.22)
      : const Color(0xFF3A5A8C);

  Color get cAccentForeground => Colors.white;

  Color get cAccentBorder =>
      isDark ? Colors.white.withOpacity(0.4) : Colors.transparent;

  int _clampIndex(int i) {
    if (i < 0) return 0;
    if (i >= VaultekColors.darkColorGradients.length) return 0;
    return i;
  }

  /// L'indice viene impostato da SettingsService tramite un setter statico
  /// per evitare dipendenze circolari (settings_service importa
  /// vaultek_colors? No: è il contrario).
  static int _selectedColorIndexStatic = 0;
  static void setSelectedColorIndex(int index) {
    _selectedColorIndexStatic = index;
  }
}