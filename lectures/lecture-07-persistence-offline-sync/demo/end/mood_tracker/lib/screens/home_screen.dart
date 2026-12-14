import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/sync_worker.dart';
import '../models/api_exceptions.dart';
import '../state/mood_entries_notifier.dart';
import '../state/session_notifier.dart';
import '../state/sync_notifier.dart';
import '../widgets/load_error_view.dart';
import '../widgets/mood_card.dart';
import '../widgets/mood_summary.dart';

/// The history: a summary and every entry the app may show, newest first.
///
/// Tapping an entry opens its detail screen; the button opens the form for a
/// new entry. The entries come from the database on this device, so the
/// history works without a network and without signing in.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedInUserId = ref.watch(signedInUserIdProvider);
    // The list of this account (or of the signed-out device). Watching
    // another account's list after a new login starts from loading, never
    // from the previous account's entries.
    final entries = ref.watch(moodEntriesProvider(signedInUserId));
    final syncing = ref.watch(syncProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mood Tracker'),
        actions: [
          if (signedInUserId == null)
            IconButton(
              onPressed: () => context.go('/login'),
              icon: const Icon(Icons.login),
              tooltip: 'Sign in',
            )
          else
            IconButton(
              // Disabled while a sync runs; the worker would not start a
              // second run anyway.
              onPressed: syncing ? null : () => _syncNow(context, ref),
              icon: syncing
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
              tooltip: 'Sync now',
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/new'),
        icon: const Icon(Icons.add),
        label: const Text('New entry'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            // One branch for each state the AsyncValue can be in. An empty
            // list is data, not an error, and gets its own message.
            child: switch (entries) {
              AsyncData(:final value) when value.isEmpty => const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No entries yet. Tap New entry to add your first one.',
                  textAlign: TextAlign.center,
                ),
              ),
              AsyncData(:final value) => ListView(
                // Extra space at the bottom, so the button never hides the
                // last card.
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                children: [
                  MoodSummary(
                    entries: [for (final local in value) local.entry],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'History',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final local in value)
                    MoodCard(
                      entry: local.entry,
                      syncStatus: local.sync.status,
                      // The address carries only the ID.
                      onTap: () => context.go('/entries/${local.entry.id}'),
                    ),
                ],
              ),
              AsyncError(:final error) => LoadErrorView(
                error: error,
                onRetry: () => ref.invalidate(
                  moodEntriesProvider(signedInUserId),
                  asReload: true,
                ),
              ),
              AsyncLoading() => const LoadingView(),
            },
          ),
        ),
      ),
    );
  }
}

/// Sends the queue now, then says in one line what happened.
Future<void> _syncNow(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final String message;
  try {
    message = syncReportMessage(
      await ref.read(syncProvider.notifier).syncNow(),
    );
  } on Object catch (error) {
    // Not an answer of the server (the worker has marked the operation
    // failed). The change stays queued.
    messenger.showSnackBar(
      SnackBar(content: Text('Sync stopped: ${describeFailure(error)}')),
    );
    return;
  }
  messenger.showSnackBar(SnackBar(content: Text(message)));
}

/// One line about a sync run.
String syncReportMessage(SyncReport report) {
  final stoppedBy = report.stoppedBy;
  if (stoppedBy is UnauthorizedException) {
    return 'Your session has ended. Sign in to sync; '
        'your changes stay on this device.';
  }
  if (stoppedBy != null) {
    return 'Sync stopped: ${stoppedBy.message} '
        'Your changes are kept and will be sent again.';
  }
  if (report.failed > 0 || report.conflicts > 0) {
    return 'Some changes need attention: open the entries marked '
        '"Sync failed" or "Needs review".';
  }
  if (report.sent == 0) return 'Nothing to send.';
  return report.sent == 1
      ? 'Sent 1 change to the server.'
      : 'Sent ${report.sent} changes to the server.';
}
