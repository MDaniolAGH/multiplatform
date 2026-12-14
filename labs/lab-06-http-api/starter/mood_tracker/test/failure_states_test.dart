import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/screens/home_screen.dart';
import 'package:mood_tracker/screens/login_screen.dart';
import 'package:mood_tracker/screens/new_entry_screen.dart';
import 'package:mood_tracker/state/mood_entries_notifier.dart';
import 'package:mood_tracker/state/session_notifier.dart';
import 'package:mood_tracker/widgets/load_error_view.dart';
import 'package:mood_tracker/widgets/mood_card.dart';

import 'pump_app.dart';

/// Every scenario here is planned in advance on a FakeMoodServer, so each
/// run gives the same result. None of them talks to the real server.

Finder get tryAgain => find.widgetWithText(FilledButton, 'Try again');
Finder cardWithText(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(MoodCard));

Future<void> logIn(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Email'),
    'someone.else@example.com',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Password'),
    'secret123',
  );
  await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
}

int countOf(FakeMoodServer server, String request) =>
    server.requests.where((sent) => sent == request).length;

void main() {
  group('reading the history', () {
    testWidgets('an empty answer shows "No entries yet", not an error', (
      tester,
    ) async {
      await pumpApp(tester, server: FakeMoodServer(entries: const []));

      expect(
        find.text('No entries yet. Tap New entry to add your first one.'),
        findsOneWidget,
      );
      expect(find.byType(LoadErrorView), findsNothing);
    });

    testWidgets('malformed data is an error, and Try again loads the list', (
      tester,
    ) async {
      final server = FakeMoodServer()..listFailures.add(FakeFailure.malformed);
      await pumpApp(tester, server: server);

      // Not an empty list: the failure is shown, and it was not retried.
      expect(find.byType(MoodCard), findsNothing);
      expect(
        find.text('The server sent data the app does not understand.'),
        findsOneWidget,
      );
      expect(server.requests, ['GET /moods']);

      await tester.tap(tryAgain);
      await tester.pump();
      // While the new request runs, a progress indicator replaces the error.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpAndSettle();

      expect(find.byType(MoodCard), findsNWidgets(sampleCount));
      expect(server.requests, ['GET /moods', 'GET /moods']);
    });

    testWidgets('a server that does not answer times out after 10 seconds', (
      tester,
    ) async {
      final server = FakeMoodServer()..listFailures.add(FakeFailure.noAnswer);
      await pumpApp(tester, server: server, settle: false);

      await tester.pump(const Duration(seconds: 9));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(
        find.text('The server did not answer within 10 seconds.'),
        findsOneWidget,
      );
      // A timeout has already made the user wait: no automatic retry.
      expect(server.requests, ['GET /moods']);
    });

    testWidgets('a 503 is retried by itself, at most twice', (tester) async {
      final server = FakeMoodServer()
        ..listFailures.addAll([
          FakeFailure.unavailable,
          FakeFailure.unavailable,
          FakeFailure.unavailable,
        ]);
      await pumpApp(tester, server: server, settle: false);
      await tester.pump();
      await tester.pump();

      // The first failure: Riverpod waits 1 second before trying again.
      expect(find.text('Loading failed. Trying again…'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1)); // second request fails
      await tester.pump(const Duration(seconds: 2)); // third request fails
      await tester.pump();

      expect(
        find.text('The server had a problem (503). Try again later.'),
        findsOneWidget,
      );
      expect(countOf(server, 'GET /moods'), 3);

      // Try again is the user's decision; the fourth request succeeds.
      await tester.tap(tryAgain);
      await tester.pumpAndSettle();
      expect(find.byType(MoodCard), findsNWidgets(sampleCount));
      expect(countOf(server, 'GET /moods'), 4);
    });

    testWidgets('a failed detail shows why, and Try again loads it', (
      tester,
    ) async {
      final server = FakeMoodServer()
        ..entryFailures.add(FakeFailure.serverError);
      await pumpApp(tester, server: server, location: '/entries/2');

      expect(
        find.text('The server had a problem (500). Try again later.'),
        findsOneWidget,
      );
      await tester.tap(tryAgain);
      await tester.pumpAndSettle();
      expect(find.text('Weekend hike with friends.'), findsOneWidget);
      expect(countOf(server, 'GET /moods/2'), 2);
    });

    testWidgets('Try again gets the automatic retries again', (tester) async {
      final server = FakeMoodServer()
        ..listFailures.addAll(List.filled(3, FakeFailure.unavailable));
      await pumpApp(tester, server: server);
      expect(tryAgain, findsOneWidget); // 3 requests: the load and 2 retries
      expect(countOf(server, 'GET /moods'), 3);

      // Two more 503s: Try again starts a load from scratch, which gets its
      // own two automatic retries, so the third request of it succeeds.
      server.listFailures.addAll(List.filled(2, FakeFailure.unavailable));
      await tester.tap(tryAgain);
      await tester.pumpAndSettle();

      expect(find.byType(MoodCard), findsNWidgets(sampleCount));
      expect(countOf(server, 'GET /moods'), 6);
    });

    testWidgets('a 500 is shown at once, without an automatic retry', (
      tester,
    ) async {
      final server = FakeMoodServer()
        ..listFailures.add(FakeFailure.serverError);
      await pumpApp(tester, server: server);

      expect(
        find.text('The server had a problem (500). Try again later.'),
        findsOneWidget,
      );
      expect(server.requests, ['GET /moods']);
    });
  });

  group('a 401', () {
    testWidgets('returns to the login screen with a message, not retried', (
      tester,
    ) async {
      final server = FakeMoodServer()
        ..listFailures.add(FakeFailure.expiredToken);
      final router = await pumpApp(tester, server: server);

      expect(router.state.uri.toString(), '/login');
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        find.text('Your session has ended. Please log in again.'),
        findsOneWidget,
      );
      // The token is gone, and the request was not sent again.
      expect(containerOf(tester).read(sessionProvider).accessToken, isNull);
      expect(server.requests, ['GET /moods']);

      // Logging in again fetches the list again.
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

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(MoodCard), findsNWidgets(sampleCount));
      expect(server.requests, ['GET /moods', 'POST /auth/login', 'GET /moods']);
    });

    testWidgets('a late 401 for an old token does not end a new login', (
      tester,
    ) async {
      final server = _HoldingServer();
      // A link to a detail with an expired token: the history's request gets
      // 401 at once; the server holds back its answer to the detail's.
      await pumpApp(
        tester,
        server: server,
        token: 'expired-token',
        location: '/entries/2',
      );
      expect(find.byType(LoginScreen), findsOneWidget);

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
      expect(find.byType(HomeScreen), findsOneWidget);

      // Now the old detail request is answered: 401, for the old token.
      server.release();
      await tester.pumpAndSettle();

      expect(countOf(server, 'GET /moods/2'), 1);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(
        containerOf(tester).read(sessionProvider).accessToken,
        FakeMoodServer.accessToken,
      );
    });

    testWidgets('never lets the next login see the previous list', (
      tester,
    ) async {
      // Every answer takes 1 second, so the loading state can be checked.
      final server = FakeMoodServer(delay: const Duration(seconds: 1));
      await pumpApp(tester, server: server);
      expect(find.byType(MoodCard), findsNWidgets(sampleCount));

      // The session ends: opening an entry gets 401.
      server.entryFailures.add(FakeFailure.expiredToken);
      await tester.tap(cardWithText('Weekend hike with friends.'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      // Someone else logs in on the same device, and their first load fails.
      server.listFailures.add(FakeFailure.serverError);
      await logIn(tester);
      await tester.pump(const Duration(seconds: 1)); // the login answer
      await tester.pump(const Duration(milliseconds: 500)); // loading

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(containerOf(tester).read(moodEntriesProvider).hasValue, isFalse);

      await tester.pumpAndSettle(); // the 500
      expect(find.byType(MoodCard), findsNothing);
      expect(
        find.text('The server had a problem (500). Try again later.'),
        findsOneWidget,
      );
      // Not even in the state: the previous session's list is gone.
      expect(containerOf(tester).read(moodEntriesProvider).hasValue, isFalse);
    });

    testWidgets('while saving goes to the login screen', (tester) async {
      final server = FakeMoodServer()
        ..createFailures.add(FakeFailure.expiredToken);
      await pumpApp(tester, location: '/new', server: server);

      await tester.tap(find.widgetWithText(ChoiceChip, '3'));
      await tester.tap(find.widgetWithText(FilledButton, 'Save entry'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(countOf(server, 'POST /moods'), 1); // a write is never repeated
    });
  });

  group('saving', () {
    testWidgets('a failed save keeps the input and is not sent again', (
      tester,
    ) async {
      final server = FakeMoodServer()
        ..createFailures.add(FakeFailure.unavailable);
      await pumpApp(tester, location: '/new', server: server);

      await tester.tap(find.widgetWithText(ChoiceChip, '3'));
      await tester.enterText(find.byType(TextFormField), 'Rainy walk home');
      await tester.tap(find.widgetWithText(FilledButton, 'Save entry'));
      await tester.pumpAndSettle();

      // Still on the form, with the reason and with everything typed.
      expect(find.byType(NewEntryScreen), findsOneWidget);
      expect(
        find.text('The server had a problem (503). Try again later.'),
        findsOneWidget,
      );
      expect(find.text('Rainy walk home'), findsOneWidget);
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, '3'),
      );
      expect(chip.selected, isTrue);
      expect(countOf(server, 'POST /moods'), 1);

      // The user decides to save again; this time the server accepts it.
      await tester.tap(find.widgetWithText(FilledButton, 'Save entry'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(MoodCard), findsNWidgets(sampleCount + 1));
      expect(countOf(server, 'POST /moods'), 2);
    });
  });
}

/// A FakeMoodServer that holds back its answer to GET /moods/2 until
/// [release] is called.
class _HoldingServer extends FakeMoodServer {
  final _held = Completer<void>();

  void release() => _held.complete();

  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.url.path == '/moods/2') await _held.future;
    return super.handle(request);
  }
}
