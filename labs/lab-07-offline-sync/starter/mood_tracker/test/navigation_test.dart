import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/sqlite_mood_repository.dart';
import 'package:mood_tracker/screens/edit_entry_screen.dart';
import 'package:mood_tracker/screens/entry_detail_screen.dart';
import 'package:mood_tracker/screens/not_found_screen.dart';
import 'package:mood_tracker/state/mood_entries_notifier.dart';
import 'package:mood_tracker/widgets/mood_card.dart';

import 'pump_app.dart';
import 'test_database.dart';

Finder cardWithText(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(MoodCard));

Future<void> tapBack(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
}

/// The fixture entry "Weekend hike with friends." (score 9).
const hikeId = '6b0f4c1e-2d3a-4e5f-8a9b-000000000002';

final uuidPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

void main() {
  testWidgets('tapping an entry opens its detail by the entry\'s UUID', (
    tester,
  ) async {
    final router = await pumpApp(tester);

    await tester.tap(cardWithText('Weekend hike with friends.'));
    await tester.pumpAndSettle();

    expect(router.state.uri.toString(), '/entries/$hikeId');
    expect(find.byType(EntryDetailScreen), findsOneWidget);
    expect(find.text('Weekend hike with friends.'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(EntryDetailScreen),
        matching: find.text('9'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('back from a detail returns to the unchanged history', (
    tester,
  ) async {
    final router = await pumpApp(tester);
    await tester.tap(cardWithText('Weekend hike with friends.'));
    await tester.pumpAndSettle();

    await tapBack(tester);

    expect(router.state.uri.toString(), '/');
    expect(find.byType(MoodCard), findsNWidgets(sampleCount));
  });

  // An old link of Lecture 5 or Lecture 6, and a UUID nobody recorded.
  for (final id in ['sample-4', '2', '11111111-2222-4333-8444-555555555555']) {
    testWidgets('an ID that no entry has is not found: $id', (tester) async {
      await pumpApp(tester, location: '/entries/$id');

      expect(find.byType(NotFoundScreen), findsOneWidget);
      await tester.tap(find.text('Back to history'));
      await tester.pumpAndSettle();
      expect(find.byType(MoodCard), findsNWidgets(sampleCount));
    });
  }

  testWidgets('an unknown address shows the not-found view', (tester) async {
    await pumpApp(tester, location: '/no/such/page');

    expect(find.byType(NotFoundScreen), findsOneWidget);
  });

  testWidgets('a link straight to a detail has the history underneath', (
    tester,
  ) async {
    // Like opening the app from a link: no tap on the history first.
    await pumpApp(
      tester,
      location: '/entries/6b0f4c1e-2d3a-4e5f-8a9b-000000000003',
    );

    expect(find.byType(EntryDetailScreen), findsOneWidget);
    expect(find.text('No note'), findsOneWidget);

    await tapBack(tester);
    expect(find.byType(MoodCard), findsNWidgets(sampleCount));
  });

  testWidgets('a new entry gets a new UUID, which opens its detail', (
    tester,
  ) async {
    final router = await pumpApp(tester);

    await tester.tap(find.text('New entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '3'));
    await tester.enterText(find.byType(TextFormField), 'Rainy walk home');
    await tester.tap(find.widgetWithText(FilledButton, 'Save entry'));
    await tester.pumpAndSettle();

    await tester.tap(cardWithText('Rainy walk home'));
    await tester.pumpAndSettle();
    final id = router.state.pathParameters['id']!;
    expect(uuidPattern.hasMatch(id), isTrue, reason: id);
    expect(find.text('Rainy walk home'), findsOneWidget);
  });

  testWidgets('Edit opens the form; back returns to the detail', (
    tester,
  ) async {
    final router = await pumpApp(tester, location: '/entries/$hikeId');

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();

    expect(router.state.uri.toString(), '/entries/$hikeId/edit');
    expect(find.byType(EditEntryScreen), findsOneWidget);
    await tapBack(tester);
    expect(find.byType(EntryDetailScreen), findsOneWidget);
  });

  testWidgets('the history shows the latest list when it is visible again', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(cardWithText('Weekend hike with friends.'));
    await tester.pumpAndSettle();

    // While the detail route covers the history, Riverpod pauses the
    // history's listener. Change the shared list now, from outside any
    // screen.
    await containerOf(tester)
        .read(moodEntriesProvider(FakeMoodServer.demoUserId).notifier)
        .add(2, 'Added while away');
    await tester.pumpAndSettle();

    await tapBack(tester);

    expect(find.byType(MoodCard), findsNWidgets(sampleCount + 1));
    expect(cardWithText('Added while away'), findsOneWidget);
  });

  testWidgets('the list is read again when the history is shown again', (
    tester,
  ) async {
    final database = await openTestDatabase(fixtures: true, inMemory: true);
    final router = await pumpApp(tester, database: database);

    // The not-found page replaces the whole stack, so nothing on screen
    // watches the list now: it is auto-dispose, so Riverpod throws it away.
    router.go('/no/such/page');
    await tester.pumpAndSettle();
    expect(find.byType(MoodCard), findsNothing);
    // Meanwhile the database changes (as a sync would change it).
    await SqliteMoodRepository(database)
        .add(score: 2, note: 'Saved meanwhile', ownerUserId: 1);

    await tester.tap(find.text('Back to history'));
    await tester.pumpAndSettle();
    expect(cardWithText('Saved meanwhile'), findsOneWidget);
  });
}
