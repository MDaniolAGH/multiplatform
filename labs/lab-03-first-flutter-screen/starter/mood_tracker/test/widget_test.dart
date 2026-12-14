import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/sample_entries.dart';
import 'package:mood_tracker/main.dart';
import 'package:mood_tracker/widgets/mood_card.dart';

// Self-check for Lab 3. Run it from the project folder with: flutter test
//
// Both tests fail on the starter code. The first passes once Exercise 2 is
// done (the cards no longer overflow); the second once Exercise 3 is done
// (the screen shows a summary and every entry).

/// Renders the app in a window of the given logical size.
Future<void> pumpAppAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MoodTrackerApp());
}

void main() {
  testWidgets('cards fit on a narrow phone', (tester) async {
    // An overflow is reported as an error, which fails this test.
    await pumpAppAt(tester, const Size(320, 640));

    expect(find.byType(MoodCard), findsWidgets);
  });

  testWidgets('the home screen shows a summary and every entry',
      (tester) async {
    // Tall enough for every card to be built.
    await pumpAppAt(tester, const Size(400, 1600));

    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length));
    expect(find.text('No note'), findsOneWidget);
    expect(find.textContaining('6.8'), findsOneWidget); // average score
  });
}
