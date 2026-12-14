import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api_mood_repository.dart';
import '../data/mood_repository.dart';
import '../models/api_exceptions.dart';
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
    // A 401 from any /moods request ends the session; the router then shows
    // the login screen. (The notifier object never changes, so watching it
    // never rebuilds this provider.)
    onUnauthorized: ref.watch(sessionProvider.notifier).expire,
  );
});

/// Riverpod's automatic retry for reading entries, made explicit.
///
/// By default Riverpod 3 retries a provider that failed while loading up to
/// 10 times, whatever the error. Most failures here would only fail again:
/// a 401 needs a new login, malformed data stays malformed, a 404 stays a
/// 404, and a timeout has already made the user wait. So only a failure that
/// may pass by itself is tried again: no connection at all, or 502, 503 or
/// 504 from the server. At most twice, after 1 and after 2 seconds; then the
/// screen shows the error and a Try again button. Writes never use this: a
/// failed save is not repeated automatically.
///
/// Riverpod counts the retries of a provider and starts counting from zero
/// only when a load starts from scratch: a reload (Try again uses one), a
/// new login, or a new provider. A success does not reset the count. Every
/// load in this app starts from scratch, so each one gets at most two.
Duration? retryTransientReads(int retryCount, Object error) {
  const delays = [Duration(seconds: 1), Duration(seconds: 2)];
  if (retryCount >= delays.length) return null;
  final mayPass =
      error is NetworkException ||
      (error is ServerException &&
          const [502, 503, 504].contains(error.statusCode));
  return mayPass ? delays[retryCount] : null;
}

/// The one list of entries that every screen shows, newest first.
///
/// An AsyncNotifier: its state is an AsyncValue, which is loading, data or
/// an error. Declared by hand, without code generation.
///
/// `isAutoDispose: true`, unlike Lecture 5: the list exists only while a
/// screen shows it, because it belongs to whoever is signed in. While an
/// AsyncNotifier loads again, or after an error, Riverpod keeps its previous
/// value in the state, and after a new login that value would be the
/// previous person's list. When a session ends, the app shows the login
/// screen, which shows no list, so Riverpod throws the list away; the next
/// login starts with a new provider that has no previous value.
final moodEntriesProvider =
    AsyncNotifierProvider<MoodEntriesNotifier, List<MoodEntry>>(
      MoodEntriesNotifier.new,
      isAutoDispose: true,
      retry: retryTransientReads,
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
  retry: retryTransientReads,
);
