import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';

void main() {
  // ProviderScope stores the state of every provider. It wraps the whole app
  // so that every screen reads the same providers.
  runApp(const ProviderScope(child: MoodTrackerApp()));
}

class MoodTrackerApp extends StatelessWidget {
  const MoodTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mood Tracker',
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      home: const HomeScreen(),
    );
  }
}
