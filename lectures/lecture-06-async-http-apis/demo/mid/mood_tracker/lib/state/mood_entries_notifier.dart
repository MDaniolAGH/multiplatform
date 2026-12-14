import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api_mood_repository.dart';
import '../data/mood_repository.dart';
import '../models/mood_entry.dart';
import 'api_client_provider.dart';
import 'session_notifier.dart';

/// The repository the app uses: the course backend, with the access token
/// of the current session.
///
/// It watches the session, so a new login creates a new repository with the
/// new token, and every provider that watches this one fetches again.
final moodRepositoryProvider = Provider<MoodRepository>((ref) {
  final session = ref.watch(sessionProvider);
  return ApiMoodRepository(
    ref.watch(apiClientProvider),
    accessToken: session.accessToken,
  );
});

/// The one list of entries that every screen shows, newest first.
///
/// An AsyncNotifier: its state is an AsyncValue, which is loading, data or
/// an error. Declared by hand, without code generation, and not disposed
/// automatically, as in Lecture 5.
final moodEntriesProvider =
    AsyncNotifierProvider<MoodEntriesNotifier, List<MoodEntry>>(
      MoodEntriesNotifier.new,
    );

/// Owns the shared list of entries and the operations that change it.
class MoodEntriesNotifier extends AsyncNotifier<List<MoodEntry>> {
  @override
  Future<List<MoodEntry>> build() async {
    // The first fetch belongs here. Riverpod runs build when a screen first
    // watches the provider, and again when the repository changes. No widget
    // starts the request in its own build method.
    return ref.watch(moodRepositoryProvider).getAll();
  }

  /// Saves a new entry on the server and puts it at the top of the list.
  ///
  /// When saving fails, the exception reaches the caller and the list does
  /// not change. Nothing here sends the request a second time.
  Future<void> add(int score, String? note) async {
    final repository = ref.read(moodRepositoryProvider);
    final entry = await repository.add(score: score, note: note);
    // Only AsyncData is a list on screen. While loading, or after an error,
    // the state may still carry an older list, for example one from before
    // a new login, so never build on that one.
    if (state case AsyncData(:final value)) {
      // A new list, never the old one changed in place (Lecture 5).
      state = AsyncData([entry, ...value]);
    } else {
      // No list on screen: load it again from scratch; it includes the new
      // entry.
      ref.invalidateSelf(asReload: true);
    }
  }
}

/// One entry, fetched from the server by its ID: the detail screen's data.
///
/// A family: each ID gets its own state. `isAutoDispose: true` forgets an
/// entry when no screen shows it any more, so opening it again fetches it
/// again.
final moodEntryProvider = FutureProvider.family<MoodEntry?, String>(
  (ref, id) => ref.watch(moodRepositoryProvider).getById(id),
  isAutoDispose: true,
);
