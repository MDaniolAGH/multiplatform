import '../models/mood_entry.dart';
import 'mood_repository.dart';

/// A [MoodRepository] that keeps entries in memory while the app runs.
///
/// Everything is lost when the app stops; persistence arrives in Lecture 7.
class InMemoryMoodRepository implements MoodRepository {
  InMemoryMoodRepository(List<MoodEntry> initialEntries)
    // Copy the list so that adding entries never changes the caller's list.
    : _entries = List.of(initialEntries);

  // Private storage, like a table in a database: no other class can see this
  // list, so changing it in place cannot surprise anyone.
  final List<MoodEntry> _entries;

  int _createdCount = 0;

  @override
  List<MoodEntry> getAll() {
    // A fresh copy on every call, like a fresh response from a server.
    return List.of(_entries);
  }

  @override
  MoodEntry add({required int score, String? note}) {
    // Deterministic IDs (entry-1, entry-2, ...) keep tests and demos
    // predictable. They start again at entry-1 after every launch, so they
    // are for teaching only (see the note in sample_entries.dart).
    _createdCount++;
    final entry = MoodEntry(
      id: 'entry-$_createdCount',
      score: score,
      note: note,
      createdAt: DateTime.now(),
    );
    _entries.insert(0, entry); // newest first
    return entry;
  }

  @override
  MoodEntry update(MoodEntry entry) {
    final index = _entries.indexWhere((stored) => stored.id == entry.id);
    if (index == -1) {
      throw ArgumentError.value(entry.id, 'entry.id', 'No stored entry');
    }
    _entries[index] = entry; // same place, so the order does not change
    return entry;
  }
}
