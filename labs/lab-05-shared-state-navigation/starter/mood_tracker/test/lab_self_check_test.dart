// Self-check for Lab 5. Run it with: flutter test test/lab_self_check_test.dart
//
// Both tests FAIL on the starter code on purpose: the detail screen has no
// "Edit note" button yet. They pass once the edit-note action works as
// ACCEPTANCE.md describes (criteria 1 to 3).
//
// They check the app from the outside. Criterion 5 also asks for your own
// test of the data path through the notifier, with an injected repository;
// test/mood_entries_notifier_test.dart shows how to set one up.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/sample_entries.dart';
import 'package:mood_tracker/models/mood_entry.dart';
import 'package:mood_tracker/state/mood_entries_notifier.dart';
import 'package:mood_tracker/widgets/mood_card.dart';

import 'pump_app.dart';

/// The shared list of entries, read straight from the app's providers.
List<MoodEntry> sharedEntries(WidgetTester tester) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  );
  return container.read(moodEntriesProvider);
}

Future<void> editNote(WidgetTester tester, String newNote) async {
  await tester.tap(find.text('Edit note'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), newNote);
  await tester.tap(find.text('Save note'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an edited note shows in the detail and in the history', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Weekend hike with friends.'));
    await tester.pumpAndSettle();

    await editNote(tester, '  Weekend hike, then pizza.  ');

    // The editor has closed and the detail shows the trimmed note.
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Weekend hike, then pizza.'), findsOneWidget);

    // Only the note changed (criterion 1).
    final edited = findEntry(sharedEntries(tester), 'sample-4')!;
    final original = findEntry(sampleEntries, 'sample-4')!;
    expect(edited.note, 'Weekend hike, then pizza.');
    expect(edited.score, original.score);
    expect(edited.createdAt, original.createdAt);

    // The history shows the same note, with no extra entry (criterion 2).
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length));
    expect(find.text('Weekend hike, then pizza.'), findsOneWidget);
    expect(find.text('Weekend hike with friends.'), findsNothing);
  });

  testWidgets('a note over the limit is rejected and nothing changes', (
    tester,
  ) async {
    await pumpApp(tester, location: '/entries/sample-4');

    await editNote(tester, 'a' * (maxNoteLength + 1));

    expect(
      find.text('Keep the note to $maxNoteLength characters or fewer'),
      findsOneWidget,
    );
    final entries = sharedEntries(tester);
    expect(entries, hasLength(sampleEntries.length));
    expect(findEntry(entries, 'sample-4')!.note, 'Weekend hike with friends.');
  });
}
