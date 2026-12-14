import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/state/session_notifier.dart';
import 'package:mood_tracker/widgets/mood_card.dart';

import 'pump_app.dart';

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

Future<void> tapSyncNow(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Sync now'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Sync now sends the waiting entry, which becomes synced', (
    tester,
  ) async {
    final server = FakeMoodServer();
    await pumpApp(tester, server: server);
    await saveNewEntry(tester, 'Rainy walk home');
    expect(inCard('Rainy walk home', 'Waiting to sync'), findsOneWidget);

    await tapSyncNow(tester);

    expect(inCard('Rainy walk home', 'Synced'), findsOneWidget);
    expect(find.text('Sent 1 change to the server.'), findsOneWidget);
    expect(server.entriesOf(FakeMoodServer.demoUserId), hasLength(6));
  });

  testWidgets('signed out, Sync now is not offered; Sign in is', (
    tester,
  ) async {
    await pumpApp(tester, signedIn: false);

    expect(find.byTooltip('Sync now'), findsNothing);
    expect(find.byTooltip('Sign in'), findsOneWidget);
  });

  testWidgets('the button is disabled while a sync runs', (tester) async {
    final server = FakeMoodServer()
      ..syncAnswerDelay = const Duration(seconds: 2);
    await pumpApp(tester, server: server);
    await saveNewEntry(tester, 'Slow network');

    await tester.tap(find.byTooltip('Sync now'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final button = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Sync now'),
        matching: find.byType(IconButton),
      ),
    );
    expect(button.onPressed, isNull);
    expect(inCard('Slow network', 'Syncing…'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2)); // the server answers
    await tester.pumpAndSettle();
    expect(inCard('Slow network', 'Synced'), findsOneWidget);
  });

  testWidgets('a 401 keeps the entry waiting, keeps the history, and offers '
      'sign-in', (tester) async {
    final server = FakeMoodServer()..syncFailures.add(FakeFailure.expiredToken);
    await pumpApp(tester, server: server);
    await saveNewEntry(tester, 'Recorded on the train');

    await tapSyncNow(tester);

    expect(
      find.text(
        'Your session has ended. Sign in to sync; '
        'your changes stay on this device.',
      ),
      findsOneWidget,
    );
    expect(containerOf(tester).read(sessionProvider).isSignedIn, isFalse);
    expect(find.byTooltip('Sign in'), findsOneWidget);
    expect(inCard('Recorded on the train', 'Waiting to sync'), findsOneWidget);
    expect(find.byType(MoodCard), findsNWidgets(sampleCount + 1));

    // Signing in again and syncing sends it, once.
    await tester.tap(find.byTooltip('Sign in'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'student@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'secret123',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();
    await tapSyncNow(tester);
    expect(inCard('Recorded on the train', 'Synced'), findsOneWidget);
    expect(server.entriesOf(FakeMoodServer.demoUserId), hasLength(6));
  });

  testWidgets('a timeout says so and keeps the change for the next sync', (
    tester,
  ) async {
    final server = FakeMoodServer()
      ..syncFailures.add(FakeFailure.noAnswerAfterApply);
    await pumpApp(tester, server: server);
    await saveNewEntry(tester, 'Lost answer');

    await tester.tap(find.byTooltip('Sync now'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 10)); // the time limit
    await tester.pumpAndSettle();

    expect(inCard('Lost answer', 'Sync failed'), findsOneWidget);
    expect(
      find.textContaining(
        'Sync stopped: The server did not answer within 10 seconds.',
      ),
      findsOneWidget,
    );

    await tapSyncNow(tester);
    expect(inCard('Lost answer', 'Synced'), findsOneWidget);
    // Applied once, although it was sent twice.
    expect(server.entriesOf(FakeMoodServer.demoUserId), hasLength(6));
  });

  testWidgets('a conflict is shown for review, and Keep mine sends the '
      'local version', (tester) async {
    final server = FakeMoodServer();
    await server.playScenario('conflict');
    const id = FakeMoodServer.conflictEntryId; // the newest synced fixture
    await pumpApp(tester, server: server, location: '/entries/$id/edit');
    await tester.enterText(find.byType(TextFormField), 'My own words.');
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tapSyncNow(tester);

    expect(inCard('My own words.', 'Needs review'), findsOneWidget);
    await tester.tap(find.text('My own words.'));
    await tester.pumpAndSettle();
    expect(
      find.text('This entry was changed on another device.'),
      findsOneWidget,
    );
    expect(find.text('Score 3 · Changed on another device.'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Keep mine'));
    await tester.pumpAndSettle();
    expect(find.text('Waiting to sync'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapSyncNow(tester);

    expect(inCard('My own words.', 'Synced'), findsOneWidget);
    final onServer = server
        .entriesOf(FakeMoodServer.demoUserId)
        .firstWhere((entry) => entry['client_id'] == id);
    expect((onServer['note'], onServer['revision']), ('My own words.', 3));
  });
}
