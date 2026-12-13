import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class PathsService {
  static Future<String> getDatabasePath() async {
    final dir = await getApplicationSupportDirectory();
    return p.join(dir.path, 'vaultek.db');
  }

  static Future<String> getSaltPath() async {
    final dir = await getApplicationSupportDirectory();
    return p.join(dir.path, 'vaultek_salt.bin');
  }

  /// File NON cifrato con metadati del profilo (displayName, avatarPath).
  /// Non contiene alcun segreto: solo dati visivi mostrati su UnlockScreen.
  static Future<String> getProfilePath() async {
    final dir = await getApplicationSupportDirectory();
    return p.join(dir.path, 'profile.json');
  }

  static Future<bool> databaseExists() async {
    final path = await getDatabasePath();
    return File(path).exists();
  }

  static Future<bool> isDatabaseEncrypted() async {
    final path = await getDatabasePath();
    final file = File(path);
    if (!await file.exists()) return true;

    final raf = await file.open();
    try {
      final header = await raf.read(16);
      final headerStr = String.fromCharCodes(header);
      return !headerStr.startsWith('SQLite format 3');
    } finally {
      await raf.close();
    }
  }

  /// Cartella dove vengono salvate le immagini degli elementi.
  static Future<Directory> getImagesDir() async {
    final dir = await getApplicationSupportDirectory();
    final imagesDir = Directory(p.join(dir.path, 'images'));
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    return imagesDir;
  }

  /// Copia un'immagine scelta dall'utente nella cartella dell'app
  /// e restituisce il nuovo percorso assoluto.
  static Future<String> copyImageToVault(String sourcePath) async {
    final imagesDir = await getImagesDir();
    final ext = p.extension(sourcePath);
    final fileName = 'img_${DateTime.now().millisecondsSinceEpoch}$ext';
    final destPath = p.join(imagesDir.path, fileName);
    await File(sourcePath).copy(destPath);
    return destPath;
  }

  /// Elimina TUTTO: DB, salt, profile.json e (opzionalmente) immagini.
  /// Usato dal pulsante "Reset Cassaforte (Debug)".
  static Future<void> deleteAll() async {
    final dbPath = await getDatabasePath();
    final saltPath = await getSaltPath();
    final profilePath = await getProfilePath();

    final dbFile = File(dbPath);
    if (await dbFile.exists()) {
      print('[PathsService] Elimino DB: $dbPath');
      await dbFile.delete();
    }

    final saltFile = File(saltPath);
    if (await saltFile.exists()) {
      print('[PathsService] Elimino salt: $saltPath');
      await saltFile.delete();
    }

    final profileFile = File(profilePath);
    if (await profileFile.exists()) {
      print('[PathsService] Elimino profile: $profilePath');
      await profileFile.delete();
    }
  }
}