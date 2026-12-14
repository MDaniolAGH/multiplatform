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

void main() {
  testWidgets('signed out, every address leads to the login screen', (
    tester,
  ) async {
    final server = FakeMoodServer();
    final router = await pumpApp(
      tester,
      location: '/entries/2',
      server: server,
      signedIn: false,
    );

    expect(router.state.uri.toString(), '/login');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(server.requests, isEmpty); // nothing is fetched without a login
  });

  testWidgets('logging in keeps the token in memory and shows the history', (
    tester,
  ) async {
    final server = FakeMoodServer();
    final router = await pumpApp(tester, server: server, signedIn: false);

    await fillAndTap(tester, {
      'Email': 'student@example.com',
      'Password': 'secret123',
    }, 'Log in');

    expect(router.state.uri.toString(), '/');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(MoodCard), findsNWidgets(sampleCount));
    expect(
      containerOf(tester).read(sessionProvider).accessToken,
      FakeMoodServer.accessToken,
    );
    expect(server.requests, ['POST /auth/login', 'GET /moods']);
  });

  testWidgets('a wrong password is shown as a login error', (tester) async {
    final server = FakeMoodServer(rejectLogins: true);
    await pumpApp(tester, server: server, signedIn: false);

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
    await pumpApp(tester, server: server, signedIn: false);

    await tester.tap(find.text('No account yet? Create one'));
    await tester.pumpAndSettle();
    await fillAndTap(tester, {
      'Email': 'new.student@example.com',
      'Username': 'newstudent',
      'Password': 'secret123',
    }, 'Create account');

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(server.requests, [
      'POST /auth/register',
      'POST /auth/login',
      'GET /moods',
    ]);
  });

  testWidgets('a taken email is shown on the login screen', (tester) async {
    final server = FakeMoodServer()..registeredEmails.add('taken@example.com');
    await pumpApp(tester, server: server, signedIn: false);

    await tester.tap(find.text('No account yet? Create one'));
    await tester.pumpAndSettle();
    await fillAndTap(tester, {
      'Email': 'taken@example.com',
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
    );

    await fillAndTap(tester, {
      'Email': 'student@example.com',
      'Password': 'secret123',
    }, 'Log in');

    expect(find.textContaining('Cannot reach the server'), findsOneWidget);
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
