import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/api_config.dart';
import 'router.dart';
import 'state/session_notifier.dart';

void main() {
  // Without a usable server address the app could not do anything useful,
  // so it says how to start it properly instead.
  if (!apiBaseUrl.startsWith('http://') && !apiBaseUrl.startsWith('https://')) {
    runApp(const MissingServerAddressApp());
    return;
  }
  // ProviderScope stores the state of every provider. It wraps the whole app
  // so that every screen reads the same providers. The router is created
  // once here, not in build, so that a rebuild never resets navigation.
  runApp(ProviderScope(child: MoodTrackerApp(router: createRouter())));
}

class MoodTrackerApp extends ConsumerWidget {
  const MoodTrackerApp({super.key, required this.router});

  /// Decides which screen to show for each address.
  final GoRouter router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // When someone logs in (or the session ends), ask the router to check
    // its redirect again, so that it leaves or shows the login screen.
    ref.listen(sessionProvider, (previous, next) => router.refresh());

    return MaterialApp.router(
      title: 'Mood Tracker',
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      routerConfig: router,
    );
  }
}

/// Shown instead of the app when it was started without
/// `--dart-define-from-file=config/<env>.json`, or with an address that is not
/// an http:// or https:// address.
class MissingServerAddressApp extends StatelessWidget {
  const MissingServerAddressApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mood Tracker',
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      home: const Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No usable server address (API_BASE_URL).\n\n'
                'Start the app with:\n'
                'flutter run --dart-define-from-file=config/dev.json\n\n'
                'or, without a server, with demo data:\n'
                'flutter run -t lib/main_mock.dart',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
