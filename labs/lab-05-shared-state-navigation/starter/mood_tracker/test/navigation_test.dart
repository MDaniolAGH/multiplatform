import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/sample_entries.dart';
import 'package:mood_tracker/screens/entry_detail_screen.dart';
import 'package:mood_tracker/screens/not_found_screen.dart';
import 'package:mood_tracker/state/mood_entries_notifier.dart';
import 'package:mood_tracker/widgets/mood_card.dart';

import 'pump_app.dart';

Finder cardWithText(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(MoodCard));

Future<void> tapBack(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tapping an entry opens its detail by ID', (tester) async {
    final router = await pumpApp(tester);

    await tester.tap(cardWithText('Weekend hike with friends.'));
    await tester.pumpAndSettle();

    expect(router.state.uri.toString(), '/entries/sample-4');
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
    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length));
  });

  testWidgets('an unknown entry ID shows the not-found view', (tester) async {
    await pumpApp(tester, location: '/entries/no-such-entry');

    expect(find.byType(NotFoundScreen), findsOneWidget);
    expect(find.byType(MoodCard), findsNothing);

    await tester.tap(find.text('Back to history'));
    await tester.pumpAndSettle();
    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length));
  });

  testWidgets('an unknown address shows the not-found view', (tester) async {
    await pumpApp(tester, location: '/no/such/page');

    expect(find.byType(NotFoundScreen), findsOneWidget);
  });

  testWidgets('a link straight to a detail has the history underneath', (
    tester,
  ) async {
    // Like opening the app from a link: no tap on the history first.
    await pumpApp(tester, location: '/entries/sample-3');

    expect(find.byType(EntryDetailScreen), findsOneWidget);
    expect(find.text('No note'), findsOneWidget);

    await tapBack(tester);
    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length));
  });

  testWidgets('a new entry gets an ID that opens its detail', (tester) async {
    final router = await pumpApp(tester);

    await tester.tap(find.text('New entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '3'));
    await tester.enterText(find.byType(TextFormField), 'Rainy walk home');
    await tester.tap(find.widgetWithText(FilledButton, 'Save entry'));
    await tester.pumpAndSettle();

    await tester.tap(cardWithText('Rainy walk home'));
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), '/entries/entry-1');
    expect(find.text('Rainy walk home'), findsOneWidget);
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
    final container = ProviderScope.containerOf(
      tester.element(find.byType(EntryDetailScreen)),
    );
    container.read(moodEntriesProvider.notifier).add(2, 'Added while away');
    await tester.pumpAndSettle();

    await tapBack(tester);

    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length + 1));
    expect(cardWithText('Added while away'), findsOneWidget);
  });

  testWidgets('entries survive while no screen shows them', (tester) async {
    final router = await pumpApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    container.read(moodEntriesProvider.notifier).add(2, 'Still here');
    await tester.pumpAndSettle();

    // The not-found page replaces the whole stack, so nothing on screen
    // watches the entries now. The provider is not disposed automatically,
    // so the list must still be there afterwards.
    router.go('/no/such/page');
    await tester.pumpAndSettle();
    expect(find.byType(MoodCard), findsNothing);

    await tester.tap(find.text('Back to history'));
    await tester.pumpAndSettle();
    expect(cardWithText('Still here'), findsOneWidget);
  });
}
