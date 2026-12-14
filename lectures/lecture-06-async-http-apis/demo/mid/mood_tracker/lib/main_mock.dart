import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'data/fake_mood_server.dart';
import 'main.dart';
import 'router.dart';
import 'state/api_client_provider.dart';
import 'state/session_notifier.dart';

/// Which demo scenario the fake server plays; see
/// FakeMoodServer.scenarioNames.
const _scenario = String.fromEnvironment(
  'MOCK_SCENARIO',
  defaultValue: 'normal',
);

/// Start already signed in, skipping the login screen.
const _signedIn = bool.fromEnvironment('MOCK_SIGNED_IN');

/// Mood Tracker with a CONTROLLED SUBSTITUTE for the server: demo data from
/// FakeMoodServer, no backend and no network needed.
///
/// ```bash
/// flutter run -d chrome -t lib/main_mock.dart
/// flutter run -d chrome -t lib/main_mock.dart --dart-define=MOCK_SCENARIO=malformed-then-ok
/// flutter run -d chrome -t lib/main_mock.dart --dart-define=MOCK_SIGNED_IN=true
/// ```
///
/// Any email and password log in. The app code is the same as in main.dart;
/// only the http.Client is replaced. What works here has not yet been shown
/// to work with the real server.
void main() {
  final server = FakeMoodServer.scenario(_scenario);
  runApp(
    ProviderScope(
      overrides: [
        httpClientProvider.overrideWithValue(server.client),
        if (_signedIn)
          sessionProvider.overrideWithBuild(
            (ref, notifier) =>
                const Session.signedIn(FakeMoodServer.accessToken),
          ),
      ],
      // The banner makes the substitute visible on every screen.
      child: Banner(
        message: 'DEMO DATA',
        location: BannerLocation.bottomStart,
        textDirection: TextDirection.ltr,
        layoutDirection: TextDirection.ltr,
        child: MoodTrackerApp(router: createRouter()),
      ),
    ),
  );
}
