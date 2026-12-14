import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'data/api_config.dart';
import 'data/local_database.dart';
import 'data/outbox.dart';
import 'router.dart';
import 'state/database_provider.dart';
import 'state/session_notifier.dart';

Future<void> main() async {
  // Without a usable server address the app could not sign in or sync, so
  // it says how to start it properly instead.
  if (!apiBaseUrl.startsWith('http://') && !apiBaseUrl.startsWith('https://')) {
    runApp(const StartupMessageApp(message: missingServerAddressMessage));
    return;
  }
  if (kIsWeb) {
    runApp(const StartupMessageApp(message: webNotSupportedMessage));
    return;
  }
  // Plugins (sqflite) may only be used after this.
  WidgetsFlutterBinding.ensureInitialized();
  useFfiOnWindowsAndLinux();
  final LocalDatabase database;
  try {
    // A relative path: in the platform's databases folder.
    database = await LocalDatabase.open(databaseFactory, 'mood_tracker.db');
  } on Object catch (error) {
    // A database written by a newer app version is refused with an
    // ArgumentError (see LocalDatabase.open), so catch more than Exception.
    runApp(StartupMessageApp(message: databaseProblemMessage(error)));
    return;
  }
  // Operations left in "syncing" were interrupted when the app stopped: they
  // wait again, with the same operation IDs.
  await Outbox(database).recoverInterrupted();
  // ProviderScope stores the state of every provider. It wraps the whole app
  // so that every screen reads the same providers. The database is opened
  // once, here, and handed to the providers. The router is created once
  // too, not in build, so that a rebuild never resets navigation.
  runApp(
    ProviderScope(
      overrides: [localDatabaseProvider.overrideWithValue(database)],
      child: MoodTrackerApp(router: createRouter()),
    ),
  );
}

class MoodTrackerApp extends ConsumerWidget {
  const MoodTrackerApp({super.key, required this.router});

  /// Decides which screen to show for each address.
  final GoRouter router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // When someone logs in (or the session ends), ask the router to check
    // its redirect again, so that it leaves the login screen.
    ref.listen(sessionProvider, (previous, next) => router.refresh());

    return MaterialApp.router(
      title: 'Mood Tracker',
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      routerConfig: router,
    );
  }
}

const missingServerAddressMessage =
    'No usable server address (API_BASE_URL).\n\n'
    'Start the app with:\n'
    'flutter run --dart-define-from-file=config/dev-android.json\n'
    '(Android emulator) or config/dev.json (iOS Simulator, macOS)\n\n'
    'or, without a server, with demo data:\n'
    'flutter run -t lib/main_mock.dart';

const webNotSupportedMessage =
    'The web is not a target of this app: its entries live in a SQLite '
    'database, which sqflite supports on Android, iOS and macOS (and, through '
    'sqflite_common_ffi, on Windows and Linux).\n\n'
    'Run it on the Android emulator, the iOS Simulator or macOS.';

String databaseProblemMessage(Object error) =>
    'The database on this device could not be opened.\n\n'
    'If a newer version of the app (a later lecture) used it, uninstall the '
    'app or clear its data, then start it again.\n\n$error';

/// Shown instead of the app when it cannot start: no server address, an
/// unsupported platform, or a database that cannot be opened.
class StartupMessageApp extends StatelessWidget {
  const StartupMessageApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mood Tracker',
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(message, textAlign: TextAlign.center),
            ),
          ),
        ),
      ),
    );
  }
}
