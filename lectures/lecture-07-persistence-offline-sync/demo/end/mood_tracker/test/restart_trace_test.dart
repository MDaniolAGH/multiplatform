import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/sqlite_mood_repository.dart';
import 'package:mood_tracker/models/sync_status.dart';

import 'test_database.dart';

/// A trace of the prepared storage: what is in the database file, and what
/// is still there after the app is closed and started again. Each test
/// closes the database and opens the same file again, as a restart does.
void main() {
  test('an entry recorded signed out is still there after a restart', () async {
    final path = newTestDatabasePath();
    final before = await reopenTestDatabase(path);
    final saved = await SqliteMoodRepository(before)
        .add(score: 7, note: 'Recorded on the train', ownerUserId: null);
    await before.close(); // the app is closed

    final after = await reopenTestDatabase(path); // and started again
    final entries = await SqliteMoodRepository(after)
        .getAll(signedInUserId: null);

    final local = entries.single;
    expect(local.entry.id, saved.entry.id); // the same UUID
    expect(local.entry.note, 'Recorded on the train');
    expect(local.entry.createdAt, saved.entry.createdAt); // still UTC
    expect(local.ownerUserId, isNull);
    expect(local.sync.status, SyncStatus.localOnly);
    expect((local.sync.generation, local.sync.syncedGeneration), (1, 0));
  });

  test(
    'an edit survives a restart as a new generation of the same entry',
    () async {
      final path = newTestDatabasePath();
      final before = await reopenTestDatabase(path);
      final repository = SqliteMoodRepository(before);
      final saved = await repository.add(
        score: 4,
        note: 'First thought',
        ownerUserId: null,
      );
      await repository.update(saved.entry.id, score: 6, note: 'Second thought');
      await before.close();

      final after = await reopenTestDatabase(path);
      final local = (await SqliteMoodRepository(
        after,
      ).getAll(signedInUserId: null)).single;

      expect((local.entry.score, local.entry.note), (6, 'Second thought'));
      expect(local.entry.id, saved.entry.id);
      expect(local.entry.createdAt, saved.entry.createdAt);
      expect(local.sync.generation, 2);
    },
  );

  test(
    'on disk, the content and the sync metadata are separate rows',
    () async {
      final database = await openTestDatabase();
      final saved = await SqliteMoodRepository(database)
          .add(score: 8, note: 'Lab went well', ownerUserId: 1);

      // What the user recorded, and whose it is.
      final content = (await database.db.query('mood_entries')).single;
      expect(content.keys, [
        'id',
        'score',
        'note',
        'created_at',
        'owner_user_id',
      ]);
      expect(
        (content['id'], content['note'], content['owner_user_id']),
        (saved.entry.id, 'Lab went well', 1),
      );
      // What the device knows about the server's copy: nothing yet.
      final sync = (await database.db.query('entry_sync')).single;
      expect(sync.keys, [
        'entry_id',
        'status',
        'generation',
        'synced_generation',
        'server_id',
        'revision',
      ]);
      expect(
        (sync['entry_id'], sync['server_id'], sync['revision']),
        (saved.entry.id, null, null),
      );
    },
  );
}
