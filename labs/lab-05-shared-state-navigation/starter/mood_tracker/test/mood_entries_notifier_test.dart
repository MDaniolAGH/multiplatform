import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/in_memory_mood_repository.dart';
import 'package:mood_tracker/models/mood_entry.dart';
import 'package:mood_tracker/state/mood_entries_notifier.dart';

void main() {
  late InMemoryMoodRepository repository;
  late ProviderContainer container;

  setUp(() {
    // Inject a small, known repository instead of the sample data.
    repository = InMemoryMoodRepository([
      MoodEntry(id: 'b', score: 7, createdAt: DateTime(2026, 11, 2, 9)),
      MoodEntry(id: 'a', score: 5, createdAt: DateTime(2026, 11, 1, 9)),
    ]);
    // ProviderContainer.test disposes the container when the test ends.
    container = ProviderContainer.test(
      overrides: [moodRepositoryProvider.overrideWithValue(repository)],
    );
  });

  List<String> idsInState() =>
      container.read(moodEntriesProvider).map((entry) => entry.id).toList();

  test('starts with the entries from the repository', () {
    expect(idsInState(), ['b', 'a']);
  });

  test('add puts the new entry first and stores it in the repository', () {
    container.read(moodEntriesProvider.notifier).add(3, 'Rainy walk home');

    expect(idsInState(), ['entry-1', 'b', 'a']);
    expect(container.read(moodEntriesProvider).first.note, 'Rainy walk home');
    expect(repository.getAll().first.id, 'entry-1');
  });

  test('add replaces the list instead of changing it in place', () {
    final before = container.read(moodEntriesProvider);

    container.read(moodEntriesProvider.notifier).add(3, null);

    expect(container.read(moodEntriesProvider), isNot(same(before)));
    expect(before, hasLength(2)); // the old list is untouched
  });

  test('add notifies listeners exactly once', () {
    var notifications = 0;
    container.listen(moodEntriesProvider, (previous, next) => notifications++);

    container.read(moodEntriesProvider.notifier).add(3, null);

    expect(notifications, 1);
  });
}
