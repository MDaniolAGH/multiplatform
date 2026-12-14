import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/sqlite_mood_repository.dart';
import 'package:mood_tracker/screens/entry_detail_screen.dart';
import 'package:mood_tracker/widgets/mood_card.dart';

import 'pump_app.dart';
import 'test_database.dart';

Finder inCard(String note, String text) => find.descendant(
  of: find.ancestor(of: find.text(note), matching: find.byType(MoodCard)),
  matching: find.text(text),
);

Future<void> saveNewEntry(WidgetTester tester, String note) async {
  await tester.tap(find.text('New entry'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ChoiceChip, '6'));
  await tester.enterText(find.byType(TextFormField), note);
  await tester.tap(find.widgetWithText(FilledButton, 'Save entry'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the fixtures show their sync status', (tester) async {
    await pumpApp(tester);

    expect(find.text('Synced'), findsNWidgets(5));
    expect(
      inCard('Recorded before signing in.', 'On this device only'),
      findsOneWidget,
    );
  });

  testWidgets('signed in, a saved entry waits to sync; nothing is sent', (
    tester,
  ) async {
    final server = FakeMoodServer();
    await pumpApp(tester, server: server);

    await saveNewEntry(tester, 'Rainy walk home');

    expect(inCard('Rainy walk home', 'Waiting to sync'), findsOneWidget);
    expect(server.requests, isEmpty);
  });

  testWidgets('signed out, a saved entry stays on this device', (tester) async {
    await pumpApp(tester, signedIn: false);

    await saveNewEntry(tester, 'Nobody signed in');

    expect(inCard('Nobody signed in', 'On this device only'), findsOneWidget);
  });

  testWidgets('queued work from an earlier run is shown when the app starts', (
    tester,
  ) async {
    // The database already holds a queued change, as after a restart.
    final database = await openTestDatabase(fixtures: true, inMemory: true);
    await SqliteMoodRepository(database)
        .add(score: 3, note: 'Queued yesterday', ownerUserId: 1);

    await pumpApp(tester, database: database);

    expect(inCard('Queued yesterday', 'Waiting to sync'), findsOneWidget);
  });

  testWidgets('the detail shows the status too', (tester) async {
    await pumpApp(
      tester,
      location: '/entries/6b0f4c1e-2d3a-4e5f-8a9b-000000000002',
    );

    expect(
      find.descendant(
        of: find.byType(EntryDetailScreen),
        matching: find.text('Synced'),
      ),
      findsOneWidget,
    );
  });
}
