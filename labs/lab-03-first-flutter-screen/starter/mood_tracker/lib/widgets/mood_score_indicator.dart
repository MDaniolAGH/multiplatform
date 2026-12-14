import 'package:material_ui/material_ui.dart';

/// A coloured circle showing a mood score from 1 to 10.
///
/// Exercise 2, steps 1-2.
class MoodScoreIndicator extends StatelessWidget {
  const MoodScoreIndicator({
    super.key,
    required this.score,
    this.size = 40,
  });

  final int score;
  final double size;

  // TODO 2.1: Return a colour that matches the score:
  //   1-2 red, 3-4 orange, 5-6 amber, 7-8 light green, 9-10 green.
  //   Example of the first case: if (score <= 2) return Colors.red.shade700;
  Color get color => Colors.grey;

  @override
  Widget build(BuildContext context) {
    // TODO 2.2: Replace this Text with a circle that is [size] wide and
    //   [size] high and shows the score in the middle:
    //   - a Container whose BoxDecoration has shape: BoxShape.circle,
    //     a light fill such as color.withValues(alpha: 0.15),
    //     and a border in [color] (Border.all)
    //   - inside it, a Center with Text('$score') in bold. Leave the text in
    //     the normal text colour: amber text on a pale fill is hard to read.
    //   Press `r` (hot reload) after each change.
    return Text('$score');
  }
}
