import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/sample_entries.dart';
import 'package:mood_tracker/models/mood_entry.dart';

void main() {
  group('averageScore', () {
    test('is null when there are no entries', () {
      expect(averageScore([]), isNull);
    });

    test('is the mean of all scores', () {
      // Sample scores: 8, 4, 6, 9, 7.
      expect(averageScore(sampleEntries), closeTo(6.8, 1e-9));
    });
  });

  test('rejects a score outside 1-10', () {
    expect(
      () => MoodEntry(id: 'x', score: 11, createdAt: DateTime(2026, 10, 1)),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () => MoodEntry(id: 'x', score: 0, createdAt: DateTime(2026, 10, 1)),
      throwsA(isA<AssertionError>()),
    );
  });

  test('every sample entry has its own ID', () {
    final ids = sampleEntries.map((entry) => entry.id).toSet();
    expect(ids, hasLength(sampleEntries.length));
  });

  group('findEntry', () {
    test('finds an entry by its ID', () {
      expect(findEntry(sampleEntries, 'sample-4')?.score, 9);
    });

    test('is null for an ID that no entry has', () {
      expect(findEntry(sampleEntries, 'no-such-entry'), isNull);
    });
  });

  group('copyWith', () {
    final original = MoodEntry(
      id: 'sample-9',
      score: 6,
      note: 'Before',
      createdAt: DateTime(2026, 11, 3, 8, 15),
    );

    test('changes the note and keeps the ID, score and time', () {
      final copy = original.copyWith(note: 'After');

      expect(copy.note, 'After');
      expect(copy.id, original.id);
      expect(copy.score, original.score);
      expect(copy.createdAt, original.createdAt);
      expect(original.note, 'Before'); // the original is untouched
    });

    test('removes the note when given null', () {
      expect(original.copyWith(note: null).note, isNull);
    });
  });
}
