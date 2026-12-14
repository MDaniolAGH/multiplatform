import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/sqlite_mood_repository.dart';
import 'package:mood_tracker/screens/not_found_screen.dart';
import 'package:mood_tracker/state/mood_entries_notifier.dart';
import 'package:mood_tracker/state/session_notifier.dart';
import 'package:mood_tracker/widgets/mood_card.dart';

import 'pump_app.dart';
import 'test_database.dart';

/// Which entries the app shows, for which account (ARCHITECTURE.md,
/// "Accounts on this device"). Entries of another account are never shown,
/// and a list never carries the previous account's entries.
void main() {
  /// The fixture entries plus one entry of a second account (ID 2).
  Future<String> secondAccountsEntry(SqliteMoodRepository repository) async {
    final local = await repository.add(
      score: 2,
      note: 'Belongs to the second account.',
      ownerUserId: 2,
    );
    return local.entry.id;
  }

  testWidgets('signed in, another account\'s entries are not shown', (
    tester,
  ) async {
    final database = await openTestDatabase(fixtures: true, inMemory: true);
    await secondAccountsEntry(SqliteMoodRepository(database));

    await pumpApp(tester, database: database); // the demo user, ID 1

    expect(find.byType(MoodCard), findsNWidgets(sampleCount));
    expect(find.text('Belongs to the second account.'), findsNothing);
  });

  testWidgets('a link to another account\'s entry is not found', (
    tester,
  ) async {
    final database = await openTestDatabase(fixtures: true, inMemory: true);
    final id = await secondAccountsEntry(SqliteMoodRepository(database));

    await pumpApp(tester, database: database, location: '/entries/$id');

    expect(find.byType(NotFoundScreen), findsOneWidget);
  });

  testWidgets('after another account signs in, no frame shows the previous '
      'account\'s entries', (tester) async {
    final database = await openTestDatabase(fixtures: true, inMemory: true);
    await secondAccountsEntry(SqliteMoodRepository(database));
    final server = FakeMoodServer();
    // The second account exists on the fake: it gets the ID 2.
    await server.client.post(
      Uri.parse('http://fake/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body:
          '{"email": "second@example.com", "username": "second", '
          '"password": "secret123"}',
    );
    await pumpApp(tester, database: database, server: server);
    expect(find.text('Weekend hike with friends.'), findsOneWidget);

    final container = containerOf(tester);
    await container
        .read(sessionProvider.notifier)
        .logIn(email: 'second@example.com', password: 'secret123');
    // The new account's list starts empty, without a value carried over.
    expect(container.read(moodEntriesProvider(2)).hasValue, isFalse);

    // Every frame until the list is loaded: none of the demo user's notes.
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump();
      expect(find.text('Weekend hike with friends.'), findsNothing);
    }
    await tester.pumpAndSettle();
    final notes = [
      for (final card in tester.widgetList<MoodCard>(find.byType(MoodCard)))
        card.entry.note,
    ];
    expect(notes, [
      'Belongs to the second account.',
      'Recorded before signing in.', // unassigned: on this device
    ]);
  });

  testWidgets('signed out, every entry on the device is readable (the '
      'Lecture 7 simplification, replaced in Lecture 10)', (tester) async {
    final database = await openTestDatabase(fixtures: true, inMemory: true);
    await secondAccountsEntry(SqliteMoodRepository(database));

    await pumpApp(tester, database: database, signedIn: false);

    expect(find.byType(MoodCard), findsNWidgets(sampleCount + 1));
  });

  testWidgets('signing in again reads the account\'s list again', (
    tester,
  ) async {
    final database = await openTestDatabase(fixtures: true, inMemory: true);
    await pumpApp(tester, database: database);
    final container = containerOf(tester);

    // The session ends (a 401): the screens switch to the device's list.
    container.read(sessionProvider.notifier).expire(FakeMoodServer.accessToken);
    await tester.pumpAndSettle();
    // Signed out, an entry is recorded; it belongs to no account.
    await SqliteMoodRepository(database)
        .add(score: 4, note: 'While signed out', ownerUserId: null);
    // The same account signs in again: its list is read again, not reused.
    await container
        .read(sessionProvider.notifier)
        .logIn(email: 'student@example.com', password: 'secret123');
    await tester.pumpAndSettle();

    expect(find.text('While signed out'), findsOneWidget);
  });
}
