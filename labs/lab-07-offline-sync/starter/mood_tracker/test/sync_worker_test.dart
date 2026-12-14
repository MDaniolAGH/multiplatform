import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/local_database.dart';
import 'package:mood_tracker/data/outbox.dart';
import 'package:mood_tracker/data/sqlite_mood_repository.dart';
import 'package:mood_tracker/data/sync_worker.dart';
import 'package:mood_tracker/models/api_exceptions.dart';
import 'package:mood_tracker/models/sync_status.dart';

import 'sync_test_helpers.dart';
import 'test_database.dart';

/// Controlled scenarios of the prepared worker against FakeMoodServer:
/// durable state on the device, and the entries on the (fake) server.
void main() {
  late LocalDatabase database;
  late FakeMoodServer server;
  late SqliteMoodRepository repository;
  late Outbox outbox;
  late SyncWorker worker;
  late List<String> expired;
  const demoUser = FakeMoodServer.demoUserId;

  setUp(() async {
    database = await openTestDatabase();
    server = FakeMoodServer(entries: const []);
    repository = SqliteMoodRepository(database);
    outbox = Outbox(database);
    worker = workerFor(database, server);
    expired = [];
  });

  Future<SyncReport> sync() => syncAsDemoUser(worker, expired: expired);

  Future<SyncStatus> statusOf(String id) async {
    final all = await repository.getAll(signedInUserId: null);
    return all.firstWhere((local) => local.entry.id == id).sync.status;
  }

  test('an entry recorded offline is sent once and becomes synced', () async {
    final local = await repository.add(
      score: 7,
      note: 'Recorded offline',
      ownerUserId: demoUser,
    );

    final report = await sync();

    expect(report.sent, 1);
    final synced = (await repository.getAll(signedInUserId: demoUser)).single;
    expect(synced.sync.status, SyncStatus.synced);
    expect((synced.sync.serverId, synced.sync.revision), (1, 1));
    expect(await outbox.operations(), isEmpty);
    final onServer = server.entriesOf(demoUser).single;
    expect(onServer['client_id'], local.entry.id);
    // The server keeps the moment the user recorded it.
    expect(
      DateTime.parse(onServer['created_at']! as String),
      local.entry.createdAt,
    );
  });

  test('timeout after commit: the resend gets the stored acknowledgement, '
      'and the server keeps one entry', () async {
    server.syncFailures.add(FakeFailure.noAnswerAfterApply);
    final local = await repository.add(score: 7, ownerUserId: demoUser);
    final queued = (await outbox.operations()).single;

    final first = await sync();

    // The server applied it, but the app could not know: no answer in time.
    expect(first.stoppedBy, isA<ApiTimeoutException>());
    expect(server.entriesOf(demoUser), hasLength(1));
    final failed = (await outbox.operations()).single;
    expect(failed.operationId, queued.operationId); // the same ID
    expect((failed.status, failed.attempts), (SyncStatus.failed, 1));
    expect(await statusOf(local.entry.id), SyncStatus.failed);

    final second = await sync();

    expect(second.sent, 1);
    expect(syncRequestsTo(server), 2);
    expect(server.entriesOf(demoUser), hasLength(1)); // not two
    expect(server.acknowledgementCount(demoUser), 1);
    expect(await statusOf(local.entry.id), SyncStatus.synced);
  });

  test('an edit queued before its create was acknowledged is based on the '
      'create\'s revision', () async {
    final local = await repository.add(
      score: 4,
      note: 'First thought',
      ownerUserId: demoUser,
    );
    await repository.update(local.entry.id, score: 6, note: 'Second thought');

    final report = await sync();

    // A wrong base revision would have been a 409 or a 404.
    expect((report.sent, report.conflicts, report.failed), (2, 0, 0));
    final onServer = server.entriesOf(demoUser).single;
    expect((onServer['note'], onServer['revision']), ('Second thought', 2));
  });

  test(
    'a 401 leaves the operation pending, stops, and ends the session',
    () async {
      server.syncFailures.add(FakeFailure.expiredToken);
      final first = await repository.add(score: 3, ownerUserId: demoUser);
      final second = await repository.add(score: 8, ownerUserId: demoUser);

      final report = await sync();

      expect(report.stoppedBy, isA<UnauthorizedException>());
      expect(expired, [FakeMoodServer.accessToken]);
      expect(syncRequestsTo(server), 1); // nothing else sent with that token
      final queue = await outbox.operations();
      expect(
        [for (final op in queue) (op.status, op.attempts)],
        [
          (SyncStatus.pending, 1), // neither failed nor conflict
          (SyncStatus.pending, 0),
        ],
      );
      expect(await statusOf(first.entry.id), SyncStatus.pending);
      expect(await statusOf(second.entry.id), SyncStatus.pending);
    },
  );

  test('a 503 marks the operation failed, keeps its ID, and stops', () async {
    server.syncFailures.add(FakeFailure.unavailable);
    final first = await repository.add(score: 3, ownerUserId: demoUser);
    await repository.add(score: 8, ownerUserId: demoUser);
    final queued = await outbox.operations();

    final report = await sync();

    expect(report.stoppedBy, isA<ServerException>());
    expect(syncRequestsTo(server), 1);
    final failed = (await outbox.operations()).first;
    expect(failed.status, SyncStatus.failed);
    expect(
      failed.lastError,
      'The server had a problem (503). Try again later.',
    );
    final shown = (await repository.getAll(signedInUserId: demoUser))
        .firstWhere((local) => local.entry.id == first.entry.id);
    expect(shown.sync.problem, failed.lastError); // the detail screen shows it

    // Sync now again: both go, the failed one with its original ID.
    expect((await sync()).sent, 2);
    expect(server.acknowledgementCount(demoUser), 2);
    expect(
      server.entriesOf(demoUser).map((entry) => entry['client_id']),
      containsAll([for (final op in queued) op.entryId]),
    );
  });

  test('a refused change (422) is failed with the reason; other entries '
      'still go', () async {
    // A note the server refuses (the form would never allow it).
    final refused = await repository.add(
      score: 5,
      note: 'x' * 2001,
      ownerUserId: demoUser,
    );
    final accepted = await repository.add(score: 6, ownerUserId: demoUser);

    final report = await sync();

    expect((report.sent, report.failed, report.stoppedBy), (1, 1, null));
    expect(await statusOf(refused.entry.id), SyncStatus.failed);
    expect(await statusOf(accepted.entry.id), SyncStatus.synced);
    expect(
      (await outbox.operations()).single.lastError,
      'String should have at most 2000 characters',
    );

    // A known limit: the refused change is sent again by every Sync now,
    // is refused again, and holds the entry's later changes.
    await repository.update(refused.entry.id, score: 6, note: 'Shorter');
    await sync();
    final queue = await outbox.operations();
    expect(
      [for (final op in queue) (op.status, op.attempts)],
      [(SyncStatus.failed, 2), (SyncStatus.pending, 0)],
    );
  });

  test('an error that is not an answer of the server never leaves the '
      'operation syncing', () async {
    final broken = _ThrowingServer();
    final local = await repository.add(score: 7, ownerUserId: demoUser);

    await expectLater(
      syncAsDemoUser(workerFor(database, broken)),
      throwsA(isA<FormatException>()),
    );

    final failed = (await outbox.operations()).single;
    expect(failed.status, SyncStatus.failed);
    expect(failed.lastError, startsWith('Unexpected error'));
    expect(await statusOf(local.entry.id), SyncStatus.failed);
    // The next Sync now sends it, with the same ID.
    expect((await sync()).sent, 1);
  });

  group('a conflict (409)', () {
    late String id;

    setUp(() async {
      final local = await repository.add(
        score: 6,
        note: 'Before',
        ownerUserId: demoUser,
      );
      id = local.entry.id;
      await sync(); // on the server: revision 1
      await server.changeOnAnotherDevice(
        demoUser,
        id,
        score: 9,
        note: 'Changed on another device.',
      );
      // Two edits here, based on revision 1, and another entry.
      await repository.update(id, score: 2, note: 'Edit 1');
      await repository.update(id, score: 3, note: 'Edit 2');
      await repository.add(
        score: 8,
        note: 'Another entry',
        ownerUserId: demoUser,
      );
    });

    test('holds the entry\'s later changes; other entries still go', () async {
      final report = await sync();

      expect((report.sent, report.conflicts), (1, 1));
      final local = (await repository.getAll(signedInUserId: demoUser))
          .firstWhere((local) => local.entry.id == id);
      expect(local.sync.status, SyncStatus.conflict);
      expect(local.entry.note, 'Edit 2'); // the local edit is kept
      expect(local.sync.serverVersion?.note, 'Changed on another device.');
      expect(local.sync.serverVersion?.revision, 2);
      expect(local.sync.serverVersion?.operationId, isNull);
      final queue = await outbox.operations();
      expect(
        [for (final op in queue) (op.note, op.status, op.attempts)],
        [
          ('Edit 1', SyncStatus.conflict, 1),
          ('Edit 2', SyncStatus.pending, 0), // held, never sent
        ],
      );
      // A second Sync now does not send them either.
      await sync();
      expect((await outbox.operations()).last.attempts, 0);
    });

    test(
      'an edit while in conflict keeps the conflict and the review',
      () async {
        await sync();

        await repository.update(id, score: 4, note: 'Edit 3');

        final local = (await repository.getAll(signedInUserId: demoUser))
            .firstWhere((local) => local.entry.id == id);
        expect(local.sync.status, SyncStatus.conflict);
        expect(local.sync.serverVersion?.revision, 2);
      },
    );

    test('Keep mine sends the local version as a new operation', () async {
      await sync();
      final refusedIds = [
        for (final op in await outbox.operations()) op.operationId,
      ];

      await outbox.keepMine(id);

      final replacement = (await outbox.operations()).single;
      expect(refusedIds, isNot(contains(replacement.operationId)));
      expect(
        (replacement.note, replacement.status),
        ('Edit 2', SyncStatus.pending),
      );
      expect((await sync()).sent, 1);
      final onServer = server
          .entriesOf(demoUser)
          .firstWhere((entry) => entry['client_id'] == id);
      expect((onServer['note'], onServer['revision']), ('Edit 2', 3));
      expect(await statusOf(id), SyncStatus.synced);
    });

    test('Use the server\'s takes the server version', () async {
      await sync();

      await outbox.useServerVersion(id);

      expect(await outbox.operations(), isEmpty);
      final local = (await repository.getAll(signedInUserId: demoUser))
          .firstWhere((local) => local.entry.id == id);
      expect(
        (local.entry.score, local.entry.note),
        (9, 'Changed on another device.'),
      );
      expect(local.sync.status, SyncStatus.synced);
      expect(local.sync.revision, 2);
      expect(local.sync.syncedGeneration, local.sync.generation);
    });
  });

  test('two Sync now at once start one run; nothing is sent twice', () async {
    await repository.add(score: 3, ownerUserId: demoUser);
    await repository.add(score: 4, ownerUserId: demoUser);

    final first = sync();
    final second = sync();

    expect(identical(first, second), isTrue);
    expect((await first).sent, 2);
    expect(syncRequestsTo(server), 2);
  });

  test('only the signed-in account\'s operations are sent', () async {
    await repository.add(score: 3, ownerUserId: demoUser);
    await repository.add(score: 4, note: 'Second account', ownerUserId: 2);

    final report = await sync();

    expect(report.sent, 1);
    final waiting = (await outbox.operations()).single;
    expect(
      (waiting.ownerUserId, waiting.status, waiting.attempts),
      (2, SyncStatus.pending, 0),
    );
  });

  test('entries recorded while signed out are never sent', () async {
    await repository.add(score: 3, ownerUserId: null);

    final report = await sync();

    expect(report.sent, 0);
    expect(server.requests, isEmpty);
  });

  test('a restart in the middle of a send: the operation waits again with '
      'the same ID, and the resend is applied once', () async {
    final path = newTestDatabasePath();
    final before = await reopenTestDatabase(path);
    await SqliteMoodRepository(before).add(score: 7, ownerUserId: demoUser);
    final queued = (await Outbox(before).operations()).single;
    // The server applies the operation, but the app is stopped before the
    // answer arrives: here, the database closes under the running worker.
    server.syncFailures.add(FakeFailure.noAnswerAfterApply);
    final run = syncAsDemoUser(workerFor(before, server));
    while (server.acknowledgementCount(demoUser) == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await before.close();
    await expectLater(run, throwsA(anything)); // that process is gone

    final after = await reopenTestDatabase(path); // the app starts again
    expect(
      (await Outbox(after).operations()).single.status,
      SyncStatus.syncing,
    );
    Future<SyncStatus> entryStatus() async =>
        (await SqliteMoodRepository(after).getAll(signedInUserId: demoUser))
            .single
            .sync
            .status;
    expect(await entryStatus(), SyncStatus.syncing);
    expect(await Outbox(after).recoverInterrupted(), 1);
    expect(await entryStatus(), SyncStatus.pending);

    final recovered = (await Outbox(after).operations()).single;
    expect(recovered.operationId, queued.operationId);
    expect(recovered.status, SyncStatus.pending);
    final report = await syncAsDemoUser(workerFor(after, server));
    expect(report.sent, 1);
    expect(server.entriesOf(demoUser), hasLength(1));
    expect(server.acknowledgementCount(demoUser), 1);
  });
}

/// A server whose sync route fails with an error that is not an answer: as a
/// TLS failure or a bug would.
class _ThrowingServer extends FakeMoodServer {
  _ThrowingServer() : super(entries: const []);

  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.url.path.startsWith('/moods/by-client-id/')) {
      throw const FormatException('not an HTTP answer');
    }
    return super.handle(request);
  }
}
