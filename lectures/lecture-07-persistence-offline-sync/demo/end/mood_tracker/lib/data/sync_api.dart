import '../models/api_exceptions.dart';
import '../models/server_entry.dart';
import 'api_client.dart';
import 'outbox.dart';

/// Sends queued operations to the sync route of mood-tracker-api:
/// `PUT /moods/by-client-id/{client_id}` (the backend README, "Offline sync").
///
/// The route is an idempotent create-or-update keyed by the entry's UUID.
/// Sending the same operation again (the same `operation_id`) returns the
/// first answer again and changes nothing, so an operation whose answer was
/// lost can be sent again safely.
class SyncApi {
  SyncApi(this._api);

  final ApiClient _api;

  /// Sends [operation] and returns the server's acknowledgement (200 when an
  /// existing entry was updated, 201 when it was created).
  ///
  /// [baseRevision] is `null` to create the entry, otherwise the revision
  /// this device last had acknowledged. The caller reads it just before
  /// sending, not when the operation was queued.
  ///
  /// Failures are [ApiException]s: [RevisionConflictException] for a 409
  /// (with the server's version), [UnauthorizedException] for a 401, and the
  /// failures every request can have (timeout, no connection, 4xx, 5xx).
  Future<ServerEntry> send(
    OutboxOperation operation, {
    required int? baseRevision,
    required String accessToken,
  }) async {
    final Object? json;
    try {
      json = await _api.putJson('/moods/by-client-id/${operation.entryId}', {
        'operation_id': operation.operationId,
        'base_revision': baseRevision,
        'score': operation.score,
        'note': operation.note,
        // Required to create, ignored by the server on updates. Always UTC
        // with Z: a time without an offset is rejected with 422.
        'created_at': operation.createdAt.toUtc().toIso8601String(),
      }, accessToken: accessToken);
    } on ConflictException catch (conflict) {
      throw RevisionConflictException(decodeConflict(conflict.detail));
    }
    final acknowledgement = decodeServerEntry(json);
    // The server answers a known operation ID with its stored answer. Make
    // sure that answer is about this operation and this entry.
    if (acknowledgement.clientId != operation.entryId ||
        acknowledgement.operationId != operation.operationId) {
      throw const MalformedResponseException(
        'the acknowledgement is for another operation',
      );
    }
    return acknowledgement;
  }
}

/// The server's entry in a 409 `revision_conflict` answer:
/// `{"code": "revision_conflict", "server_entry": {...}}`.
ServerEntry decodeConflict(Object? detail) {
  if (detail case {
    'code': 'revision_conflict',
    'server_entry': final Object? serverEntry,
  }) {
    return decodeServerEntry(serverEntry);
  }
  throw const MalformedResponseException('not a revision_conflict');
}

/// One entry from the sync route. `operation_id` may be `null` in a 409.
/// Anything that does not match is malformed: the app never guesses.
ServerEntry decodeServerEntry(Object? json) {
  return switch (json) {
    {
      'id': int id,
      'client_id': String clientId,
      'revision': int revision,
      'operation_id': String? operationId,
      'score': int score,
      'note': String? note,
      'created_at': String createdAt,
    }
        when score >= 1 && score <= 10 && revision >= 1 =>
      ServerEntry(
        id: id,
        clientId: clientId,
        revision: revision,
        operationId: operationId,
        score: score,
        note: note,
        createdAt: parseUtc(createdAt),
      ),
    _ => throw const MalformedResponseException('not a valid sync entry'),
  };
}

/// [entry] as the server sends it, to store a 409's server version.
Map<String, Object?> encodeServerEntry(ServerEntry entry) => {
  'id': entry.id,
  'client_id': entry.clientId,
  'revision': entry.revision,
  'operation_id': entry.operationId,
  'score': entry.score,
  'note': entry.note,
  'created_at': entry.createdAt.toUtc().toIso8601String(),
};

/// Parses a server time. The server always ends it with Z (UTC), and
/// `DateTime.parse` then returns a UTC `DateTime`. Without Z or an offset,
/// `DateTime.parse` would read the time as local time, so it is malformed.
DateTime parseUtc(String text) {
  final time = DateTime.tryParse(text);
  if (time == null || !time.isUtc) {
    throw const MalformedResponseException('created_at is not a UTC time');
  }
  return time;
}
