import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/local_database.dart';
import 'package:mood_tracker/data/local_fixtures.dart';
import 'package:mood_tracker/data/sqlite_mood_repository.dart';
import 'package:mood_tracker/models/sync_status.dart';

import 'test_database.dart';

void main() {
  late LocalDatabase database;
  late SqliteMoodRepository repository;
  final recordedAt = DateTime.utc(2026, 12, 14, 7, 45);

  setUp(() async {
    database = await openTestDatabase();
    var next = 0;
    repository = SqliteMoodRepository(
      database,
      newEntryId: () => '00000000-0000-4000-8000-00000000000${++next}',
      clock: () => recordedAt,
    );
  });

  test('signed out, a new entry has no owner and stays local', () async {
    final local = await repository.add(
      score: 7,
      note: 'Recorded on the train',
      ownerUserId: null,
    );

    expect(local.entry.id, '00000000-0000-4000-8000-000000000001');
    expect(local.entry.createdAt, recordedAt);
    expect(local.entry.createdAt.isUtc, isTrue);
    expect(local.ownerUserId, isNull);
    expect(local.sync.status, SyncStatus.localOnly);
    expect((local.sync.generation, local.sync.syncedGeneration), (1, 0));
    expect((local.sync.serverId, local.sync.revision), (null, null));
  });

  test(
    'signed in, a new entry belongs to the account and waits to sync',
    () async {
      final local = await repository.add(score: 7, ownerUserId: 1);

      expect(local.ownerUserId, 1);
      expect(local.sync.status, SyncStatus.pending);
      expect(await database.db.query('outbox'), hasLength(1));
    },
  );

  test('an edit keeps the ID and the time, and is a new generation', () async {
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

    expect((edited.entry.score, edited.entry.note), (6, 'Second thought'));
    expect(edited.entry.id, created.entry.id);
    expect(edited.entry.createdAt, created.entry.createdAt);
    expect(edited.sync.generation, 2);
  });

  test('saving without a change is not a new generation', () async {
    final created = await repository.add(
      score: 4,
      note: 'Same',
      ownerUserId: 1,
    );

    final saved = await repository.update(
      created.entry.id,
      score: 4,
      note: 'Same',
    );

    expect(saved.sync.generation, 1);
  });

  group('which entries are shown', () {
    setUp(() async {
      await seedFixtures(database); // five of user 1, one without an owner
      await repository.add(score: 2, note: 'Another account', ownerUserId: 2);
    });

    Future<List<String?>> notesFor(int? signedInUserId) async => [
      for (final local in await repository.getAll(
        signedInUserId: signedInUserId,
      ))
        local.entry.note,
    ];

    test('signed in: the account and the unassigned entries', () async {
      final notes = await notesFor(1);

      expect(notes, hasLength(6));
      expect(notes, isNot(contains('Another account')));
      expect(notes, contains('Recorded before signing in.'));
    });

    test('another account sees none of them', () async {
      expect(await notesFor(2), [
        'Another account',
        'Recorded before signing in.',
      ]);
    });

    test('signed out: every entry on the device, newest first', () async {
      final all = await repository.getAll(signedInUserId: null);

      expect(all, hasLength(7));
      expect(all.first.entry.note, 'Another account'); // recorded last
      final times = [for (final local in all) local.entry.createdAt];
      expect(times, [...times]..sort((a, b) => b.compareTo(a)));
    });
  });

  test('the fixtures have their documented sync states', () async {
    await seedFixtures(database);
    final all = await repository.getAll(signedInUserId: null);

    final signedOut = all.firstWhere(
      (local) => local.entry.id == recordedSignedOutId,
    );
    expect(signedOut.ownerUserId, isNull);
    expect(signedOut.sync.status, SyncStatus.localOnly);
    final synced = all.where((local) => local.entry.id != recordedSignedOutId);
    expect(synced, hasLength(5));
    for (final local in synced) {
      expect(local.ownerUserId, 1);
      expect(local.sync.status, SyncStatus.synced);
      expect((local.sync.generation, local.sync.syncedGeneration), (1, 1));
      expect(local.sync.revision, 1);
    }
  });
}
