import 'dart:convert';
import 'dart:io';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'paths_service.dart';

class SecurityService {
  static const int _memory = 100000;
  static const int _iterations = 2;
  static const int _parallelism = 2;
  static const int _hashLength = 32;

  /// Se il DB esiste ma il salt è mancante o corrotto, errore bloccante:
  /// rigenerare la salt renderebbe il DB irrecuperabile.
  static Future<List<int>> getOrCreateSalt() async {
    final saltPath = await PathsService.getSaltPath();
    final file = File(saltPath);

    if (await file.exists()) {
      final salt = await file.readAsBytes();
      if (salt.length != 16) {
        throw StateError(
          'Salt corrotto (${salt.length} byte). Il database non è apribile.',
        );
      }
      return salt;
    }

    final dbExists = await PathsService.databaseExists();
    if (dbExists) {
      throw StateError(
        'Salt mancante ma database esistente: chiave non derivabile. '
        'Il vault non può essere aperto su questo dispositivo.',
      );
    }

    final salt = SecretKeyData.random(length: 16).bytes;
    await file.parent.create(recursive: true);
    await file.writeAsBytes(salt);
    return salt;
  }

  static Future<String> deriveKey(String masterPassword) async {
    final salt = await getOrCreateSalt();
    final algorithm = Argon2id(
      memory: _memory,
      iterations: _iterations,
      parallelism: _parallelism,
      hashLength: _hashLength,
    );

    final secretKey = await algorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(masterPassword)),
      nonce: salt,
    );

    final keyBytes = await secretKey.extractBytes();
    if (kDebugMode) {
      debugPrint('[SecurityService] Chiave derivata.');
    }
    return base64Encode(keyBytes);
  }
}