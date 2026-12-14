import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/local_database.dart';
import 'package:mood_tracker/data/outbox.dart';
import 'package:mood_tracker/data/sqlite_mood_repository.dart';
import 'package:mood_tracker/models/sync_status.dart';

import 'test_database.dart';

/// A local change and its queued operation are stored in one transaction,
/// and the queue survives a restart.
void main() {
  final uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-');

  test('signed in, the entry and its operation are saved together', () async {
    final database = await openTestDatabase();
    final repository = SqliteMoodRepository(database);

    final local = await repository.add(
      score: 7,
      note: 'Recorded on the train',
      ownerUserId: 1,
    );

    expect(local.sync.status, SyncStatus.pending);
    final operation = (await Outbox(database).operations()).single;
    expect(uuid.hasMatch(operation.operationId), isTrue);
    expect(operation.entryId, local.entry.id);
    expect(operation.ownerUserId, 1);
    expect(operation.generation, 1);
    // A copy of the content at the moment of the change.
    expect((operation.score, operation.note), (7, 'Recorded on the train'));
    expect(operation.createdAt, local.entry.createdAt);
    expect((operation.status, operation.attempts), (SyncStatus.pending, 0));
  });

  test('if queuing fails, the entry is not saved either', () async {
    final database = await openTestDatabase();
    // Every operation gets the same ID, so the second insert breaks the
    // UNIQUE rule of operation_id, inside the transaction of the save.
    final repository = SqliteMoodRepository(
      database,
      outbox: Outbox(
        database,
        newOperationId: () => '6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b',
      ),
    );
    await repository.add(score: 7, ownerUserId: 1);

    await expectLater(
      repository.add(score: 3, note: 'Never half saved', ownerUserId: 1),
      throwsA(anything),
    );

    // All or nothing: no entry, no sync row, no operation of the second save.
    expect(await database.db.query('mood_entries'), hasLength(1));
    expect(await database.db.query('entry_sync'), hasLength(1));
    expect(await database.db.query('outbox'), hasLength(1));
  });

  test('every change is a new operation with its own ID and copy', () async {
    final database = await openTestDatabase();
    final repository = SqliteMoodRepository(database);
    final created = await repository.add(
      score: 4,
      note: 'First thought',
      ownerUserId: 1,
    );

    final edited = await repository.update(
      created.entry.id,
      score: 6,
      note: 'Second thought',
    );

    final queue = await Outbox(database).operations();
    expect(
      [for (final op in queue) (op.generation, op.score, op.note)],
      [(1, 4, 'First thought'), (2, 6, 'Second thought')],
    );
    expect(queue.first.operationId, isNot(queue.last.operationId));
    expect(edited.sync.status, SyncStatus.pending);
  });

  test('signed out, nothing is queued', () async {
    final database = await openTestDatabase();
    final repository = SqliteMoodRepository(database);

    final created = await repository.add(score: 5, ownerUserId: null);
    final edited = await repository.update(created.entry.id, score: 6);

    expect(edited.sync.status, SyncStatus.localOnly);
    expect(await Outbox(database).operations(), isEmpty);
  });

  test('a change of an entry is queued for the entry\'s owner', () async {
    // Recorded while signed in as user 1, and edited later.
    final database = await openTestDatabase();
    final repository = SqliteMoodRepository(database);
    final created = await repository.add(score: 5, ownerUserId: 1);

    await repository.update(created.entry.id, score: 8);

    final queue = await Outbox(database).operations();
    expect([for (final op in queue) op.ownerUserId], [1, 1]);
  });

  test(
    'queued work is still there after a restart, with the same IDs',
    () async {
      final path = newTestDatabasePath();
      final before = await reopenTestDatabase(path);
      final saved = await SqliteMoodRepository(before)
          .add(score: 7, note: 'Recorded offline', ownerUserId: 1);
      final queued = (await Outbox(before).operations()).single;
      await before.close(); // the app is closed

      final LocalDatabase after = await reopenTestDatabase(path);

      final local = (await SqliteMoodRepository(
        after,
      ).getAll(signedInUserId: 1)).single;
      expect(local.entry.id, saved.entry.id);
      expect(local.sync.status, SyncStatus.pending);
      final operation = (await Outbox(after).operations()).single;
      expect(operation.operationId, queued.operationId);
      expect(operation.status, SyncStatus.pending);
    },
  );
}
