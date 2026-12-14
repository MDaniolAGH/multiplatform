import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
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
  testWidgets('tapping an entry opens its detail by the server ID', (
    tester,
  ) async {
    final server = FakeMoodServer();
    final router = await pumpApp(tester, server: server);

    await tester.tap(cardWithText('Weekend hike with friends.'));
    await tester.pumpAndSettle();

    // The server's integer ID 2 is the String '2' in the address.
    expect(router.state.uri.toString(), '/entries/2');
    expect(server.requests, ['GET /moods', 'GET /moods/2']);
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

  testWidgets('an ID that cannot be a server ID is not found, unasked', (
    tester,
  ) async {
    final server = FakeMoodServer();
    // An old Lecture 5 link: not a decimal number.
    await pumpApp(tester, location: '/entries/sample-4', server: server);

    expect(find.byType(NotFoundScreen), findsOneWidget);
    // Only the history underneath was fetched; the detail sent nothing.
    expect(server.requests, ['GET /moods']);

    await tester.tap(find.text('Back to history'));
    await tester.pumpAndSettle();
    expect(find.byType(MoodCard), findsNWidgets(sampleCount));
  });

  testWidgets('an ID the server does not have is not found', (tester) async {
    final server = FakeMoodServer();
    await pumpApp(tester, location: '/entries/99', server: server);

    expect(find.byType(NotFoundScreen), findsOneWidget);
    expect(server.requests, contains('GET /moods/99')); // answered 404
  });

  testWidgets('an unknown address shows the not-found view', (tester) async {
    await pumpApp(tester, location: '/no/such/page');

    expect(find.byType(NotFoundScreen), findsOneWidget);
  });

  testWidgets('a link straight to a detail has the history underneath', (
    tester,
  ) async {
    // Like opening the app from a link: no tap on the history first.
    await pumpApp(tester, location: '/entries/3');

    expect(find.byType(EntryDetailScreen), findsOneWidget);
    expect(find.text('No note'), findsOneWidget);

    await tapBack(tester);
    expect(find.byType(MoodCard), findsNWidgets(sampleCount));
  });

  testWidgets('a new entry gets the server ID, which opens its detail', (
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
    // The fake, like the server, gives the next free integer: 6.
    expect(router.state.uri.toString(), '/entries/6');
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
    await containerOf(tester)
        .read(moodEntriesProvider.notifier)
        .add(2, 'Added while away');
    await tester.pumpAndSettle();

    await tapBack(tester);

    expect(find.byType(MoodCard), findsNWidgets(sampleCount + 1));
    expect(cardWithText('Added while away'), findsOneWidget);
  });

  testWidgets('the list is fetched again when the history is shown again', (
    tester,
  ) async {
    final server = FakeMoodServer();
    final router = await pumpApp(tester, server: server);
    await containerOf(tester)
        .read(moodEntriesProvider.notifier)
        .add(2, 'Still here');
    await tester.pumpAndSettle();

    // The not-found page replaces the whole stack, so nothing on screen
    // watches the entries now. The provider is auto-dispose, so the list is
    // thrown away, and the history fetches it again from the server.
    router.go('/no/such/page');
    await tester.pumpAndSettle();
    expect(find.byType(MoodCard), findsNothing);

    await tester.tap(find.text('Back to history'));
    await tester.pumpAndSettle();
    expect(cardWithText('Still here'), findsOneWidget);
    expect(server.requests.where((request) => request == 'GET /moods'), [
      'GET /moods',
      'GET /moods',
    ]);
  });
}
