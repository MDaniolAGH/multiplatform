import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/mood_entry.dart';
import '../models/sync_status.dart';
import 'local_database.dart';

/// One queued change of one entry: a row of the `outbox` table.
///
/// It carries a copy of the content at the moment of the change (its
/// [generation]), so sending it again sends exactly the same request.
class OutboxOperation {
  const OutboxOperation({
    required this.seq,
    required this.operationId,
    required this.entryId,
    required this.ownerUserId,
    required this.generation,
    required this.score,
    required this.note,
    required this.createdAt,
    required this.status,
    required this.attempts,
    this.lastAttemptAt,
    this.lastError,
  });

  /// The position in the queue: operations are sent in this order.
  final int seq;

  /// A UUID chosen when the change was queued. Every resend of this
  /// operation uses it again, so the server can recognise a repeat.
  final String operationId;

  /// The entry's UUID (`MoodEntry.id`).
  final String entryId;

  /// The account that may send it: the owner of the entry.
  final int ownerUserId;

  /// The entry's local generation this operation carries.
  final int generation;

  final int score;
  final String? note;

  /// The entry's creation time (it never changes).
  final DateTime createdAt;

  /// `pending`, `syncing`, `failed` or `conflict`.
  final SyncStatus status;

  /// How many times it has been sent.
  final int attempts;

  final DateTime? lastAttemptAt;

  /// Why the last attempt failed, shown to the user.
  final String? lastError;
}

/// The durable queue of changes still to send to the server (the `outbox`
/// table).
///
/// An operation is queued in the same transaction that saves the change, so
/// both are stored or neither is. It leaves the queue only when the server
/// has acknowledged it.
class Outbox {
  Outbox(this._database, {String Function()? newOperationId})
    : _newOperationId = newOperationId ?? const Uuid().v4;

  final LocalDatabase _database;
  final String Function() _newOperationId;

  /// Queues the change of [entry] at [generation] as a new operation with a
  /// new operation ID, for the account [ownerUserId].
  ///
  /// It takes a [Transaction], not the database: call it inside the
  /// transaction that saves the change itself.
  Future<OutboxOperation> enqueue(
    Transaction txn,
    MoodEntry entry, {
    required int ownerUserId,
    required int generation,
  }) async {
    final operationId = _newOperationId();
    final seq = await txn.insert('outbox', {
      'operation_id': operationId,
      'entry_id': entry.id,
      'owner_user_id': ownerUserId,
      'generation': generation,
      'score': entry.score,
      'note': entry.note,
      'status': SyncStatus.pending.name,
    });
    return OutboxOperation(
      seq: seq,
      operationId: operationId,
      entryId: entry.id,
      ownerUserId: ownerUserId,
      generation: generation,
      score: entry.score,
      note: entry.note,
      createdAt: entry.createdAt,
      status: SyncStatus.pending,
      attempts: 0,
    );
  }

  /// Every queued operation, in queue order.
  Future<List<OutboxOperation>> operations() async {
    final rows = await _database.db.rawQuery('$_selectOperations ORDER BY seq');
    return [for (final row in rows) _decode(row)];
  }
}

/// The columns of an operation, with the entry's creation time.
const _selectOperations = '''
  SELECT o.*, e.created_at
  FROM outbox AS o JOIN mood_entries AS e ON e.id = o.entry_id''';

OutboxOperation _decode(Map<String, Object?> row) {
  final lastAttemptAt = row['last_attempt_at'] as int?;
  return OutboxOperation(
    seq: row['seq']! as int,
    operationId: row['operation_id']! as String,
    entryId: row['entry_id']! as String,
    ownerUserId: row['owner_user_id']! as int,
    generation: row['generation']! as int,
    score: row['score']! as int,
    note: row['note'] as String?,
    createdAt: fromStoredTime(row['created_at']! as int),
    status: SyncStatus.values.byName(row['status']! as String),
    attempts: row['attempts']! as int,
    lastAttemptAt: lastAttemptAt == null ? null : fromStoredTime(lastAttemptAt),
    lastError: row['last_error'] as String?,
  );
}
