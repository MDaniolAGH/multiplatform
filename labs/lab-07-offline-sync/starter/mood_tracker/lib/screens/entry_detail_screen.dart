import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models/local_entry.dart';
import '../models/sync_status.dart';
import '../state/mood_entries_notifier.dart';
import '../state/session_notifier.dart';
import '../state/sync_notifier.dart';
import '../widgets/conflict_review.dart';
import '../widgets/load_error_view.dart';
import '../widgets/mood_card.dart';
import '../widgets/mood_score_indicator.dart';
import '../widgets/sync_status_badge.dart';
import 'not_found_screen.dart';

/// One entry, found by the ID in the address, for example
/// /entries/6b0f4c1e-2d3a-4e5f-8a9b-000000000005.
class EntryDetailScreen extends ConsumerWidget {
  const EntryDetailScreen({super.key, required this.entryId});

  /// The ID from the address. It may belong to no entry at all.
  final String entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The entry comes from the same list as the history, so an entry of
    // another account is not found here either.
    final entryState = ref.watch(moodEntryProvider(entryId));

    return switch (entryState) {
      AsyncData(value: null) => const NotFoundScreen(),
      AsyncData(value: final local?) => _EntryView(
        local: local,
        editable: canEdit(local, ref.watch(signedInUserIdProvider)),
      ),
      AsyncError(:final error) => _EntryMessage(
        child: LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(
            moodEntriesProvider(ref.read(signedInUserIdProvider)),
            asReload: true,
          ),
        ),
      ),
      AsyncLoading() => const _EntryMessage(child: LoadingView()),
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

/// The entry itself: its score, time, sync status and note, and the Edit
/// action; why its last sync failed, or the review of a conflict.
class _EntryView extends ConsumerWidget {
  const _EntryView({required this.local, required this.editable});

  final LocalEntry local;

  /// Signed out, an entry of an account can be read but not changed.
  final bool editable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entry = local.entry;
    final note = entry.note;
    final problem = local.sync.problem;
    final serverVersion = local.sync.serverVersion;
    final syncing = ref.watch(syncProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Entry'),
        actions: [
          if (editable)
            IconButton(
              onPressed: () => context.go('/entries/${entry.id}/edit'),
              icon: const Icon(Icons.edit),
              tooltip: 'Edit',
            ),
        ],
      ),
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatEntryTime(entry.createdAt),
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          SyncStatusBadge(status: local.sync.status),
                        ],
                      ),
                    ),
                  ],
                ),
                if (local.sync.status == SyncStatus.conflict &&
                    serverVersion != null) ...[
                  const SizedBox(height: 16),
                  ConflictReview(
                    local: local,
                    server: serverVersion,
                    onKeepMine: syncing
                        ? null
                        : () => ref
                              .read(syncProvider.notifier)
                              .keepMine(entry.id),
                    onUseServer: syncing
                        ? null
                        : () => ref
                              .read(syncProvider.notifier)
                              .useServerVersion(entry.id),
                  ),
                ] else if (local.sync.status == SyncStatus.failed &&
                    problem != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    'The last attempt failed: $problem '
                    'The change stays queued, with its operation ID.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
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
