import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/sample_entries.dart';
import 'package:mood_tracker/models/mood_entry.dart';
import 'package:mood_tracker/widgets/mood_card.dart';
import 'package:mood_tracker/widgets/mood_summary.dart';

import 'pump_app.dart';

Finder chip(int score) => find.widgetWithText(ChoiceChip, '$score');
Finder get noteField => find.byType(TextFormField);
Finder get saveButton => find.widgetWithText(FilledButton, 'Save entry');
Finder get newEntryButton => find.text('New entry');
Finder inSummary(String text) =>
    find.descendant(of: find.byType(MoodSummary), matching: find.text(text));

void main() {
  testWidgets('the history shows the summary and every sample entry', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.text('Mood Tracker'), findsOneWidget);
    expect(inSummary('5'), findsOneWidget);
    expect(inSummary('6.8'), findsOneWidget);
    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length));
  });

  testWidgets('saving without a score shows an error and adds nothing', (
    tester,
  ) async {
    await pumpApp(tester, location: '/new');

    await tester.tap(saveButton);
    await tester.pump();

    expect(find.text('Choose a score from 1 to 10'), findsOneWidget);

    // Leave without saving: the history is unchanged.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length));
  });

  testWidgets('a saved entry goes to the top of the history', (tester) async {
    await pumpApp(tester);

    await tester.tap(newEntryButton);
    await tester.pumpAndSettle();
    await tester.tap(chip(3));
    await tester.enterText(noteField, 'Rainy walk home');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    // Back on the history, with the new entry first.
    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length + 1));
    expect(
      find.descendant(
        of: find.byType(MoodCard).first,
        matching: find.text('Rainy walk home'),
      ),
      findsOneWidget,
    );

    // The summary counts it: (34 + 3) / 6 = 6.17.
    expect(inSummary('6'), findsOneWidget);
    expect(inSummary('6.2'), findsOneWidget);
  });

  testWidgets('a note over the limit shows an error and adds nothing', (
    tester,
  ) async {
    await pumpApp(tester, location: '/new');

    await tester.tap(chip(5));
    await tester.enterText(noteField, 'a' * (maxNoteLength + 1));
    await tester.tap(saveButton);
    await tester.pump();

    expect(
      find.text('Keep the note to $maxNoteLength characters or fewer'),
      findsOneWidget,
    );

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length));
  });

  testWidgets('a note of only spaces is saved as no note', (tester) async {
    await pumpApp(tester, location: '/new');

    await tester.tap(chip(7));
    await tester.enterText(noteField, '   ');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(MoodCard).first,
        matching: find.text('No note'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the history and the form lay out on a narrow phone', (
    tester,
  ) async {
    // A RenderFlex overflow is reported as an error and fails the test.
    await pumpApp(tester, size: const Size(320, 640));
    expect(tester.takeException(), isNull);
    expect(find.byType(MoodCard), findsWidgets);

    await tester.tap(newEntryButton);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(chip(10), findsOneWidget);
  });
}
