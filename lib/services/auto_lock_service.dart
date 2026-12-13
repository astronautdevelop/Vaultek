import 'dart:async';

/// Timer di inattività globale. Viene resettato ad ogni interazione
/// (puntatore/tastiera) dai listener in main.dart.
class AutoLockService {
  AutoLockService._();
  static final AutoLockService instance = AutoLockService._();

  Timer? _timer;
  Duration _timeout = const Duration(minutes: 5);
  void Function()? _onLock;
  bool _started = false;

  bool get isRunning => _started;

  void start({
    required Duration timeout,
    required void Function() onLock,
  }) {
    _timeout = timeout;
    _onLock = onLock;
    _started = true;
    _resetTimer();
  }

  void reset() {
    if (!_started) return;
    _resetTimer();
  }

  void _resetTimer() {
    _timer?.cancel();
    _timer = Timer(_timeout, _fire);
  }

  void _fire() {
    _started = false;
    _timer?.cancel();
    _timer = null;
    _onLock?.call();
  }

  void stop() {
    _started = false;
    _timer?.cancel();
    _timer = null;
  }
}