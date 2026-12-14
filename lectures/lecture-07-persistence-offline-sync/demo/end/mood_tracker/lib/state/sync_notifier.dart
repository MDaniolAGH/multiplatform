import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/outbox.dart';
import '../data/sync_api.dart';
import '../data/sync_worker.dart';
import '../models/api_exceptions.dart';
import 'api_client_provider.dart';
import 'database_provider.dart';
import 'mood_entries_notifier.dart';
import 'session_notifier.dart';

/// The one sync worker of the app. Created once and kept: its guard against
/// overlapping runs only works if every Sync now reaches the same worker.
final syncWorkerProvider = Provider<SyncWorker>(
  (ref) => SyncWorker(
    Outbox(ref.watch(localDatabaseProvider)),
    SyncApi(ref.watch(apiClientProvider)),
  ),
);

/// Whether a sync is running: `true` while the worker sends the queue.
final syncProvider = NotifierProvider<SyncNotifier, bool>(SyncNotifier.new);

/// Connects the screens to the worker: Sync now, and the two answers to a
/// conflict.
class SyncNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  /// Sends the queued changes of the signed-in account. Returns what the run
  /// did, for a short message.
  Future<SyncReport> syncNow() async {
    final session = ref.read(sessionProvider);
    final token = session.accessToken;
    final userId = session.userId;
    if (token == null || userId == null) {
      return const SyncReport(
        stoppedBy: UnauthorizedException('Not signed in'),
      );
    }
    state = true;
    try {
      return await ref
          .read(syncWorkerProvider)
          .run(
            accessToken: token,
            userId: userId,
            // A 401 ends the session; the entries stay on this device.
            onUnauthorized: ref.read(sessionProvider.notifier).expire,
            onProgress: _readListAgain,
          );
    } finally {
      _readListAgain();
      state = false;
    }
  }

  /// Keeps this device's version of a conflicting entry; the next sync sends
  /// it as a new operation.
  Future<void> keepMine(String entryId) async {
    await Outbox(ref.read(localDatabaseProvider)).keepMine(entryId);
    _readListAgain();
  }

  /// Takes the server's version of a conflicting entry.
  Future<void> useServerVersion(String entryId) async {
    await Outbox(ref.read(localDatabaseProvider)).useServerVersion(entryId);
    _readListAgain();
  }

  /// The database has changed: every list of entries reads it again.
  void _readListAgain() => ref.invalidate(moodEntriesProvider);
}
