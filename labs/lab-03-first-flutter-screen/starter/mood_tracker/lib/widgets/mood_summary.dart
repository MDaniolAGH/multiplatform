import 'package:material_ui/material_ui.dart';

import '../models/mood_entry.dart';

/// How many entries there are and their average score.
///
/// Exercise 3, step 1.
class MoodSummary extends StatelessWidget {
  const MoodSummary({super.key, required this.entries});

  final List<MoodEntry> entries;

  @override
  Widget build(BuildContext context) {
    // TODO 3.1: Show two statistics side by side in this Card:
    //   - the number of entries (entries.length)
    //   - the average score with one decimal place
    //   averageScore() in models/mood_entry.dart returns a double? that is
    //   null when there are no entries. Show '–' in that case, otherwise
    //   average.toStringAsFixed(1).
    //   Give each statistic an equal share of the width (hint: a Row with
    //   two Expanded children) and put each value above its label.
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text('${entries.length} entries'),
      ),
    );
  }
}
