import 'dart:convert';

import 'package:sqflite/sqflite.dart';

/// DEMO INFRASTRUCTURE for `lib/main_mock.dart` only: keeps the state of the
/// in-process demo server (`FakeMoodServer`) in a SQLite file of its own, so
/// that the "server" still has its entries and stored acknowledgements after
/// the app is restarted, as a real server would.
///
/// The app's own data is in a different file. Nothing here is part of the
/// app's architecture.
class DemoServerStore {
  DemoServerStore._(this._db);

  final Database _db;

  static Future<DemoServerStore> open(
    DatabaseFactory factory,
    String path,
  ) async {
    // One table that never changes, so onCreate is enough here. The app's
    // own database (LocalDatabase) has migrations and uses onUpgrade only.
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) => db.execute(
          'CREATE TABLE server_state ('
          'id INTEGER PRIMARY KEY CHECK (id = 1), json TEXT NOT NULL)',
        ),
      ),
    );
    return DemoServerStore._(db);
  }

  /// The saved state, or `null` when nothing was saved yet.
  Future<Map<String, Object?>?> load() async {
    final rows = await _db.query('server_state', where: 'id = 1');
    if (rows.isEmpty) return null;
    return jsonDecode(rows.single['json']! as String) as Map<String, Object?>;
  }

  Future<void> save(Map<String, Object?> state) => _db.insert('server_state', {
    'id': 1,
    'json': jsonEncode(state),
  }, conflictAlgorithm: ConflictAlgorithm.replace);
}
