import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'data/demo_server_store.dart';
import 'data/fake_mood_server.dart';
import 'data/local_database.dart';
import 'data/local_fixtures.dart';
import 'data/outbox.dart';
import 'main.dart';
import 'router.dart';
import 'state/api_client_provider.dart';
import 'state/database_provider.dart';
import 'state/session_notifier.dart';

/// Which demo scenario the fake server plays; see
/// FakeMoodServer.scenarioNames.
const _scenario = String.fromEnvironment(
  'MOCK_SCENARIO',
  defaultValue: 'normal',
);

/// Start already signed in as the demo user, skipping the login screen.
const _signedIn = bool.fromEnvironment('MOCK_SIGNED_IN');

/// Delete the demo data (device and demo server) and start again.
const _reset = bool.fromEnvironment('MOCK_RESET');

/// Mood Tracker with a CONTROLLED SUBSTITUTE for the server: the in-process
/// FakeMoodServer instead of mood-tracker-api. No backend, no Python, no
/// network needed, and no host configuration.
///
/// ```bash
/// flutter run -t lib/main_mock.dart
/// flutter run -t lib/main_mock.dart --dart-define=MOCK_SIGNED_IN=true
/// flutter run -t lib/main_mock.dart --dart-define=MOCK_SCENARIO=slow-sync
/// flutter run -t lib/main_mock.dart --dart-define=MOCK_RESET=true
/// ```
///
/// Any email and password log in, as the demo user. The app code is the same
/// as in main.dart; only the http.Client and the database file differ. The
/// demo uses its own database file (`mood_tracker_demo.db`), starts with the
/// fixtures of `lib/data/local_fixtures.dart`, and keeps the demo server's
/// state in `demo_server.db`, so both survive a restart. What works here has
/// not yet been shown to work with the real server.
Future<void> main() async {
  if (kIsWeb) {
    runApp(const StartupMessageApp(message: webNotSupportedMessage));
    return;
  }
  WidgetsFlutterBinding.ensureInitialized();
  useFfiOnWindowsAndLinux();
  if (_reset) {
    await databaseFactory.deleteDatabase(_deviceFile);
    await databaseFactory.deleteDatabase(_serverFile);
  }
  final database = await LocalDatabase.open(databaseFactory, _deviceFile);
  // Operations interrupted by the last stop wait again (as in main.dart).
  await Outbox(database).recoverInterrupted();
  final store = await DemoServerStore.open(databaseFactory, _serverFile);

  final server = FakeMoodServer();
  final saved = await store.load();
  if (saved == null) {
    // A new demo: the device and the demo server start with the same five
    // synced entries (and the device with one entry of its own).
    final count = await database.db.rawQuery(
      'SELECT COUNT(*) AS n FROM mood_entries',
    );
    if (count.single['n'] == 0) await seedFixtures(database);
    await store.save(server.exportState());
  } else {
    server.importState(saved);
  }
  final serverCount = ValueNotifier(_countOnServer(server));
  server.onChanged = () async {
    serverCount.value = _countOnServer(server);
    await store.save(server.exportState());
  };
  await server.playScenario(_scenario);

  runApp(
    ProviderScope(
      overrides: [
        localDatabaseProvider.overrideWithValue(database),
        httpClientProvider.overrideWithValue(server.client),
        if (_signedIn)
          sessionProvider.overrideWithBuild(
            (ref, notifier) => const Session.signedIn(
              FakeMoodServer.accessToken,
              userId: FakeMoodServer.demoUserId,
            ),
          ),
      ],
      child: _DemoFrame(
        serverCount: serverCount,
        // The banner makes the substitute visible on every screen.
        child: Banner(
          message: 'DEMO DATA',
          location: BannerLocation.bottomStart,
          textDirection: TextDirection.ltr,
          layoutDirection: TextDirection.ltr,
          child: MoodTrackerApp(router: createRouter()),
        ),
      ),
    ),
  );
}

const _deviceFile = 'mood_tracker_demo.db';
const _serverFile = 'demo_server.db';

int _countOnServer(FakeMoodServer server) =>
    server.entriesOf(FakeMoodServer.demoUserId).length;

/// The app above a strip that shows how many entries the demo user has on
/// the demo server, so that a demonstration can compare it with the device.
class _DemoFrame extends StatelessWidget {
  const _DemoFrame({required this.serverCount, required this.child});

  final ValueListenable<int> serverCount;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: child,
            ),
          ),
          ColoredBox(
            color: const Color(0xFF37474F),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Center(
                  child: ValueListenableBuilder(
                    valueListenable: serverCount,
                    builder: (context, count, _) => Text(
                      'Demo server (in-process): $count entries '
                      'for the demo user, scenario "$_scenario"',
                      style: const TextStyle(
                        color: Color(0xFFFFFFFF),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
