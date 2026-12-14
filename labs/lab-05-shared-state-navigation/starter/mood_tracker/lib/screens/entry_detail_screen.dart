import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/mood_entry.dart';
import '../state/mood_entries_notifier.dart';
import '../widgets/mood_card.dart';
import '../widgets/mood_score_indicator.dart';
import 'not_found_screen.dart';

/// One entry, found by the ID in the address, for example /entries/sample-4.
class EntryDetailScreen extends ConsumerWidget {
  const EntryDetailScreen({super.key, required this.entryId});

  /// The ID from the address. It may belong to no entry at all.
  final String entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Look the entry up in the shared list on every build. A copy of the
    // entry handed over by the history would go stale after a change.
    final entry = findEntry(ref.watch(moodEntriesProvider), entryId);
    if (entry == null) return const NotFoundScreen();

    final theme = Theme.of(context);
    final note = entry.note;

    return Scaffold(
      appBar: AppBar(title: const Text('Entry')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    MoodScoreIndicator(score: entry.score, size: 56),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        formatEntryTime(entry.createdAt),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text('Note', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                Text(
                  note ?? 'No note',
                  style: note == null
                      ? theme.textTheme.bodyLarge?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: theme.colorScheme.onSurfaceVariant,
                        )
                      : theme.textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
