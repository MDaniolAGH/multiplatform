/// An entry as the sync route of the server sends it
/// (`PUT /moods/by-client-id/{client_id}`): the acknowledgement of an applied
/// operation (200 or 201), or, in a 409, the server's current version.
///
/// ```json
/// {"id": 12, "client_id": "0e7a1d2c-…", "revision": 1,
///  "operation_id": "6f1c2a8e-…", "score": 7, "note": "…",
///  "created_at": "2026-12-10T07:45:00Z"}
/// ```
class ServerEntry {
  const ServerEntry({
    required this.id,
    required this.clientId,
    required this.revision,
    required this.operationId,
    required this.score,
    required this.note,
    required this.createdAt,
  });

  /// The server's integer ID of the entry.
  final int id;

  /// The entry's UUID: the same as `MoodEntry.id` on this device.
  final String clientId;

  /// The server's version counter of the entry: 1 when created, plus 1 for
  /// every applied change.
  final int revision;

  /// The operation that produced this revision. In an acknowledgement it is
  /// the operation that was sent. In a 409 it may be `null`: the revision
  /// then came from `POST /moods`, `PUT /moods/{id}` or the seed script.
  final String? operationId;

  final int score;
  final String? note;

  /// When the user recorded the entry, in UTC.
  final DateTime createdAt;
}
