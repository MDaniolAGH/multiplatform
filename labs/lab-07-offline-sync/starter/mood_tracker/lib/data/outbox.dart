import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/mood_entry.dart';
import '../models/server_entry.dart';
import '../models/sync_status.dart';
import 'local_database.dart';
import 'sync_api.dart';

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

/// LAB 7, SUPPLIED: what `Outbox.summary` reads from the queue.
class OutboxSummary {
  const OutboxSummary({
    required this.waiting,
    required this.failed,
    required this.conflicts,
    this.latestFailure,
    this.latestFailureAt,
  });

  /// Operations not yet acknowledged by the server, in any state
  /// (`pending`, `syncing`, `failed` or `conflict`), of every account.
  final int waiting;

  /// Operations whose last attempt failed; they are sent again by the next
  /// sync, with the same operation IDs.
  final int failed;

  /// Operations the server refused with 409; they wait for a review.
  final int conflicts;

  /// Why the most recently attempted failed operation failed, or `null`.
  final String? latestFailure;

  /// When that attempt was made (UTC), or `null`.
  final DateTime? latestFailureAt;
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

  /// LAB 7, SUPPLIED: a summary of the whole queue on this device, read from
  /// the `outbox` table: how many operations are not yet acknowledged, how
  /// many failed, how many wait for a review, and the most recent failure.
  Future<OutboxSummary> summary() async {
    final counts = await _database.db.rawQuery(
      'SELECT status, COUNT(*) AS n FROM outbox GROUP BY status',
    );
    final byStatus = {
      for (final row in counts) row['status']! as String: row['n']! as int,
    };
    final latest = await _database.db.query(
      'outbox',
      columns: ['last_error', 'last_attempt_at'],
      where: 'status = ?',
      whereArgs: [SyncStatus.failed.name],
      orderBy: 'last_attempt_at DESC',
      limit: 1,
    );
    final failedAt = latest.isEmpty
        ? null
        : latest.single['last_attempt_at'] as int?;
    return OutboxSummary(
      waiting: byStatus.values.fold(0, (sum, count) => sum + count),
      failed: byStatus[SyncStatus.failed.name] ?? 0,
      conflicts: byStatus[SyncStatus.conflict.name] ?? 0,
      latestFailure: latest.isEmpty
          ? null
          : latest.single['last_error'] as String?,
      latestFailureAt: failedAt == null ? null : fromStoredTime(failedAt),
    );
  }

  // -------------------------------------------------------------------
  // Sending (used by SyncWorker). Every method is one transaction that
  // changes the operation and the entry's status together.
  // -------------------------------------------------------------------

  /// The next operation to send for the account [ownerUserId], in queue
  /// order, or `null` when there is none.
  ///
  /// The operations of one entry are sent strictly in order, so this skips
  /// every operation of an entry in [held] (it failed or conflicted in this
  /// run), and every operation behind one of the same entry that is in
  /// conflict. Operations of other accounts wait until their owner signs in.
  Future<OutboxOperation?> nextToSend(
    int ownerUserId, {
    Set<String> held = const {},
  }) async {
    final rows = await _database.db.rawQuery(
      '$_selectOperations WHERE o.owner_user_id = ? ORDER BY o.seq',
      [ownerUserId],
    );
    final waiting = {...held};
    for (final row in rows) {
      final operation = _decode(row);
      if (waiting.contains(operation.entryId)) continue;
      if (operation.status == SyncStatus.pending ||
          operation.status == SyncStatus.failed) {
        return operation; // a failed one is sent again, with the same ID
      }
      // In conflict: it waits for the user, and so does every later
      // operation of the same entry.
      waiting.add(operation.entryId);
    }
    return null;
  }

  /// The revision the next operation of the entry [entryId] is based on: the
  /// one the server last acknowledged (or, after Keep mine, the server's
  /// revision from the conflict), or `null` when there is none yet (the
  /// operation is a create). Read just before sending, not when the
  /// operation was queued.
  Future<int?> acknowledgedRevision(String entryId) async {
    final rows = await _database.db.query(
      'entry_sync',
      columns: ['revision'],
      where: 'entry_id = ?',
      whereArgs: [entryId],
    );
    return rows.single['revision'] as int?;
  }

  /// [operation] is about to be sent. Stored before the request leaves, so a
  /// restart in the middle of the send finds it (see [recoverInterrupted]).
  Future<void> markSyncing(OutboxOperation operation, DateTime now) {
    return _database.db.transaction((txn) async {
      await txn.rawUpdate(
        'UPDATE outbox SET status = ?, attempts = attempts + 1, '
        'last_attempt_at = ? WHERE operation_id = ?',
        [SyncStatus.syncing.name, toStoredTime(now), operation.operationId],
      );
      await _setEntryStatus(txn, operation.entryId, SyncStatus.syncing);
    });
  }

  /// The server acknowledged [sent] with [acknowledgement] (200 or 201): the
  /// entry is now on the server, so its queued operations are done, and the
  /// entry is synced at its current generation.
  Future<void> acknowledge(OutboxOperation sent, ServerEntry acknowledgement) {
    return _database.db.transaction((txn) async {
      await txn.delete(
        'outbox',
        where: 'entry_id = ?',
        whereArgs: [sent.entryId],
      );
      final rows = await txn.query(
        'entry_sync',
        columns: ['generation'],
        where: 'entry_id = ?',
        whereArgs: [sent.entryId],
      );
      final currentGeneration = rows.single['generation']! as int;
      final syncedGeneration = currentGeneration;
      await txn.update(
        'entry_sync',
        {
          'server_id': acknowledgement.id,
          'revision': acknowledgement.revision,
          'synced_generation': syncedGeneration,
          'status':
              (syncedGeneration == currentGeneration
                      ? SyncStatus.synced
                      : SyncStatus.pending)
                  .name,
        },
        where: 'entry_id = ?',
        whereArgs: [sent.entryId],
      );
    });
  }

  /// Sending [operation] failed, or the server refused it, for [reason]. It
  /// stays in the queue with the same operation ID, to be sent again.
  Future<void> markFailed(OutboxOperation operation, String reason) {
    return _database.db.transaction((txn) async {
      await txn.update(
        'outbox',
        {'status': SyncStatus.failed.name, 'last_error': reason},
        where: 'operation_id = ?',
        whereArgs: [operation.operationId],
      );
      await _setEntryStatus(txn, operation.entryId, SyncStatus.failed);
    });
  }

  /// The server refused the token (401) and applied nothing: [operation]
  /// waits, unchanged and with the same ID, for the next sync.
  Future<void> markPending(OutboxOperation operation) {
    return _database.db.transaction((txn) async {
      await txn.update(
        'outbox',
        {'status': SyncStatus.pending.name},
        where: 'operation_id = ?',
        whereArgs: [operation.operationId],
      );
      await _setEntryStatus(txn, operation.entryId, SyncStatus.pending);
    });
  }

  /// The server holds a newer revision ([serverEntry], from the 409) and
  /// applied nothing. The local change is kept; it and every later change
  /// of the entry wait until the user has reviewed both versions.
  Future<void> markConflict(
    OutboxOperation operation,
    ServerEntry serverEntry,
  ) {
    return _database.db.transaction((txn) async {
      await txn.update(
        'outbox',
        {
          'status': SyncStatus.conflict.name,
          'last_error': 'Changed on another device.',
          'conflict_json': jsonEncode(encodeServerEntry(serverEntry)),
        },
        where: 'operation_id = ?',
        whereArgs: [operation.operationId],
      );
      await _setEntryStatus(txn, operation.entryId, SyncStatus.conflict);
    });
  }

  /// At startup: operations left in `syncing` were interrupted (the app was
  /// stopped during a send). The server may or may not have applied them, so
  /// they go back to `pending` with the same operation IDs. Sending one again
  /// applies it once, or returns the stored acknowledgement when the first
  /// send was applied; any other answer (a 409, a 401) is handled as usual.
  Future<int> recoverInterrupted() {
    return _database.db.transaction((txn) async {
      final count = await txn.update(
        'outbox',
        {'status': SyncStatus.pending.name},
        where: 'status = ?',
        whereArgs: [SyncStatus.syncing.name],
      );
      await txn.update(
        'entry_sync',
        {'status': SyncStatus.pending.name},
        where: 'status = ?',
        whereArgs: [SyncStatus.syncing.name],
      );
      return count;
    });
  }

  // -------------------------------------------------------------------
  // Resolving a conflict (the review on the detail screen)
  // -------------------------------------------------------------------

  /// Keeps this device's version of the entry [entryId] after a conflict.
  ///
  /// Every unsent operation of the entry (the refused one and those waiting
  /// behind it) is replaced by ONE new operation, with a new operation ID,
  /// that carries the current local content and is based on the server's
  /// revision. Sending it replaces the server's version.
  Future<void> keepMine(String entryId) {
    return _database.db.transaction((txn) async {
      final server = await _conflictVersion(txn, entryId);
      if (server == null) return;
      final rows = await txn.rawQuery(
        'SELECT e.score, e.note, e.created_at, e.owner_user_id, s.generation '
        'FROM mood_entries AS e JOIN entry_sync AS s ON s.entry_id = e.id '
        'WHERE e.id = ?',
        [entryId],
      );
      final row = rows.single;
      final current = MoodEntry(
        id: entryId,
        score: row['score']! as int,
        note: row['note'] as String?,
        createdAt: fromStoredTime(row['created_at']! as int),
      );
      await txn.delete('outbox', where: 'entry_id = ?', whereArgs: [entryId]);
      await enqueue(
        txn,
        current,
        ownerUserId: row['owner_user_id']! as int,
        generation: row['generation']! as int,
      );
      await txn.update(
        'entry_sync',
        {
          'server_id': server.id,
          'revision': server.revision, // the base of the new operation
          'status': SyncStatus.pending.name,
        },
        where: 'entry_id = ?',
        whereArgs: [entryId],
      );
    });
  }

  /// Takes the server's version of the entry [entryId] after a conflict:
  /// the local changes that were not sent are dropped, by the user's choice.
  Future<void> useServerVersion(String entryId) {
    return _database.db.transaction((txn) async {
      final server = await _conflictVersion(txn, entryId);
      if (server == null) return;
      await txn.delete('outbox', where: 'entry_id = ?', whereArgs: [entryId]);
      await txn.update(
        'mood_entries',
        {'score': server.score, 'note': server.note},
        where: 'id = ?',
        whereArgs: [entryId],
      );
      // A new local version, which is exactly the server's.
      await txn.rawUpdate(
        'UPDATE entry_sync SET generation = generation + 1, '
        'synced_generation = generation + 1, server_id = ?, revision = ?, '
        'status = ? WHERE entry_id = ?',
        [server.id, server.revision, SyncStatus.synced.name, entryId],
      );
    });
  }

  /// The server's version stored with the entry's conflict, if there is one.
  Future<ServerEntry?> _conflictVersion(Transaction txn, String entryId) async {
    final rows = await txn.query(
      'outbox',
      columns: ['conflict_json'],
      where: 'entry_id = ? AND status = ?',
      whereArgs: [entryId, SyncStatus.conflict.name],
      orderBy: 'seq',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return decodeServerEntry(
      jsonDecode(rows.single['conflict_json']! as String),
    );
  }

  Future<void> _setEntryStatus(
    Transaction txn,
    String entryId,
    SyncStatus status,
  ) => txn.update(
    'entry_sync',
    {'status': status.name},
    where: 'entry_id = ?',
    whereArgs: [entryId],
  );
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
