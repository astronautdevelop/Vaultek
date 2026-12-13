import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'paths_service.dart';

class DatabaseService {
  static Database? _database;

  /// Riferimento al DB aperto. Va usato solo dopo `getDatabase(...)`.
  /// Solleva se chiamato prima dell'apertura o dopo `closeDatabase()`.
  static Database get current {
    if (_database == null) {
      throw StateError(
        'Database non aperto. Chiama DatabaseService.getDatabase(...) prima.',
      );
    }
    return _database!;
  }

  static Future<Database> getDatabase(String encryptionKey) async {
    if (_database != null) return _database!;

    final path = await PathsService.getDatabasePath();
    if (kDebugMode) {
      debugPrint('[DatabaseService] Apro DB in: $path');
    }

    final factory = databaseFactory;

    _database = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) async {
          final cipherResult = await db.rawQuery('PRAGMA cipher_version;');
          final version = cipherResult.isNotEmpty
              ? cipherResult.first.values.first
              : null;
          if (version == null || version.toString().isEmpty) {
            throw StateError(
              'SQLCipher non è caricato. Il database non sarebbe cifrato.',
            );
          }
          if (kDebugMode) {
            debugPrint('[DatabaseService] SQLCipher $version');
          }

          // Chiave raw 32 byte in hex: niente passphrase KDF.
          final keyBytes = base64Decode(encryptionKey);
          final keyHex = keyBytes
              .map((b) => b.toRadixString(16).padLeft(2, '0'))
              .join();
          await db.rawQuery("PRAGMA key = \"x'$keyHex'\";");
          await db.rawQuery('SELECT count(*) FROM sqlite_master;');
        },
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE VaultItem (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              tipo TEXT NOT NULL,
              titolo TEXT NOT NULL,
              email TEXT,
              username TEXT,
              password TEXT,
              codice TEXT,
              url TEXT,
              immagine_path TEXT,
              data_acquisto TEXT,
              data_scadenza TEXT,
              note_extra TEXT,
              data_creazione TEXT DEFAULT CURRENT_TIMESTAMP,
              data_modifica TEXT DEFAULT CURRENT_TIMESTAMP
            )
          ''');
          await db.execute('''
            CREATE TABLE Settings (
              key TEXT PRIMARY KEY,
              value TEXT
            )
          ''');
        },
      ),
    );

    return _database!;
  }

  static Future<void> closeDatabase() async {
    if (_database == null) return;
    try {
      await _database!.close();
    } finally {
      _database = null;
    }
  }

  /// Forza il flush del WAL su disco: chiamare prima di copiare il file
  /// per un backup, così i dati sono tutti nel `.db` principale.
  static Future<void> checkpoint() async {
    if (_database == null) return;
    await _database!.rawQuery('PRAGMA wal_checkpoint(TRUNCATE);');
  }
}