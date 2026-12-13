import 'dart:convert';
import 'dart:io';
import 'paths_service.dart';

/// Metadati del profilo utente salvati in `profile.json`.
/// NON contiene segreti: né la Master Password né la chiave derivata.
class Profile {
  final String displayName;
  final String? avatarPath;

  Profile({required this.displayName, this.avatarPath});

  Map<String, dynamic> toJson() => {
        'displayName': displayName,
        'avatarPath': avatarPath,
      };

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        displayName: (j['displayName'] as String?) ?? '',
        avatarPath: j['avatarPath'] as String?,
      );
}

class ProfileService {
  /// Carica il profilo, o null se non esiste / è corrotto.
  static Future<Profile?> load() async {
    final path = await PathsService.getProfilePath();
    final f = File(path);
    if (!await f.exists()) return null;
    try {
      final content = await f.readAsString();
      final json = jsonDecode(content) as Map<String, dynamic>;
      return Profile.fromJson(json);
    } catch (e) {
      print('[ProfileService] Errore lettura profile: $e');
      return null;
    }
  }

  static Future<void> save(Profile profile) async {
    final path = await PathsService.getProfilePath();
    final f = File(path);
    await f.parent.create(recursive: true);
    await f.writeAsString(jsonEncode(profile.toJson()));
    print('[ProfileService] Salvato profile: ${profile.displayName}');
  }

  static Future<void> delete() async {
    final path = await PathsService.getProfilePath();
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
}