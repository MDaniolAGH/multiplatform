import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/in_memory_mood_repository.dart';
import 'package:mood_tracker/models/mood_entry.dart';

void main() {
  // A small fixture, so the expected values are easy to check by eye.
  final fixture = [
    MoodEntry(id: 'b', score: 7, createdAt: DateTime(2026, 11, 2, 9)),
    MoodEntry(id: 'a', score: 5, createdAt: DateTime(2026, 11, 1, 9)),
  ];

  test('returns the initial entries, newest first', () {
    final repository = InMemoryMoodRepository(fixture);

    expect(repository.getAll().map((entry) => entry.id), ['b', 'a']);
  });

  test('gives new entries their own IDs and puts them first', () {
    final repository = InMemoryMoodRepository(fixture);

    final first = repository.add(score: 3, note: 'Rainy walk home');
    final second = repository.add(score: 9);

    expect(first.id, 'entry-1');
    expect(second.id, 'entry-2');
    expect(second.note, isNull);
    expect(repository.getAll().map((entry) => entry.id), [
      'entry-2',
      'entry-1',
      'b',
      'a',
    ]);
  });

  test('update replaces the entry with the same ID, in the same place', () {
    final repository = InMemoryMoodRepository(fixture);
    final changed = fixture.last.copyWith(note: 'Better than I thought');

    repository.update(changed);

    final stored = repository.getAll();
    expect(stored.map((entry) => entry.id), ['b', 'a']);
    expect(stored.last.note, 'Better than I thought');
  });

  test('update refuses an ID that is not stored', () {
    final repository = InMemoryMoodRepository(fixture);
    final unknown = MoodEntry(id: 'zzz', score: 5, createdAt: DateTime(2026));

    expect(() => repository.update(unknown), throwsArgumentError);
  });

  test('never changes the list it was given', () {
    final given = List.of(fixture);
    InMemoryMoodRepository(given).add(score: 3);

    expect(given, hasLength(2));
  });
}
