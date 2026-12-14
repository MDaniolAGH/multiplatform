import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/main.dart';
import 'package:mood_tracker/router.dart';
import 'package:mood_tracker/state/api_client_provider.dart';
import 'package:mood_tracker/state/session_notifier.dart';

/// Tall enough that a ListView builds the whole form or every card.
const tallWindow = Size(400, 2400);

/// The number of entries the fake server starts with, and their average.
final sampleCount = fakeServerEntries.length; // 5
const sampleAverage = '6.8'; // (8 + 4 + 6 + 9 + 7) / 5

/// Starts the app at [location] in a window of the given logical [size], and
/// returns its router so that a test can check or change the address.
///
/// The app talks to [server] (a new FakeMoodServer when none is given)
/// instead of the network. With [signedIn], the session already holds
/// [token], so the login screen is skipped. The fake accepts only its own
/// token; any other one gets 401, like an expired token.
///
/// Every call creates a new ProviderScope and a new router, so each test
/// starts from the same entries at its own address, whatever earlier tests
/// did. With [settle], it waits until every request has been answered.
Future<GoRouter> pumpApp(
  WidgetTester tester, {
  String location = '/',
  Size size = tallWindow,
  FakeMoodServer? server,
  bool signedIn = true,
  String token = FakeMoodServer.accessToken,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = createRouter(initialLocation: location);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        httpClientProvider.overrideWithValue(
          (server ?? FakeMoodServer()).client,
        ),
        if (signedIn)
          sessionProvider.overrideWithBuild(
            (ref, notifier) => Session.signedIn(token),
          ),
      ],
      child: MoodTrackerApp(router: router),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return router;
}

/// The app's ProviderContainer, to read or change providers from a test.
ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
