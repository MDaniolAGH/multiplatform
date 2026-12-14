import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/models/mood_entry.dart';
import 'package:mood_tracker/widgets/mood_entry_form.dart';

void main() {
  group('validateScore', () {
    test('rejects a missing score', () {
      expect(validateScore(null), isNotNull);
    });

    test('accepts the lowest and highest scores', () {
      expect(validateScore(1), isNull);
      expect(validateScore(10), isNull);
    });
  });

  group('validateNote', () {
    test('accepts no note at all', () {
      expect(validateNote(null), isNull);
      expect(validateNote(''), isNull);
    });

    test('accepts a note of exactly the maximum length', () {
      expect(validateNote('a' * maxNoteLength), isNull);
    });

    test('rejects a note one character over the maximum', () {
      expect(validateNote('a' * (maxNoteLength + 1)), isNotNull);
    });

    test('ignores surrounding whitespace, which is not saved', () {
      expect(validateNote('  ${'a' * maxNoteLength}  '), isNull);
    });
  });
}
