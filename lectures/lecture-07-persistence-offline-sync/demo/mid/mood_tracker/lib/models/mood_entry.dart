/// A single mood log entry: what the user recorded, and nothing else.
///
/// The class is immutable: every field is `final`. To change an entry, create
/// a new one, for example with [copyWith].
///
/// Whether the server has the entry is not part of the entry. That is sync
/// metadata (`EntrySync` in `local_entry.dart`), stored apart on purpose.
class MoodEntry {
  const MoodEntry({
    required this.id,
    required this.score,
    required this.createdAt,
    this.note,
  }) : assert(score >= 1 && score <= 10, 'score must be between 1 and 10');

  /// A stable identifier: a random UUID that this device creates when the
  /// entry is recorded, for example `6b0f4c1e-2d3a-4e5f-8a9b-000000000005`.
  ///
  /// It never changes. The local database, a link such as
  /// `/entries/<id>` and the server (as `client_id`) all name the entry with
  /// it, also before the server has seen the entry. The server's own integer
  /// ID is sync metadata (`EntrySync.serverId`).
  final String id;

  /// Mood score from 1 (worst) to 10 (best).
  final int score;

  /// Optional free-text note. `null` means the user wrote nothing.
  final String? note;

  /// When the user recorded the entry, in UTC.
  ///
  /// It stays the same when the entry is edited, and when the entry reaches
  /// the server later: the server stores this time, not the time of the
  /// upload.
  final DateTime createdAt;

  /// A copy of this entry with a new [note] (pass `null` to remove it) and,
  /// when given, a new [score].
  ///
  /// The ID and the creation time are copied unchanged, so the copy still
  /// describes the same moment.
  MoodEntry copyWith({int? score, required String? note}) {
    return MoodEntry(
      id: id,
      score: score ?? this.score,
      createdAt: createdAt,
      note: note,
    );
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
