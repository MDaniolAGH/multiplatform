import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/sample_entries.dart';
import 'package:mood_tracker/main.dart';
import 'package:mood_tracker/models/mood_entry.dart';
import 'package:mood_tracker/widgets/mood_card.dart';
import 'package:mood_tracker/widgets/mood_summary.dart';

/// Renders the app in a window of the given logical size.
///
/// Each test gets its own ProviderScope, so it starts from the sample
/// entries no matter what earlier tests added.
Future<void> pumpAppAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: MoodTrackerApp()));
}

/// Tall enough that the ListView builds the form and every card.
const tallWindow = Size(400, 2400);

Finder chip(int score) => find.widgetWithText(ChoiceChip, '$score');
Finder get noteField => find.byType(TextFormField);
Finder get saveButton => find.widgetWithText(FilledButton, 'Save entry');
Finder inSummary(String text) =>
    find.descendant(of: find.byType(MoodSummary), matching: find.text(text));

void main() {
  testWidgets('saving without a score shows an error and adds nothing', (
    tester,
  ) async {
    await pumpAppAt(tester, tallWindow);

    await tester.tap(saveButton);
    await tester.pump();

    expect(find.text('Choose a score from 1 to 10'), findsOneWidget);
    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length));
  });

  testWidgets('a valid entry goes to the top and the form clears', (
    tester,
  ) async {
    await pumpAppAt(tester, tallWindow);

    await tester.tap(chip(3));
    await tester.enterText(noteField, 'Rainy walk home');
    await tester.tap(saveButton);
    await tester.pump();

    // The new entry is first in the history.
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

    // The form is ready for the next entry.
    expect(tester.widget<ChoiceChip>(chip(3)).selected, isFalse);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
    expect(find.text('Choose a score from 1 to 10'), findsNothing);
  });

  testWidgets('a note over the limit shows an error and adds nothing', (
    tester,
  ) async {
    await pumpAppAt(tester, tallWindow);

    await tester.tap(chip(5));
    await tester.enterText(noteField, 'a' * (maxNoteLength + 1));
    await tester.tap(saveButton);
    await tester.pump();

    expect(
      find.text('Keep the note to $maxNoteLength characters or fewer'),
      findsOneWidget,
    );
    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length));
  });

  testWidgets('a note of only spaces is saved as no note', (tester) async {
    await pumpAppAt(tester, tallWindow);

    await tester.tap(chip(7));
    await tester.enterText(noteField, '   ');
    await tester.tap(saveButton);
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(MoodCard).first,
        matching: find.text('No note'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the form lays out on a narrow phone without overflowing', (
    tester,
  ) async {
    // A RenderFlex overflow is reported as an error and fails the test.
    await pumpAppAt(tester, const Size(320, 640));

    expect(tester.takeException(), isNull);
    expect(chip(10), findsOneWidget);
  });
}
