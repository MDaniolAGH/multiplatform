/// A single mood log entry.
///
/// The class is immutable: every field is `final`. To change an entry, create
/// a new one, for example with [copyWith].
class MoodEntry {
  const MoodEntry({
    required this.id,
    required this.score,
    required this.createdAt,
    this.note,
  }) : assert(score >= 1 && score <= 10, 'score must be between 1 and 10');

  /// A stable identifier. It never changes, even when the note does, so a
  /// screen or a link can always find the same entry again.
  final String id;

  /// Mood score from 1 (worst) to 10 (best).
  final int score;

  /// Optional free-text note. `null` means the user wrote nothing.
  final String? note;

  /// When the entry was recorded.
  final DateTime createdAt;

  /// A copy of this entry with a different [note]; pass `null` to remove it.
  ///
  /// Only the note can change. The ID, the score and the creation time are
  /// copied unchanged, so the copy still describes the same moment.
  MoodEntry copyWith({required String? note}) {
    return MoodEntry(id: id, score: score, createdAt: createdAt, note: note);
  }
}

/// The entry in [entries] whose ID is [id], or `null` when there is none:
/// the link is wrong, or the entry was deleted.
MoodEntry? findEntry(List<MoodEntry> entries, String id) {
  for (final entry in entries) {
    if (entry.id == id) return entry;
  }
  return null;
}

/// The average score of [entries], or `null` when there are no entries.
double? averageScore(List<MoodEntry> entries) {
  if (entries.isEmpty) return null;
  final total = entries.fold<int>(0, (sum, entry) => sum + entry.score);
  return total / entries.length;
}

/// The longest note the backend accepts (`max_length=2000` in
/// `mood-tracker-api/app/schemas.py`). The app enforces the same limit so the
/// server never has to reject an entry the user thought was fine.
const int maxNoteLength = 2000;
