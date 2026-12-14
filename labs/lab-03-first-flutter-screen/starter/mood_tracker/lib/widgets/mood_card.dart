import 'package:material_ui/material_ui.dart';

import '../models/mood_entry.dart';
import 'mood_score_indicator.dart';

/// Shows one [MoodEntry]: its score, its note and when it was recorded.
///
/// Exercise 2, steps 3-4.
class MoodCard extends StatelessWidget {
  const MoodCard({super.key, required this.entry});

  final MoodEntry entry;

  @override
  Widget build(BuildContext context) {
    // TODO 2.3: This first version is broken on purpose. Run the app on a
    //   phone-sized screen and look for yellow-and-black stripes.
    //   1. Read the error in the terminal. Which widget overflowed, and why?
    //   2. Fix it so the note only uses the width that is left in the Row
    //      (hint: Expanded) and stops after two lines with an ellipsis
    //      (hint: the maxLines and overflow parameters of Text).
    //   3. Show 'No note' when entry.note is null.
    //
    // TODO 2.4: Below the note, show the date, e.g. "Thu, 23 Oct 2026 · 19:45".
    //   1. Add the intl package from the terminal: flutter pub add intl
    //      Then open pubspec.yaml and find what the command changed.
    //   2. Add the import: import 'package:intl/intl.dart';
    //   3. Format the date:
    //      DateFormat('EEE, d MMM yyyy · HH:mm').format(entry.createdAt)
    //   Put the note and the date in a Column inside the Expanded.
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            MoodScoreIndicator(score: entry.score),
            const SizedBox(width: 12),
            Text(entry.note ?? ''),
          ],
        ),
      ),
    );
  }
}
