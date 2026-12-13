import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/vault_item.dart';
import 'database_service.dart';

class VaultService {
  final Database _db;

  VaultService([Database? db]) : _db = db ?? DatabaseService.current;

  /// Restituisce tutti gli elementi, ordinati per ultima modifica.
  Future<List<VaultItem>> getAll() async {
    final rows = await _db.query(
      'VaultItem',
      orderBy: 'data_modifica DESC',
    );
    return rows.map(VaultItem.fromMap).toList();
  }

  /// Inserisce un nuovo elemento e restituisce l'ID generato.
  Future<int> insert(VaultItem item) async {
    final now = DateTime.now().toIso8601String();
    final map = item.toMap();
    map['data_creazione'] = now;
    map['data_modifica'] = now;
    return await _db.insert('VaultItem', map);
  }

  /// Aggiorna un elemento esistente.
  Future<int> update(VaultItem item) async {
    if (item.id == null) {
      throw ArgumentError('Impossibile aggiornare un elemento senza ID');
    }
    final map = item.toMap();
    map['data_modifica'] = DateTime.now().toIso8601String();
    return await _db.update(
      'VaultItem',
      map,
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  /// Elimina un elemento in base all'ID.
  Future<int> delete(int id) async {
    return await _db.delete(
      'VaultItem',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}