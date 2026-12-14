import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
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
  testWidgets('the history shows the entries on this device, unasked', (
    tester,
  ) async {
    final server = FakeMoodServer();
    await pumpApp(tester, server: server);

    expect(find.text('Mood Tracker'), findsOneWidget);
    expect(inSummary('$sampleCount'), findsOneWidget);
    expect(inSummary(sampleAverage), findsOneWidget);
    expect(find.byType(MoodCard), findsNWidgets(sampleCount));
    expect(server.requests, isEmpty); // the list comes from the database
  });

  testWidgets('saving without a score shows an error and saves nothing', (
    tester,
  ) async {
    await pumpApp(tester, location: '/new');

    await tester.tap(saveButton);
    await tester.pump();

    expect(find.text('Choose a score from 1 to 10'), findsOneWidget);

    // Leave without saving: the history is unchanged.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(MoodCard), findsNWidgets(sampleCount));
  });

  testWidgets('a saved entry goes to the top, also without a network', (
    tester,
  ) async {
    final server = FakeMoodServer(offline: true);
    await pumpApp(tester, server: server);

    await tester.tap(newEntryButton);
    await tester.pumpAndSettle();
    await tester.tap(chip(3));
    await tester.enterText(noteField, 'Rainy walk home');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    // Back on the history, with the new entry first.
    expect(find.byType(MoodCard), findsNWidgets(sampleCount + 1));
    expect(
      find.descendant(
        of: find.byType(MoodCard).first,
        matching: find.text('Rainy walk home'),
      ),
      findsOneWidget,
    );
    // The summary counts it: (40 + 3) / 7 = 6.14.
    expect(inSummary('7'), findsOneWidget);
    expect(inSummary('6.1'), findsOneWidget);
    expect(server.requests, isEmpty); // saving needs no server
  });

  testWidgets('a note over the limit shows an error and saves nothing', (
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
