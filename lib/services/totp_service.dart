import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:otp/otp.dart';

class TotpService {
  static const _storage = FlutterSecureStorage();
  static const _keySecret = 'totp_secret';
  static const _keyEnabled = 'totp_enabled';
  static const _keyRecoveryCodes = 'recovery_codes_hashed';

  static String generateSecret() {
    final random = Random.secure();
    final bytes = List<int>.generate(20, (_) => random.nextInt(256));
    return _base32Encode(bytes);
  }

  static String _base32Encode(List<int> bytes) {
    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
    final buffer = StringBuffer();
    int bits = 0;
    int value = 0;
    for (final b in bytes) {
      value = (value << 8) | b;
      bits += 8;
      while (bits >= 5) {
        final index = (value >> (bits - 5)) & 0x1F;
        buffer.write(alphabet[index]);
        bits -= 5;
      }
    }
    if (bits > 0) {
      final index = (value << (5 - bits)) & 0x1F;
      buffer.write(alphabet[index]);
    }
    return buffer.toString();
  }

  static String buildOtpAuthUri({
    required String secret,
    required String accountName,
    String issuer = 'Vaultek',
  }) {
    final encodedIssuer = Uri.encodeComponent(issuer);
    final encodedAccount = Uri.encodeComponent(accountName);
    return 'otpauth://totp/$encodedIssuer:$encodedAccount?secret=$secret&issuer=$encodedIssuer&algorithm=SHA1&digits=6&period=30';
  }

  static bool _safeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    if (aBytes.length != bBytes.length) return false;
    int diff = 0;
    for (int i = 0; i < aBytes.length; i++) {
      diff |= aBytes[i] ^ bBytes[i];
    }
    return diff == 0;
  }

  static bool verifyCode(String secret, String code) {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (int offset = -1; offset <= 1; offset++) {
      final time = now + (offset * 30000);
      final generated = OTP.generateTOTPCodeString(
        secret,
        time,
        length: 6,
        interval: 30,
        algorithm: Algorithm.SHA1,
        isGoogle: true,
      );
      if (_safeEquals(generated, code)) return true;
    }
    return false;
  }

  static List<String> generateRecoveryCodes() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    return List.generate(8, (_) {
      return List.generate(10, (_) => chars[random.nextInt(chars.length)])
          .join();
    });
  }

  static String _hash(String input) =>
      sha256.convert(utf8.encode(input)).toString();

  static Future<void> enableTotp({
    required String secret,
    required List<String> recoveryCodes,
  }) async {
    await _storage.write(key: _keySecret, value: secret);
    await _storage.write(key: _keyEnabled, value: 'true');
    final hashed = recoveryCodes.map(_hash).toList();
    await _storage.write(key: _keyRecoveryCodes, value: jsonEncode(hashed));
  }

  static Future<void> disableTotp() async {
    await _storage.delete(key: _keySecret);
    await _storage.delete(key: _keyEnabled);
    await _storage.delete(key: _keyRecoveryCodes);
  }

  static Future<bool> isTotpEnabled() async {
    final val = await _storage.read(key: _keyEnabled);
    return val == 'true';
  }

  static Future<String?> getSecret() async {
    return _storage.read(key: _keySecret);
  }

  /// Rigenera 8 nuovi codici di recupero, invalidando i precedenti.
  /// Restituisce i codici in chiaro (da mostrare all'utente UNA sola volta).
  static Future<List<String>> regenerateRecoveryCodes() async {
    final codes = generateRecoveryCodes();
    final hashed = codes.map(_hash).toList();
    await _storage.write(key: _keyRecoveryCodes, value: jsonEncode(hashed));
    return codes;
  }

  /// Verifica + consuma atomicamente un codice di recupero.
  static Future<bool> verifyRecoveryCode(String code) async {
    final raw = await _storage.read(key: _keyRecoveryCodes);
    if (raw == null) return false;
    final List<String> hashed = List<String>.from(jsonDecode(raw));
    final candidate = _hash(code);

    int matchedIndex = -1;
    for (int i = 0; i < hashed.length; i++) {
      if (_safeEquals(hashed[i], candidate)) matchedIndex = i;
    }
    if (matchedIndex == -1) return false;

    hashed.removeAt(matchedIndex);
    await _storage.write(
        key: _keyRecoveryCodes, value: jsonEncode(hashed));
    return true;
  }
}