import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';

void main() {
  // ProviderScope stores the state of every provider. It wraps the whole app
  // so that every screen reads the same providers. The router is created
  // once here, not in build, so that a rebuild never resets navigation.
  runApp(ProviderScope(child: MoodTrackerApp(router: createRouter())));
}

class MoodTrackerApp extends StatelessWidget {
  const MoodTrackerApp({super.key, required this.router});

  /// Decides which screen to show for each address.
  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Mood Tracker',
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      routerConfig: router,
    );
  }
}
