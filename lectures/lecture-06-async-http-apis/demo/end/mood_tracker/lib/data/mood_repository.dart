import '../models/mood_entry.dart';

/// Where mood entries are stored and how new ones are created.
///
/// The rest of the app talks to this interface, never to a particular
/// storage. Since Lecture 6 the entries live on the course backend, so every
/// method returns a Future: the answer arrives later, or the request fails
/// with an exception.
abstract class MoodRepository {
  /// The newest entries, newest first.
  Future<List<MoodEntry>> getAll();

  /// The entry with this [id], or `null` when there is no such entry.
  Future<MoodEntry?> getById(String id);

  /// Stores a new entry and returns it as the server saved it.
  ///
  /// The server, not the caller, gives the entry its ID and its creation
  /// time.
  Future<MoodEntry> add({required int score, String? note});
}
