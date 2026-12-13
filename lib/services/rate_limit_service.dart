import 'package:shared_preferences/shared_preferences.dart';

/// Rate-limit persistente degli sblocchi falliti.
///
/// Politica:
/// - fino a 4 fallimenti: nessun cooldown (l'utente sbaglia spesso).
/// - dal 5° in poi: backoff esponenziale 30s, 60s, 120s, 240s, ... fino a 30 min.
/// - 24h senza fallimenti: contatore azzerato automaticamente.
class RateLimitService {
  RateLimitService._();

  static const _keyCount = 'rl_failed_count';
  static const _keyLast = 'rl_last_failed_ms';
  static const _threshold = 5;
  static const _resetAfter = Duration(hours: 24);

  static Future<int> _readCount() async {
    final p = await SharedPreferences.getInstance();
    final last = p.getInt(_keyLast);
    final count = p.getInt(_keyCount) ?? 0;
    if (last == null || count == 0) return 0;
    final elapsed =
        DateTime.now().millisecondsSinceEpoch - last;
    if (elapsed > _resetAfter.inMilliseconds) {
      await reset();
      return 0;
    }
    return count;
  }

  /// Cooldown residuo (0 = nessuna attesa richiesta).
  static Future<Duration> cooldownRemaining() async {
    final p = await SharedPreferences.getInstance();
    final last = p.getInt(_keyLast);
    if (last == null) return Duration.zero;

    final count = await _readCount();
    if (count < _threshold) return Duration.zero;

    final overflow = count - _threshold;
    final seconds = (30 * (1 << overflow)).clamp(30, 1800);
    final elapsed = DateTime.now().millisecondsSinceEpoch - last;
    final remaining = seconds * 1000 - elapsed;
    return remaining > 0 ? Duration(milliseconds: remaining) : Duration.zero;
  }

  static Future<void> recordFailure() async {
    final p = await SharedPreferences.getInstance();
    final count = (p.getInt(_keyCount) ?? 0) + 1;
    await p.setInt(_keyCount, count);
    await p.setInt(
        _keyLast, DateTime.now().millisecondsSinceEpoch);
  }

  static Future<void> recordSuccess() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_keyCount);
    await p.remove(_keyLast);
  }

  static Future<void> reset() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_keyCount);
    await p.remove(_keyLast);
  }
}