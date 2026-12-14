import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'data/fake_mood_server.dart';
import 'data/lab_refresh_fixture.dart';
import 'main.dart';
import 'router.dart';
import 'state/api_client_provider.dart';
import 'state/session_notifier.dart';

/// `expired` makes the second list request answer 401.
const _fixture = String.fromEnvironment('LAB_FIXTURE', defaultValue: 'refresh');

/// LAB 6: the app with the slow, scripted LabRefreshFixture instead of the
/// server, already signed in, so no login and no backend are needed.
///
/// ```bash
/// flutter run -d chrome -t lib/main_lab.dart
/// flutter run -d chrome -t lib/main_lab.dart --dart-define=LAB_FIXTURE=expired
/// ```
///
/// The script of answers is in lib/data/lab_refresh_fixture.dart. Restart the
/// app to start it again.
void main() {
  final fixture = LabRefreshFixture(expireOnSecondLoad: _fixture == 'expired');
  runApp(
    ProviderScope(
      overrides: [
        httpClientProvider.overrideWithValue(fixture.client),
        // A signed-in session, injected: the fixture accepts this token.
        sessionProvider.overrideWithBuild(
          (ref, notifier) => const Session.signedIn(FakeMoodServer.accessToken),
        ),
      ],
      child: Banner(
        message: 'LAB FIXTURE',
        location: BannerLocation.bottomStart,
        textDirection: TextDirection.ltr,
        layoutDirection: TextDirection.ltr,
        child: MoodTrackerApp(router: createRouter()),
      ),
    ),
  );
}
