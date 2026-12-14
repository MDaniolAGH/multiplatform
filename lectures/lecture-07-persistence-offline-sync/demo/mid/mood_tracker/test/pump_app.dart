import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/local_database.dart';
import 'package:mood_tracker/main.dart';
import 'package:mood_tracker/router.dart';
import 'package:mood_tracker/state/api_client_provider.dart';
import 'package:mood_tracker/state/database_provider.dart';
import 'package:mood_tracker/state/session_notifier.dart';

import 'test_database.dart';

/// Tall enough that a ListView builds the whole form or every card.
const tallWindow = Size(400, 2400);

/// The number of fixture entries the demo user sees, and their average:
/// the five synced entries and the one recorded while signed out.
const sampleCount = 6;
const sampleAverage = '6.7'; // (8 + 4 + 6 + 9 + 7 + 6) / 6

/// Starts the app at [location] in a window of the given logical [size], and
/// returns its router so that a test can check or change the address.
///
/// The app stores its entries in [database] (a new test database with the
/// fixtures of `lib/data/local_fixtures.dart` when none is given) and talks
/// to [server] (a new FakeMoodServer when none is given) instead of the
/// network. With [signedIn], the session already holds [token] for the user
/// [userId], so nobody has to log in.
///
/// Every call creates a new ProviderScope and a new router, so each test
/// starts from its own data at its own address, whatever earlier tests did.
/// With [settle], it waits until everything has been loaded.
Future<GoRouter> pumpApp(
  WidgetTester tester, {
  String location = '/',
  Size size = tallWindow,
  LocalDatabase? database,
  FakeMoodServer? server,
  bool signedIn = true,
  String token = FakeMoodServer.accessToken,
  int userId = FakeMoodServer.demoUserId,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = createRouter(initialLocation: location);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        localDatabaseProvider.overrideWithValue(
          database ?? await openTestDatabase(fixtures: true, inMemory: true),
        ),
        httpClientProvider.overrideWithValue(
          (server ?? FakeMoodServer()).client,
        ),
        if (signedIn)
          sessionProvider.overrideWithBuild(
            (ref, notifier) => Session.signedIn(token, userId: userId),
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
