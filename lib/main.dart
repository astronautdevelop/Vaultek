import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:window_manager/window_manager.dart';
import 'screens/splash_screen.dart';
import 'services/auto_lock_service.dart';
import 'services/settings_service.dart';
import 'services/tray_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SettingsService.instance.load();

  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  if (Platform.isWindows) {
    await windowManager.ensureInitialized();

    const windowOptions = WindowOptions(
      size: Size(1100, 720),
      minimumSize: Size(500, 720),
      center: true,
      title: 'Vaultek',
      backgroundColor: Color(0xFF1E1E2C),
      titleBarStyle: TitleBarStyle.normal,
    );

    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });

    await windowManager.setPreventClose(true);
  }

  runApp(const VaultekApp());
}

class VaultekApp extends StatefulWidget {
  const VaultekApp({super.key});

  @override
  State<VaultekApp> createState() => _VaultekAppState();
}

class _VaultekAppState extends State<VaultekApp> with WindowListener {
  @override
  void initState() {
    super.initState();

    // Reset del timer di inattività su qualsiasi tasto.
    ServicesBinding.instance.keyboard.addHandler(_onKeyEvent);

    if (Platform.isWindows) {
      windowManager.addListener(this);
      _initTray();
    }
  }

  bool _onKeyEvent(KeyEvent event) {
    AutoLockService.instance.reset();
    return false; // non consumare l'evento
  }

  Future<void> _initTray() async {
    await TrayService.instance.init(navigatorKey: navigatorKey);
  }

  @override
  void dispose() {
    ServicesBinding.instance.keyboard.removeHandler(_onKeyEvent);
    if (Platform.isWindows) {
      windowManager.removeListener(this);
      TrayService.instance.dispose();
    }
    super.dispose();
  }

  @override
  void onWindowClose() async {
    await windowManager.hide();
  }

  ThemeData _buildDarkTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      primarySwatch: Colors.blueGrey,
      fontFamily: 'Segoe UI',
      scaffoldBackgroundColor: const Color(0xFF1E1E2C),
      colorScheme: const ColorScheme.dark(
        primary: Colors.white,
        secondary: Color(0xFFC9D9FF),
        surface: Color(0xFF2D2D44),
        onSurface: Colors.white,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0xFF2D2D44),
      ),
    );
  }

  ThemeData _buildLightTheme() {
    return ThemeData(
      brightness: Brightness.light,
      primarySwatch: Colors.blueGrey,
      fontFamily: 'Segoe UI',
      scaffoldBackgroundColor: const Color(0xFFF2F5FA),
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF1E1E2C),
        secondary: Color(0xFF3A5A8C),
        surface: Colors.white,
        onSurface: Color(0xFF1E1E2C),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Colors.white,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => AutoLockService.instance.reset(),
      onPointerMove: (_) => AutoLockService.instance.reset(),
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: SettingsService.instance.themeMode,
        builder: (context, mode, _) {
          return MaterialApp(
            navigatorKey: navigatorKey,
            title: 'Vaultek',
            debugShowCheckedModeBanner: false,
            themeMode: mode,
            theme: _buildLightTheme(),
            darkTheme: _buildDarkTheme(),
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}