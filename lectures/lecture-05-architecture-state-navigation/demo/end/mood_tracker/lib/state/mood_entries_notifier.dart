import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/in_memory_mood_repository.dart';
import '../data/mood_repository.dart';
import '../data/sample_entries.dart';
import '../models/mood_entry.dart';

/// The repository the app uses.
///
/// Tests replace it with their own repository through an override, so they
/// never depend on the sample data.
final moodRepositoryProvider = Provider<MoodRepository>(
  (ref) => InMemoryMoodRepository(sampleEntries),
);

/// The one list of entries that every screen shows, newest first.
///
/// Declared by hand, without code generation, so it is not disposed
/// automatically: the list lives as long as the app, even while no screen
/// shows it.
final moodEntriesProvider =
    NotifierProvider<MoodEntriesNotifier, List<MoodEntry>>(
      MoodEntriesNotifier.new,
    );

/// Owns the shared list of entries and the operations that change it.
class MoodEntriesNotifier extends Notifier<List<MoodEntry>> {
  @override
  List<MoodEntry> build() {
    // The first state comes from the repository.
    return ref.watch(moodRepositoryProvider).getAll();
  }

  /// Stores a new entry and puts it at the top of the list.
  void add(int score, String? note) {
    final repository = ref.read(moodRepositoryProvider);
    final entry = repository.add(score: score, note: note);
    // Assign a new list instead of inserting into the old one. Riverpod
    // compares the old and the new state with ==, and a list changed in
    // place is still the same object, so nobody would be told.
    state = [entry, ...state];
  }
}
