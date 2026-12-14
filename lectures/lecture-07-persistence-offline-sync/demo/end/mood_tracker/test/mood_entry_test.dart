import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/models/mood_entry.dart';

/// Five invented entries with the scores 8, 4, 6, 9 and 7, newest first.
final entries = [
  for (final (index, score) in [8, 4, 6, 9, 7].indexed)
    MoodEntry(
      id: '${5 - index}',
      score: score,
      createdAt: DateTime.utc(2026, 10, 23 - index, 17, 45),
    ),
];

void main() {
  group('averageScore', () {
    test('is null when there are no entries', () {
      expect(averageScore([]), isNull);
    });

    test('is the mean of all scores', () {
      expect(averageScore(entries), closeTo(6.8, 1e-9));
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

  group('findEntry', () {
    test('finds an entry by its ID', () {
      expect(findEntry(entries, '2')?.score, 9);
    });

    test('is null for an ID that no entry has', () {
      expect(findEntry(entries, 'no-such-entry'), isNull);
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

    test('changes the score too when given one', () {
      final copy = original.copyWith(score: 9, note: 'After');

      expect((copy.score, copy.note), (9, 'After'));
      expect((copy.id, copy.createdAt), (original.id, original.createdAt));
    });
  });
}
