import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/mood_entry.dart';
import '../state/mood_entries_notifier.dart';
import '../widgets/load_error_view.dart';
import '../widgets/mood_card.dart';
import '../widgets/mood_score_indicator.dart';
import 'not_found_screen.dart';

/// One entry, found by the ID in the address, for example /entries/7.
class EntryDetailScreen extends ConsumerWidget {
  const EntryDetailScreen({super.key, required this.entryId});

  /// The ID from the address. It may belong to no entry at all.
  final String entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The entry is fetched from the server by its ID (GET /moods/{id}), so a
    // link works even when the entry is not in the loaded history.
    final entryState = ref.watch(moodEntryProvider(entryId));

    return switch (entryState) {
      // The server has no entry with this ID, or the ID cannot be a server
      // ID at all (then no request was sent).
      AsyncData(value: null) => const NotFoundScreen(),
      AsyncData(value: final entry?) => _EntryView(entry: entry),
      AsyncError(:final error) => _EntryMessage(
        child: LoadErrorView(
          error: error,
          onRetry: () =>
              ref.invalidate(moodEntryProvider(entryId), asReload: true),
        ),
      ),
      AsyncLoading() => _EntryMessage(
        child: LoadingView(retrying: entryState.retrying),
      ),
    };
  }
}

/// The detail screen's frame around a message or a progress indicator.
class _EntryMessage extends StatelessWidget {
  const _EntryMessage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Entry')),
      body: SafeArea(
        child: Center(
          child: Padding(padding: const EdgeInsets.all(24), child: child),
        ),
      ),
    );
  }
}

/// The entry itself: its score, time and note.
class _EntryView extends StatelessWidget {
  const _EntryView({required this.entry});

  final MoodEntry entry;

  @override
  Widget build(BuildContext context) {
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
