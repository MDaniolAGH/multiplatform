import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/screens/home_screen.dart';
import 'package:mood_tracker/screens/login_screen.dart';
import 'package:mood_tracker/state/session_notifier.dart';
import 'package:mood_tracker/widgets/mood_card.dart';

import 'pump_app.dart';

Finder field(String label) => find.widgetWithText(TextFormField, label);

Future<void> fillAndTap(
  WidgetTester tester,
  Map<String, String> fields,
  String button,
) async {
  for (final MapEntry(:key, :value) in fields.entries) {
    await tester.enterText(field(key), value);
  }
  await tester.tap(find.widgetWithText(FilledButton, button));
  await tester.pumpAndSettle();
}

Future<void> openLogin(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Sign in'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('signed out, the history is shown and Sign in is offered', (
    tester,
  ) async {
    final server = FakeMoodServer();
    final router = await pumpApp(tester, server: server, signedIn: false);

    expect(router.state.uri.toString(), '/');
    expect(find.byType(MoodCard), findsNWidgets(sampleCount));
    expect(find.byTooltip('Sign in'), findsOneWidget);
    expect(server.requests, isEmpty);
  });

  testWidgets('logging in keeps the token and the user ID in memory', (
    tester,
  ) async {
    final server = FakeMoodServer();
    final router = await pumpApp(tester, server: server, signedIn: false);
    await openLogin(tester);
    expect(router.state.uri.toString(), '/login');

    await fillAndTap(tester, {
      'Email': 'student@example.com',
      'Password': 'secret123',
    }, 'Log in');

    // Back on the history, which did not need the server.
    expect(router.state.uri.toString(), '/');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byTooltip('Sign in'), findsNothing);
    final session = containerOf(tester).read(sessionProvider);
    expect(session.accessToken, FakeMoodServer.accessToken);
    expect(session.userId, FakeMoodServer.demoUserId);
    expect(server.requests, ['POST /auth/login', 'GET /auth/me']);
  });

  testWidgets('a wrong password is shown as a login error', (tester) async {
    final server = FakeMoodServer(rejectLogins: true);
    await pumpApp(tester, server: server, signedIn: false, location: '/login');

    await fillAndTap(tester, {
      'Email': 'student@example.com',
      'Password': 'wrong-password',
    }, 'Log in');

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Incorrect email or password'), findsOneWidget);
    expect(containerOf(tester).read(sessionProvider).isSignedIn, isFalse);
  });

  testWidgets('creating an account logs in with it', (tester) async {
    final server = FakeMoodServer();
    await pumpApp(tester, server: server, signedIn: false, location: '/login');

    await tester.tap(find.text('No account yet? Create one'));
    await tester.pumpAndSettle();
    await fillAndTap(tester, {
      'Email': 'new.student@example.com',
      'Username': 'newstudent',
      'Password': 'secret123',
    }, 'Create account');

    expect(find.byType(HomeScreen), findsOneWidget);
    // The fake gives the second account the ID 2.
    expect(containerOf(tester).read(sessionProvider).userId, 2);
    expect(server.requests, [
      'POST /auth/register',
      'POST /auth/login',
      'GET /auth/me',
    ]);
  });

  testWidgets('a taken email is shown on the login screen', (tester) async {
    final server = FakeMoodServer(); // the demo user has this email
    await pumpApp(tester, server: server, signedIn: false, location: '/login');

    await tester.tap(find.text('No account yet? Create one'));
    await tester.pumpAndSettle();
    await fillAndTap(tester, {
      'Email': 'student@example.com',
      'Username': 'someone',
      'Password': 'secret123',
    }, 'Create account');

    expect(find.text('Email already registered'), findsOneWidget);
    expect(server.requests, ['POST /auth/register']);
  });

  testWidgets('an unreachable server is reported on the login screen', (
    tester,
  ) async {
    await pumpApp(
      tester,
      server: FakeMoodServer(offline: true),
      signedIn: false,
      location: '/login',
    );

    await fillAndTap(tester, {
      'Email': 'student@example.com',
      'Password': 'secret123',
    }, 'Log in');

    expect(find.textContaining('Cannot reach the server'), findsOneWidget);
  });

  testWidgets('a late 401 for an earlier token does not end a new session', (
    tester,
  ) async {
    await pumpApp(tester); // signed in with the demo user's token
    final session = containerOf(tester).read(sessionProvider.notifier);

    session.expire('an-earlier-token'); // a late answer to an old request
    await tester.pump();

    expect(containerOf(tester).read(sessionProvider).isSignedIn, isTrue);
    session.expire(FakeMoodServer.accessToken); // the current token
    await tester.pump();
    expect(containerOf(tester).read(sessionProvider).isSignedIn, isFalse);
  });

  group('validatePassword for a new account', () {
    test('accepts 72 bytes', () {
      expect(validatePassword('a' * 72, isNew: true), isNull);
    });

    test('rejects 74 bytes, even though they are only 37 letters', () {
      // ą takes 2 bytes in UTF-8.
      expect(validatePassword('ą' * 37, isNew: true), isNotNull);
    });

    test('rejects fewer than 6 characters', () {
      expect(validatePassword('abc', isNew: true), isNotNull);
    });
  });
}
