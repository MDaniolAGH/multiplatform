import 'package:material_ui/material_ui.dart';

/// A set of chips for picking a mood score from 1 to 10.
///
/// The selector keeps no state of its own: the parent passes in
/// [selectedScore] and is told about taps through [onChanged].
class MoodScoreSelector extends StatelessWidget {
  const MoodScoreSelector({
    super.key,
    required this.selectedScore,
    required this.onChanged,
  });

  /// The selected score, or `null` when nothing is selected yet.
  final int? selectedScore;

  /// Called with the score the user tapped.
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    // Wrap moves chips to the next line when they don't fit, so the selector
    // also works on narrow phones.
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var score = 1; score <= 10; score++)
          ChoiceChip(
            label: Text('$score'),
            selected: score == selectedScore,
            onSelected: (_) => onChanged(score),
          ),
      ],
    );
  }
}
