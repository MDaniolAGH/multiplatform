import '../models/mood_entry.dart';

/// Where mood entries are stored and how new ones are created.
///
/// The rest of the app talks to this interface, never to a particular
/// storage. Today [InMemoryMoodRepository] keeps entries in memory; in
/// Lecture 6 another class will talk to the course backend instead, and its
/// methods will return Futures.
abstract class MoodRepository {
  /// All stored entries, newest first.
  List<MoodEntry> getAll();

  /// Stores a new entry and returns it.
  ///
  /// The repository, not the caller, gives the entry its ID and its creation
  /// time, just as the server will in Lecture 6.
  MoodEntry add({required int score, String? note});

  /// Replaces the stored entry that has the same ID as [entry], and returns
  /// the stored entry.
  ///
  /// Throws an [ArgumentError] when no stored entry has that ID: changing an
  /// entry that does not exist is a mistake in the calling code.
  MoodEntry update(MoodEntry entry);
}
