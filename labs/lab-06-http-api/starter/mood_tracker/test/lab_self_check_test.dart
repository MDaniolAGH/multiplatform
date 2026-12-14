// Self-check for Lab 6. Run it with: flutter test test/lab_self_check_test.dart
//
// These tests FAIL on the starter code on purpose: the history has no
// Refresh action yet. They pass once refreshing works as ACCEPTANCE.md
// describes. Do not change them to make them pass.
//
// They use the lab fixture (lib/data/lab_refresh_fixture.dart): every answer
// takes 2 seconds, and the answers follow a fixed script. They check the app
// from the outside. Criterion 2 also asks for your own test that a second
// tap sends no second request.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/lab_refresh_fixture.dart';
import 'package:mood_tracker/main.dart';
import 'package:mood_tracker/router.dart';
import 'package:mood_tracker/screens/login_screen.dart';
import 'package:mood_tracker/state/api_client_provider.dart';
import 'package:mood_tracker/state/session_notifier.dart';
import 'package:mood_tracker/widgets/mood_card.dart';

/// Starts the app on the fixture, signed in, and waits for the first load.
Future<void> pumpLabApp(WidgetTester tester, LabRefreshFixture fixture) async {
  tester.view.physicalSize = const Size(400, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        httpClientProvider.overrideWithValue(fixture.client),
        sessionProvider.overrideWithBuild(
          (ref, notifier) => const Session.signedIn(FakeMoodServer.accessToken),
        ),
      ],
      child: MoodTrackerApp(router: createRouter()),
    ),
  );
  await tester.pumpAndSettle(); // the first load: 2 seconds
}

Finder get refreshButton => find.byTooltip('Refresh');
Finder get anyProgress =>
    find.byWidgetPredicate((widget) => widget is ProgressIndicator);

/// Taps Refresh and waits until the fixture has answered.
Future<void> refresh(WidgetTester tester) async {
  await tester.tap(refreshButton);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a refresh keeps the list, shows progress, then the new list', (
    tester,
  ) async {
    final fixture = LabRefreshFixture();
    await pumpLabApp(tester, fixture);
    expect(find.byType(MoodCard), findsNWidgets(5));

    await tester.tap(refreshButton);
    await tester.pump(const Duration(seconds: 1)); // half-way

    // Criteria 1 and 3: progress is visible, and so is the old list.
    expect(anyProgress, findsWidgets);
    expect(find.byType(MoodCard), findsNWidgets(5));

    await tester.pumpAndSettle();
    // Criterion 5: the new list replaces the old one.
    expect(find.byType(MoodCard), findsNWidgets(6));
    expect(find.text('Added on another device.'), findsOneWidget);
    expect(fixture.listRequests, 2);
  });

  testWidgets('a failed refresh keeps the list; an empty answer empties it', (
    tester,
  ) async {
    final fixture = LabRefreshFixture();
    await pumpLabApp(tester, fixture);
    await refresh(tester); // six entries
    await refresh(tester); // 500

    // Criterion 4: the six entries are still there, with retry feedback.
    expect(find.byType(MoodCard), findsNWidgets(6));
    expect(find.textContaining('Could not refresh'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    // Criterion 5: an empty answer is a real result, not a failure.
    expect(find.byType(MoodCard), findsNothing);
    expect(
      find.text('No entries yet. Tap New entry to add your first one.'),
      findsOneWidget,
    );
    expect(find.textContaining('Could not refresh'), findsNothing);
    expect(fixture.listRequests, 4);
  });

  testWidgets('a 401 during a refresh leads to the login screen', (
    tester,
  ) async {
    final fixture = LabRefreshFixture(expireOnSecondLoad: true);
    await pumpLabApp(tester, fixture);

    await refresh(tester);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      find.text('Your session has ended. Please log in again.'),
      findsOneWidget,
    );
  });
}
