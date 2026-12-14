import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/outbox.dart';
import 'package:mood_tracker/data/sqlite_mood_repository.dart';

import 'sync_test_helpers.dart';
import 'test_database.dart';

/// LAB 7, SUPPLIED: the summary query of the queue.
void main() {
  test(
    'counts every unacknowledged operation and the latest failure',
    () async {
      final database = await openTestDatabase();
      final repository = SqliteMoodRepository(database);
      final outbox = Outbox(database);
      expect((await outbox.summary()).waiting, 0);

      await repository.add(score: 3, ownerUserId: 1);
      await repository.add(score: 4, ownerUserId: 1);
      await repository.add(score: 5, ownerUserId: 2); // another account's
      await repository.add(score: 6, ownerUserId: null); // never queued
      final server = FakeMoodServer(entries: const [])
        ..syncFailures.add(FakeFailure.unavailable);
      await syncAsDemoUser(workerFor(database, server));

      final summary = await outbox.summary();
      expect((summary.waiting, summary.failed, summary.conflicts), (3, 1, 0));
      expect(
        summary.latestFailure,
        'The server had a problem (503). Try again later.',
      );
      expect(summary.latestFailureAt?.isUtc, isTrue);
    },
  );
}
