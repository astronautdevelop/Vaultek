import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';
import '../screens/unlock_screen.dart';
import 'auto_lock_service.dart';
import 'database_service.dart';

/// Servizio singleton per il System Tray di Windows (Fase 3).
///
/// Responsabilità:
/// - Mostrare l'icona in area di notifica con tooltip.
/// - Menu contestuale (tasto destro): Apri Vaultek / Blocca / Esci.
/// - Click sinistro sull'icona: riporta in primo piano la finestra.
class TrayService with TrayListener {
  TrayService._();
  static final TrayService instance = TrayService._();

  GlobalKey<NavigatorState>? _navigatorKey;
  bool _initialized = false;

  Future<void> init({required GlobalKey<NavigatorState> navigatorKey}) async {
    if (!Platform.isWindows || _initialized) return;
    _navigatorKey = navigatorKey;

    try {
      trayManager.addListener(this);

      await trayManager.setIcon('assets/icons/logo_tray.ico');
      await trayManager.setToolTip('Vaultek - Archivio Sicuro');

      final menu = Menu(
        items: [
          MenuItem(key: 'open', label: 'Apri Vaultek'),
          MenuItem(key: 'lock', label: 'Blocca'),
          MenuItem.separator(),
          MenuItem(key: 'exit', label: 'Esci'),
        ],
      );
      await trayManager.setContextMenu(menu);

      _initialized = true;
      if (kDebugMode) {
        debugPrint('[TrayService] Inizializzato');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TrayService] Errore init: $e');
      }
    }
  }

  // --- Eventi TrayListener ---

  @override
  void onTrayIconMouseDown() async {
    await _showWindow();
  }

  @override
  void onTrayIconRightMouseDown() async {
    await trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) async {
    switch (menuItem.key) {
      case 'open':
        await _showWindow();
        break;
      case 'lock':
        await _lock();
        break;
      case 'exit':
        await _exit();
        break;
    }
  }

  // --- Azioni ---

  Future<void> _showWindow() async {
    final visible = await windowManager.isVisible();
    if (!visible) {
      await windowManager.show();
    }
    await windowManager.focus();
  }

  /// Blocca il vault: ferma l'auto-lock, chiude il DB,
  /// torna a UnlockScreen, riporta la finestra in primo piano.
  Future<void> _lock() async {
    AutoLockService.instance.stop();

    try {
      await DatabaseService.closeDatabase();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TrayService] Errore chiusura DB: $e');
      }
    }

    final nav = _navigatorKey?.currentState;
    if (nav != null) {
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const UnlockScreen()),
        (route) => false,
      );
    }

    await _showWindow();
  }

  /// Esce dall'app: chiude il DB per pulizia, poi distrugge la finestra.
  Future<void> _exit() async {
    AutoLockService.instance.stop();

    try {
      await DatabaseService.closeDatabase();
    } catch (_) {}

    await windowManager.setPreventClose(false);
    await windowManager.destroy();
  }

  Future<void> dispose() async {
    if (!Platform.isWindows || !_initialized) return;
    trayManager.removeListener(this);
    _initialized = false;
    if (kDebugMode) {
      debugPrint('[TrayService] Dispose');
    }
  }
}