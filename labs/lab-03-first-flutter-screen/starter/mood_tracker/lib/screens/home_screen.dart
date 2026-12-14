import 'package:material_ui/material_ui.dart';

import '../models/mood_entry.dart';
import '../widgets/mood_card.dart';

/// The home screen: a summary card followed by the history of entries.
///
/// Exercise 3, steps 2-3.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.entries});

  final List<MoodEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mood Tracker')),
      // TODO 3.2: Replace this Column with a list that scrolls and shows:
      //   1. MoodSummary(entries: entries) at the top
      //      (add: import '../widgets/mood_summary.dart';)
      //   2. a 'History' heading
      //   3. one MoodCard for every entry, not just the first two
      //   Hints: ListView(padding: ..., children: [...]), and a for loop
      //   inside the list: for (final entry in entries) MoodCard(entry: entry)
      //
      // TODO 3.3: Check the screen at different sizes.
      //   1. Wrap the list in a SafeArea so it stays clear of notches and
      //      system bars.
      //   2. Make the window very wide (desktop or web) or rotate the
      //      emulator. Keep the list centred and at most 640 pixels wide.
      //      Hint: Center > ConstrainedBox(
      //              constraints: const BoxConstraints(maxWidth: 640), ...)
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            MoodCard(entry: entries[0]),
            MoodCard(entry: entries[1]),
          ],
        ),
      ),
    );
  }
}
