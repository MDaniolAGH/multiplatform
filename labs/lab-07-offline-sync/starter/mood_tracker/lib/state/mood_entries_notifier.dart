import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/mood_repository.dart';
import '../data/sqlite_mood_repository.dart';
import '../models/local_entry.dart';
import 'database_provider.dart';
import 'session_notifier.dart';

/// The repository the app uses: the SQLite database on this device.
final moodRepositoryProvider = Provider<MoodRepository>(
  (ref) => SqliteMoodRepository(ref.watch(localDatabaseProvider)),
);

/// No automatic retry for reading the local database: a database error does
/// not pass by itself. The screen shows the error and a Try again button.
Duration? noAutomaticRetry(int retryCount, Object error) => null;

/// The entries the app may show for the account [signedInUserId] (`null`
/// when signed out), newest first. Screens watch
/// `moodEntriesProvider(ref.watch(signedInUserIdProvider))`.
///
/// One list per account: when another account signs in or the session
/// ends, the screens watch a different list, which starts empty and reads
/// the database again. A list never carries entries of another account, not
/// even while it loads. `isAutoDispose: true` forgets a list no screen
/// watches, so returning to an account reads the database again.
final moodEntriesProvider =
    AsyncNotifierProvider.family<MoodEntriesNotifier, List<LocalEntry>, int?>(
      MoodEntriesNotifier.new,
      isAutoDispose: true,
      retry: noAutomaticRetry,
    );

/// Owns one account's list of entries and the operations that change it.
///
/// The database is the source of truth: after every change the list is read
/// again from it, and the new list replaces the old one.
class MoodEntriesNotifier extends AsyncNotifier<List<LocalEntry>> {
  MoodEntriesNotifier(this.signedInUserId);

  /// The account whose list this is; `null` when signed out.
  final int? signedInUserId;

  @override
  Future<List<LocalEntry>> build() {
    return ref
        .watch(moodRepositoryProvider)
        .getAll(signedInUserId: signedInUserId);
  }

  /// Records a new entry on this device. Signed in, it belongs to the
  /// signed-in account; signed out, to no account.
  Future<void> add(int score, String? note) async {
    final repository = ref.read(moodRepositoryProvider);
    await repository.add(score: score, note: note, ownerUserId: signedInUserId);
    await _reload(repository);
  }

  /// Saves a new score and note for the entry [id]. Throws a [StateError]
  /// for an entry this list may not change (see `canEdit`).
  Future<void> edit(String id, int score, String? note) async {
    final repository = ref.read(moodRepositoryProvider);
    final current = findLocalEntry(
      await repository.getAll(signedInUserId: signedInUserId),
      id,
    );
    if (current == null || !canEdit(current, signedInUserId)) {
      throw StateError('This entry cannot be changed now.');
    }
    await repository.update(id, score: score, note: note);
    await _reload(repository);
  }

  Future<void> _reload(MoodRepository repository) async {
    final entries = await repository.getAll(signedInUserId: signedInUserId);
    // While the database answered, the screen may have gone, or another
    // account may have signed in: then this list is no longer used.
    if (ref.mounted) state = AsyncData(entries);
  }
}

/// One entry by its ID, from the same list the history shows: an entry of
/// another account is not found.
final moodEntryProvider = Provider.family<AsyncValue<LocalEntry?>, String>((
  ref,
  id,
) {
  final userId = ref.watch(signedInUserIdProvider);
  return ref
      .watch(moodEntriesProvider(userId))
      .whenData((entries) => findLocalEntry(entries, id));
}, isAutoDispose: true);
