// LAB 7 SELF-CHECK. These tests fail on the starter on purpose: the
// pending-work indicator does not exist yet, and criterion 5 also needs the
// supplied defect fixed. Do not change this file; ACCEPTANCE.md says what
// they check. Each failure ends with a sentence that says what is missing.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/api_client.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/local_database.dart';
import 'package:mood_tracker/data/outbox.dart';
import 'package:mood_tracker/data/sqlite_mood_repository.dart';
import 'package:mood_tracker/data/sync_api.dart';
import 'package:mood_tracker/state/mood_entries_notifier.dart';
import 'package:mood_tracker/widgets/mood_card.dart';

import 'pump_app.dart';
import 'sync_test_helpers.dart';
import 'test_database.dart';

const demoUser = FakeMoodServer.demoUserId;

/// The key the indicator's outermost widget must have (ACCEPTANCE.md).
const indicatorKey = Key('pending-work-indicator');

/// The fixtures plus [notes.length] changes waiting in the queue.
Future<LocalDatabase> databaseWithQueue(List<String> notes) async {
  final database = await openTestDatabase(fixtures: true, inMemory: true);
  for (final note in notes) {
    await SqliteMoodRepository(database)
        .add(score: 5, note: note, ownerUserId: demoUser);
  }
  return database;
}

/// Any text that mentions waiting work, wherever it is.
Finder get waiting => find.textContaining('waiting to sync');

/// Checks that the indicator (the widget with [indicatorKey]) shows a text
/// containing [text]. Texts elsewhere, such as in a SnackBar, do not count.
void expectIndicatorShows(String text, {String? why}) {
  expect(
    find.byKey(indicatorKey),
    findsOneWidget,
    reason:
        'No indicator found: give the outermost widget of your pending-work '
        "indicator the key Key('pending-work-indicator') (ACCEPTANCE.md).",
  );
  expect(
    find.descendant(
      of: find.byKey(indicatorKey),
      matching: find.textContaining(text),
    ),
    findsOneWidget,
    reason: 'The indicator should show "$text"${why == null ? '' : ': $why'}.',
  );
}

/// The badge on the history card whose note is [note].
Finder badgeOf(String note, String status) => find.descendant(
  of: find.ancestor(of: find.text(note), matching: find.byType(MoodCard)),
  matching: find.text(status),
);

Future<void> tapRetry(WidgetTester tester) async {
  expect(
    find.text('Retry'),
    findsOneWidget,
    reason:
        'No button labelled Retry: while signed in and something waits, the '
        'indicator offers Retry (ACCEPTANCE.md, criterion 3).',
  );
  await tester.tap(find.text('Retry'));
  await tester.pump();
}

void main() {
  testWidgets('LAB-AC-1: the indicator counts the durable queue', (
    tester,
  ) async {
    final database = await databaseWithQueue(['First', 'Second']);
    await pumpApp(tester, database: database);

    expectIndicatorShows(
      '2 changes waiting to sync',
      why: 'two changes were queued before the app started',
    );

    // A new entry adds an operation to the queue, and the indicator follows.
    await tester.tap(find.text('New entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('6'));
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();
    expectIndicatorShows(
      '3 changes waiting to sync',
      why: 'saving an entry queued a third change; read the queue again',
    );
  });

  testWidgets('LAB-AC-1: nothing waiting, no indicator text', (tester) async {
    await pumpApp(tester); // the fixtures: nothing queued

    expect(
      waiting,
      findsNothing,
      reason: 'Nothing is queued, so nothing should say "waiting to sync".',
    );
  });

  testWidgets('LAB-AC-3: a failure is shown, and Retry sends the same '
      'operation again', (tester) async {
    final server = FakeMoodServer()
      ..syncFailures.add(FakeFailure.noAnswerAfterApply);
    final database = await databaseWithQueue(['Lost answer']);
    final queued = (await Outbox(database).operations()).single;
    await pumpApp(tester, database: database, server: server);

    await tapRetry(tester);
    await tester.pump(const Duration(seconds: 10)); // the time limit
    await tester.pumpAndSettle();

    expectIndicatorShows(
      '1 change waiting to sync',
      why: 'the change failed, but stays in the queue',
    );
    expectIndicatorShows(
      'Last failure: The server did not answer within 10 seconds.',
      why: 'show OutboxSummary.latestFailure after "Last failure: "',
    );
    final failed = (await Outbox(database).operations()).single;
    expect(
      failed.operationId,
      queued.operationId,
      reason: 'A retry must reuse the queued operation, not queue a new one.',
    );

    await tapRetry(tester);
    await tester.pumpAndSettle();

    expect(
      waiting,
      findsNothing,
      reason: 'After a successful Retry nothing waits any more.',
    );
    expect(syncRequestsTo(server), 2);
    // Sent twice, applied once: one entry more than the five fixtures.
    expect(server.entriesOf(demoUser), hasLength(6));
  });

  testWidgets('LAB-AC-3: after a 401 the work waits, and the indicator '
      'says Sign in to sync', (tester) async {
    final server = FakeMoodServer()..syncFailures.add(FakeFailure.expiredToken);
    final database = await databaseWithQueue(['Recorded on the train']);
    await pumpApp(tester, database: database, server: server);

    await tapRetry(tester);
    await tester.pumpAndSettle();

    expectIndicatorShows(
      '1 change waiting to sync',
      why: 'a 401 leaves the change pending',
    );
    expectIndicatorShows(
      'Sign in to sync',
      why:
          'after a 401 nobody is signed in and work waits; the SnackBar '
          'saying so does not count',
    );
    expect(
      find.textContaining('Last failure'),
      findsNothing,
      reason: 'A 401 is not a failure of the change.',
    );
  });

  testWidgets('LAB-AC-4: Retry while a sync runs starts no second run', (
    tester,
  ) async {
    final server = FakeMoodServer()
      ..syncAnswerDelay = const Duration(seconds: 1);
    final database = await databaseWithQueue(['One', 'Two']);
    await pumpApp(tester, database: database, server: server);

    await tapRetry(tester);
    await tester.pump(const Duration(milliseconds: 100));
    if (find.text('Retry').evaluate().isNotEmpty) {
      await tester.tap(find.text('Retry'), warnIfMissed: false);
    }
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(
      syncRequestsTo(server),
      2,
      reason:
          'Each of the two changes must be sent once: Retry must use the '
          'existing worker (syncProvider.notifier.syncNow()), not a new one.',
    );
    expect(waiting, findsNothing);
  });

  testWidgets('LAB-AC-5: an acknowledgement of A leaves the newer edit B '
      'waiting', (tester) async {
    final server = FakeMoodServer();
    final database = await databaseWithQueue(['A']);
    final outbox = Outbox(database);
    final a = (await outbox.nextToSend(demoUser))!;
    await outbox.markSyncing(a, DateTime.utc(2026, 12, 14, 9)); // A is sent
    await pumpApp(tester, database: database, server: server);

    // While A is on its way, the user saves B.
    await containerOf(tester)
        .read(moodEntriesProvider(demoUser).notifier)
        .edit(a.entryId, 6, 'B');
    // The server applies A and acknowledges it.
    final acknowledgement = await SyncApi(
      ApiClient(server.client, baseUrl: 'http://fake'),
    ).send(a, baseRevision: null, accessToken: FakeMoodServer.accessToken);
    await outbox.acknowledge(a, acknowledgement);
    containerOf(tester).invalidate(moodEntriesProvider);
    await tester.pumpAndSettle();

    final queue = await outbox.operations();
    expect(
      [for (final op in queue) op.note],
      ['B'],
      reason:
          "After A's acknowledgement, exactly B's change must still be queued "
          '(Outbox.acknowledge must remove only the operation that was sent).',
    );
    expect(
      badgeOf('B', 'Waiting to sync'),
      findsOneWidget,
      reason:
          "After A's acknowledgement the entry is not synced: the server has "
          'generation A, the device B (Outbox.acknowledge must record the '
          'generation that was sent).',
    );
  });

  testWidgets('LAB-AC-5: the newer edit reaches the server with the next '
      'operation', (tester) async {
    final server = FakeMoodServer()
      ..syncAnswerDelay = const Duration(seconds: 2);
    final database = await databaseWithQueue(['A']);
    final id = (await Outbox(database).operations()).single.entryId;
    await pumpApp(tester, database: database, server: server);

    await tapRetry(tester);
    await tester.pump(const Duration(milliseconds: 500)); // A is on its way
    await containerOf(tester)
        .read(moodEntriesProvider(demoUser).notifier)
        .edit(id, 6, 'B');
    await tester.pump(const Duration(milliseconds: 1600)); // A acknowledged
    await tester.pump();

    expectIndicatorShows(
      '1 change waiting to sync',
      why: "B still waits after A's acknowledgement",
    );
    expect(
      badgeOf('B', 'Synced'),
      findsNothing,
      reason: 'The entry cannot be synced before B is acknowledged.',
    );

    await tester.pump(const Duration(seconds: 3)); // B acknowledged
    await tester.pumpAndSettle();
    expect(waiting, findsNothing);
    final onServer = server
        .entriesOf(demoUser)
        .firstWhere((entry) => entry['client_id'] == id);
    expect(
      (onServer['note'], onServer['revision']),
      ('B', 2),
      reason: 'The server must end with the newer edit B, at revision 2.',
    );
    expect(badgeOf('B', 'Synced'), findsOneWidget);
  });
}
