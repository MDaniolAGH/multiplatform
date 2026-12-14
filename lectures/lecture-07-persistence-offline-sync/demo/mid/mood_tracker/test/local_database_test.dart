import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/local_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_database.dart';

/// The tables, indexes and their SQL, as SQLite stores them.
Future<List<Map<String, Object?>>> schemaOf(
  LocalDatabase database,
) => database.db.rawQuery(
  "SELECT type, name, sql FROM sqlite_master WHERE name NOT LIKE 'sqlite_%' "
  'ORDER BY name',
);

void main() {
  test('a new database gets every step and version 2', () async {
    final database = await openTestDatabase();

    expect(await database.db.getVersion(), LocalDatabase.schemaVersion);
    final names = [for (final row in await schemaOf(database)) row['name']];
    expect(names, ['entry_sync', 'mood_entries', 'outbox', 'outbox_by_entry']);
    final foreignKeys = await database.db.rawQuery('PRAGMA foreign_keys');
    expect(foreignKeys.single.values.single, 1);
  });

  test('a version 1 database is migrated and keeps its rows', () async {
    final path = newTestDatabasePath();
    // An app version with schema version 1 recorded an entry.
    final old = await LocalDatabase.open(testDatabaseFactory, path, version: 1);
    await old.db.insert('mood_entries', {
      'id': '9d2e7c1a-4b3f-4a5e-8c6d-7e8f9a0b1c2d',
      'score': 5,
      'note': 'Written before accounts existed.',
      'created_at': toStoredTime(DateTime.utc(2026, 9, 30, 18)),
    });
    await old.close();

    // The new app version opens the same file.
    final database = await reopenTestDatabase(path);

    expect(await database.db.getVersion(), 2);
    final entries = await database.db.query('mood_entries');
    expect(entries, [
      {
        'id': '9d2e7c1a-4b3f-4a5e-8c6d-7e8f9a0b1c2d',
        'score': 5,
        'note': 'Written before accounts existed.',
        'created_at': toStoredTime(DateTime.utc(2026, 9, 30, 18)),
        'owner_user_id': null, // no account: it stays on this device
      },
    ]);
    expect(await database.db.query('entry_sync'), [
      {
        'entry_id': '9d2e7c1a-4b3f-4a5e-8c6d-7e8f9a0b1c2d',
        'status': 'localOnly',
        'generation': 1,
        'synced_generation': 0,
        'server_id': null,
        'revision': null,
      },
    ]);
    expect(await database.db.query('outbox'), isEmpty);
  });

  test('a new install and an upgrade end with the same schema', () async {
    final fresh = await openTestDatabase();
    final path = newTestDatabasePath();
    final old = await LocalDatabase.open(testDatabaseFactory, path, version: 1);
    await old.close();
    final upgraded = await reopenTestDatabase(path);

    expect(await schemaOf(upgraded), await schemaOf(fresh));
  });

  test('a database written by a newer app version is refused', () async {
    final path = newTestDatabasePath();
    final newer = await LocalDatabase.open(testDatabaseFactory, path);
    await newer.db.setVersion(3); // as a later lecture's app would leave it
    await newer.close();

    await expectLater(
      LocalDatabase.open(testDatabaseFactory, path),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('times are stored as UTC microseconds and read back as UTC', () {
    final local = DateTime(2026, 12, 14, 9, 30, 15, 250, 7);
    final stored = toStoredTime(local);

    expect(fromStoredTime(stored), local.toUtc());
    expect(fromStoredTime(stored).isUtc, isTrue);
  });
}
