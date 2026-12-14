import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/local_database.dart';
import 'package:mood_tracker/data/outbox.dart';
import 'package:mood_tracker/data/sqlite_mood_repository.dart';
import 'package:mood_tracker/models/server_entry.dart';
import 'package:mood_tracker/models/sync_status.dart';

import 'sync_test_helpers.dart';
import 'test_database.dart';

/// The acknowledgement generation guard (LO-4): an acknowledgement clears
/// only the version that was sent. An edit made while it was on its way
/// stays queued, and reaches the server with the next operation.
void main() {
  late LocalDatabase database;
  late SqliteMoodRepository repository;
  late Outbox outbox;

  setUp(() async {
    database = await openTestDatabase();
    repository = SqliteMoodRepository(database);
    outbox = Outbox(database);
  });

  /// The acknowledgement the server would send for [operation].
  ServerEntry acknowledgementOf(
    OutboxOperation operation, {
    int revision = 1,
  }) => ServerEntry(
    id: 1,
    clientId: operation.entryId,
    revision: revision,
    operationId: operation.operationId,
    score: operation.score,
    note: operation.note,
    createdAt: operation.createdAt,
  );

  test('acknowledging A leaves a newer edit B pending', () async {
    final created = await repository.add(score: 4, note: 'A', ownerUserId: 1);
    final a = (await outbox.nextToSend(1))!;
    await outbox.markSyncing(a, DateTime.utc(2026, 12, 14, 9));
    // While A is on its way, the user saves generation 2 (B).
    await repository.update(created.entry.id, score: 6, note: 'B');

    await outbox.acknowledge(a, acknowledgementOf(a));

    final queue = await outbox.operations();
    expect(
      [for (final op in queue) (op.generation, op.note, op.status)],
      [(2, 'B', SyncStatus.pending)],
    );
    final local = (await repository.getAll(signedInUserId: 1)).single;
    expect(local.sync.status, SyncStatus.pending);
    expect((local.sync.generation, local.sync.syncedGeneration), (2, 1));
    // What the server acknowledged is remembered: B is based on revision 1.
    expect((local.sync.serverId, local.sync.revision), (1, 1));
  });

  test('acknowledging the newest generation makes the entry synced', () async {
    await repository.add(score: 4, note: 'A', ownerUserId: 1);
    final a = (await outbox.nextToSend(1))!;
    await outbox.markSyncing(a, DateTime.utc(2026, 12, 14, 9));

    await outbox.acknowledge(a, acknowledgementOf(a));

    expect(await outbox.operations(), isEmpty);
    final local = (await repository.getAll(signedInUserId: 1)).single;
    expect(local.sync.status, SyncStatus.synced);
    expect((local.sync.generation, local.sync.syncedGeneration), (1, 1));
  });

  test(
    'an edit during a send reaches the server with the next operation',
    () async {
      final server = HoldingServer();
      // Time enough to edit while the server holds the request.
      final worker = workerFor(
        database,
        server,
        timeout: const Duration(seconds: 5),
      );
      final created = await repository.add(score: 4, note: 'A', ownerUserId: 1);

      final run = syncAsDemoUser(worker);
      await server.arrived; // A is on its way, and the server holds it
      await repository.update(created.entry.id, score: 6, note: 'B');
      server.release(); // A is applied and acknowledged
      // B follows in the same run, if it is still queued: let it through.
      await Future.any([server.arrived, run]);
      if (server.isHolding) server.release();
      final report = await run;

      expect(report.sent, 2);
      // The server: one entry, B's content, revision 2.
      final onServer = server.entriesOf(FakeMoodServer.demoUserId).single;
      expect((onServer['note'], onServer['revision']), ('B', 2));
      // The device: synced at generation 2, nothing left in the queue.
      final local = (await repository.getAll(signedInUserId: 1)).single;
      expect(local.sync.status, SyncStatus.synced);
      expect((local.sync.generation, local.sync.syncedGeneration), (2, 2));
      expect(await outbox.operations(), isEmpty);
    },
  );
}
