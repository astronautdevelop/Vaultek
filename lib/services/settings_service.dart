import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/vaultek_colors.dart';

class SettingsService {
  SettingsService._();
  static final SettingsService instance = SettingsService._();

  static const String _keyAnimatedBg = 'animatedBackgroundEnabled';
  static const String _keyThemeMode = 'themeMode';
  static const String _keyBackgroundStyleIndex = 'backgroundStyleIndex';
  static const String _keyAutoLockMinutes = 'autoLockMinutes';

  final ValueNotifier<bool> animatedBackgroundEnabled =
      ValueNotifier<bool>(true);
  final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.dark);

  /// Indice della palette dark selezionata (0..4).
  /// Viene applicata solo in dark mode; in light si usa il gradiente chiaro.
  final ValueNotifier<int> backgroundStyleIndex = ValueNotifier<int>(0);

  /// Minuti di inattività prima del blocco automatico. 0 = disabilitato.
  final ValueNotifier<int> autoLockMinutes = ValueNotifier<int>(5);

  bool _loaded = false;
  bool get isLoaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    animatedBackgroundEnabled.value = prefs.getBool(_keyAnimatedBg) ?? true;
    final themeStr = prefs.getString(_keyThemeMode) ?? 'dark';
    themeMode.value =
        themeStr == 'light' ? ThemeMode.light : ThemeMode.dark;

    final idx = prefs.getInt(_keyBackgroundStyleIndex) ?? 0;
    final safeIdx = idx.clamp(0, VaultekColors.darkColorGradients.length - 1);
    backgroundStyleIndex.value = safeIdx;
    VaultekContext.setSelectedColorIndex(safeIdx);

    autoLockMinutes.value = prefs.getInt(_keyAutoLockMinutes) ?? 5;
    _loaded = true;
  }

  Future<void> setAnimatedBackground(bool enabled) async {
    animatedBackgroundEnabled.value = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAnimatedBg, enabled);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode.value = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyThemeMode,
      mode == ThemeMode.light ? 'light' : 'dark',
    );
  }

  Future<void> setBackgroundStyleIndex(int index) async {
    final safe = index.clamp(0, VaultekColors.darkColorGradients.length - 1);
    backgroundStyleIndex.value = safe;
    VaultekContext.setSelectedColorIndex(safe);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyBackgroundStyleIndex, safe);
  }

  Future<void> setAutoLockMinutes(int minutes) async {
    autoLockMinutes.value = minutes;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyAutoLockMinutes, minutes);
  }
}