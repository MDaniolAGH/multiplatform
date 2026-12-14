import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/mood_entry.dart';
import '../models/sync_status.dart';
import 'mood_score_indicator.dart';
import 'sync_status_badge.dart';

/// How the app shows the time of an entry, in one place for every screen.
///
/// Times from the server are UTC. They are converted to the device's local
/// time here, for display only; the model keeps UTC.
String formatEntryTime(DateTime time) =>
    DateFormat('EEE, d MMM yyyy · HH:mm').format(time.toLocal());

/// Shows one [MoodEntry]: its score, its note and when it was recorded, and,
/// when given, its [syncStatus].
class MoodCard extends StatelessWidget {
  const MoodCard({super.key, required this.entry, this.syncStatus, this.onTap});

  final MoodEntry entry;

  /// Where the entry stands with the server. Sync metadata, passed in
  /// separately: it is not part of the entry.
  final SyncStatus? syncStatus;

  /// Called when the user taps the card. The card does not know where a tap
  /// leads; the screen that shows it decides.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final note = entry.note;

    return Card(
      // Clip the tap ripple to the card's rounded corners.
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              MoodScoreIndicator(score: entry.score),
              const SizedBox(width: 12),
              // Expanded gives the text whatever width is left in the Row.
              // Without it, a long note asks for more width than the screen
              // has and the Row overflows.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note ?? 'No note',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: note == null
                          ? theme.textTheme.bodyLarge?.copyWith(
                              fontStyle: FontStyle.italic,
                              color: theme.colorScheme.onSurfaceVariant,
                            )
                          : theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatEntryTime(entry.createdAt),
                      style: theme.textTheme.bodySmall,
                    ),
                    if (syncStatus case final status?) ...[
                      const SizedBox(height: 4),
                      SyncStatusBadge(status: status),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
