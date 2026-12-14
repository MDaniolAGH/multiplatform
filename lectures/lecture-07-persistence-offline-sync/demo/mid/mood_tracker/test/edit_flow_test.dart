import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/local_fixtures.dart';
import 'package:mood_tracker/screens/entry_detail_screen.dart';
import 'package:mood_tracker/state/mood_entries_notifier.dart';

import 'pump_app.dart';
import 'test_database.dart';

/// The prepared edit flow: change the score and the note from the detail
/// view.
void main() {
  const hikeId = '6b0f4c1e-2d3a-4e5f-8a9b-000000000002';

  testWidgets('the form starts with the entry\'s values and saves both', (
    tester,
  ) async {
    final database = await openTestDatabase(fixtures: true, inMemory: true);
    final router = await pumpApp(
      tester,
      database: database,
      location: '/entries/$hikeId/edit',
    );

    // The current values: score 9 selected, the note in the field.
    final selected = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, '9'),
    );
    expect(selected.selected, isTrue);
    expect(find.text('Weekend hike with friends.'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, '5'));
    await tester.enterText(find.byType(TextFormField), 'The hike was cold.');
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    // Back on the detail, which shows the new values.
    expect(router.state.uri.toString(), '/entries/$hikeId');
    expect(find.byType(EntryDetailScreen), findsOneWidget);
    expect(find.text('The hike was cold.'), findsOneWidget);
    // In the database: the same ID and time, a new generation.
    final row = (await database.db.rawQuery(
      'SELECT e.score, e.note, e.created_at, s.generation '
      'FROM mood_entries e JOIN entry_sync s ON s.entry_id = e.id '
      'WHERE e.id = ?',
      [hikeId],
    )).single;
    expect(
      (row['score'], row['note'], row['generation']),
      (5, 'The hike was cold.', 2),
    );
    expect(
      row['created_at'],
      DateTime.utc(2026, 10, 19, 15, 5).microsecondsSinceEpoch,
    );
  });

  testWidgets('leaving the form without saving changes nothing', (
    tester,
  ) async {
    await pumpApp(tester, location: '/entries/$hikeId/edit');

    await tester.tap(find.widgetWithText(ChoiceChip, '1'));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.byType(EntryDetailScreen), findsOneWidget);
    final local = containerOf(tester)
        .read(moodEntryProvider(hikeId))
        .requireValue!;
    expect((local.entry.score, local.sync.generation), (9, 1));
  });

  testWidgets('an unknown entry cannot be edited', (tester) async {
    await pumpApp(
      tester,
      location: '/entries/11111111-2222-4333-8444-555555555555/edit',
    );

    expect(find.text('There is no entry at this address.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Save changes'), findsNothing);
  });

  testWidgets('signed out, an entry without an owner can be edited', (
    tester,
  ) async {
    await pumpApp(
      tester,
      signedIn: false,
      server: FakeMoodServer(offline: true),
      location: '/entries/$recordedSignedOutId/edit',
    );

    await tester.enterText(find.byType(TextFormField), 'Edited offline.');
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Edited offline.'), findsOneWidget);
  });

  testWidgets('signed out, an entry of an account can be read, not changed', (
    tester,
  ) async {
    await pumpApp(tester, signedIn: false, location: '/entries/$hikeId');

    expect(find.text('Weekend hike with friends.'), findsOneWidget);
    expect(find.byTooltip('Edit'), findsNothing);
    // Not through the notifier either.
    await expectLater(
      containerOf(tester)
          .read(moodEntriesProvider(null).notifier)
          .edit(hikeId, 1, 'No'),
      throwsStateError,
    );
  });

  testWidgets('signed out, the form of an account\'s entry says why it is '
      'not offered', (tester) async {
    await pumpApp(tester, signedIn: false, location: '/entries/$hikeId/edit');

    expect(
      find.text('This entry belongs to an account. Sign in to change it.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Save changes'), findsNothing);
  });
}
