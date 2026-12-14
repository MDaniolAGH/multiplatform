import 'package:material_ui/material_ui.dart';

import '../models/local_entry.dart';
import '../models/server_entry.dart';

/// PREPARED for Lecture 7: the review of a conflict, on the detail screen.
///
/// The policy: the local edit is never overwritten silently. The user sees
/// both versions and chooses. "Keep mine" sends this device's version again
/// as a new operation, based on the server's revision; "Use the server's"
/// replaces the local version.
class ConflictReview extends StatelessWidget {
  const ConflictReview({
    super.key,
    required this.local,
    required this.server,
    required this.onKeepMine,
    required this.onUseServer,
  });

  final LocalEntry local;
  final ServerEntry server;

  /// `null` disables the buttons, for example while a sync runs.
  final VoidCallback? onKeepMine;
  final VoidCallback? onUseServer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This entry was changed on another device.',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            _Version(
              title: 'On this device',
              score: local.entry.score,
              note: local.entry.note,
            ),
            const SizedBox(height: 8),
            _Version(
              title: 'On the server (revision ${server.revision})',
              score: server.score,
              note: server.note,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: onKeepMine,
                  child: const Text('Keep mine'),
                ),
                OutlinedButton(
                  onPressed: onUseServer,
                  child: const Text('Use the server\'s'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Version extends StatelessWidget {
  const _Version({required this.title, required this.score, this.note});

  final String title;
  final int score;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textTheme.labelLarge),
        Text(
          'Score $score · ${note ?? 'No note'}',
          style: textTheme.bodyMedium,
        ),
      ],
    );
  }
}
