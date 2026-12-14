import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/local_entry.dart';
import '../models/mood_entry.dart';
import '../models/sync_status.dart';
import 'local_database.dart';
import 'mood_repository.dart';
import 'outbox.dart';
import 'sync_api.dart';

/// A [MoodRepository] that keeps the entries in the SQLite database on this
/// device ([LocalDatabase]).
///
/// The content of an entry goes into `mood_entries`, its sync metadata into
/// `entry_sync`, and a change of an entry that has an owner also into the
/// [Outbox], the queue of changes to send. Every change writes all of them in
/// one transaction.
class SqliteMoodRepository implements MoodRepository {
  SqliteMoodRepository(
    this._database, {
    Outbox? outbox,
    String Function()? newEntryId,
    DateTime Function()? clock,
  }) : _outbox = outbox ?? Outbox(_database),
       _newEntryId = newEntryId ?? const Uuid().v4,
       _clock = clock ?? DateTime.now;

  final LocalDatabase _database;
  final Outbox _outbox;

  /// Creates the UUID of a new entry; tests pass fixed IDs.
  final String Function() _newEntryId;

  /// Gives a new entry its creation time; tests pass a fixed clock.
  final DateTime Function() _clock;

  @override
  Future<List<LocalEntry>> getAll({required int? signedInUserId}) async {
    final rows = signedInUserId == null
        ? await _database.db.rawQuery('$_selectEntries $_newestFirst')
        : await _database.db.rawQuery(
            '$_selectEntries '
            'WHERE e.owner_user_id = ? OR e.owner_user_id IS NULL '
            '$_newestFirst',
            [signedInUserId],
          );
    return [for (final row in rows) _decode(row)];
  }

  @override
  Future<LocalEntry> add({
    required int score,
    String? note,
    required int? ownerUserId,
  }) async {
    final entry = MoodEntry(
      id: _newEntryId(),
      score: score,
      note: note,
      createdAt: _clock().toUtc(),
    );
    // One transaction: every row is stored, or none is.
    await _database.db.transaction((txn) async {
      await txn.insert('mood_entries', {
        'id': entry.id,
        'score': entry.score,
        'note': entry.note,
        'created_at': toStoredTime(entry.createdAt),
        'owner_user_id': ownerUserId,
      });
      await txn.insert('entry_sync', {
        'entry_id': entry.id,
        // Without an owner nothing is queued: the entry stays on the device.
        'status':
            (ownerUserId == null ? SyncStatus.localOnly : SyncStatus.pending)
                .name,
        'generation': 1,
        'synced_generation': 0,
      });
      if (ownerUserId != null) {
        // In the same transaction: the entry and its queued operation are
        // saved together, or not at all.
        await _outbox.enqueue(
          txn,
          entry,
          ownerUserId: ownerUserId,
          generation: 1,
        );
      }
    });
    return _readOne(_database.db, entry.id);
  }

  @override
  Future<LocalEntry> update(
    String id, {
    required int score,
    String? note,
  }) async {
    await _database.db.transaction((txn) async {
      final current = await _readOne(txn, id);
      // Saving without a change is not a new version.
      if (current.entry.score == score && current.entry.note == note) return;
      final edited = current.entry.copyWith(score: score, note: note);
      // A new version of the content: the generation goes up by one.
      final generation = current.sync.generation + 1;
      final owner = current.ownerUserId;
      await txn.update(
        'mood_entries',
        {'score': edited.score, 'note': edited.note},
        where: 'id = ?',
        whereArgs: [id],
      );
      await txn.update(
        'entry_sync',
        {
          'generation': generation,
          if (owner != null)
            'status': _statusAfterEdit(current.sync.status).name,
        },
        where: 'entry_id = ?',
        whereArgs: [id],
      );
      if (owner != null) {
        // A new operation with a new operation ID, carrying this generation.
        // An operation queued earlier keeps its own copy and its own ID.
        await _outbox.enqueue(
          txn,
          edited,
          ownerUserId: owner,
          generation: generation,
        );
      }
    });
    return _readOne(_database.db, id);
  }

  /// The entry [id], read with [executor] (the database, or the transaction
  /// that is running).
  Future<LocalEntry> _readOne(DatabaseExecutor executor, String id) async {
    final rows = await executor.rawQuery('$_selectEntries WHERE e.id = ?', [
      id,
    ]);
    if (rows.isEmpty) throw StateError('No entry with the ID $id');
    return _decode(rows.single);
  }
}

/// After a change is queued, the entry waits to sync, unless an earlier
/// change of it failed or is in conflict: that stays visible until the user
/// retries or reviews it.
SyncStatus _statusAfterEdit(SyncStatus current) => switch (current) {
  SyncStatus.failed || SyncStatus.conflict => current,
  _ => SyncStatus.pending,
};

/// An entry with its sync metadata, and, from the queue, the problem of its
/// oldest change that failed or was refused (if there is one).
const _selectEntries = '''
  SELECT e.id, e.score, e.note, e.created_at, e.owner_user_id,
         s.status, s.generation, s.synced_generation, s.server_id, s.revision,
         o.last_error, o.conflict_json
  FROM mood_entries AS e
  JOIN entry_sync AS s ON s.entry_id = e.id
  LEFT JOIN outbox AS o ON o.seq = (
    SELECT MIN(seq) FROM outbox
    WHERE entry_id = e.id AND status IN ('failed', 'conflict'))''';

const _newestFirst = 'ORDER BY e.created_at DESC, e.id';

LocalEntry _decode(Map<String, Object?> row) {
  final conflictJson = row['conflict_json'] as String?;
  return LocalEntry(
    entry: MoodEntry(
      id: row['id']! as String,
      score: row['score']! as int,
      note: row['note'] as String?,
      createdAt: fromStoredTime(row['created_at']! as int),
    ),
    ownerUserId: row['owner_user_id'] as int?,
    sync: EntrySync(
      status: SyncStatus.values.byName(row['status']! as String),
      generation: row['generation']! as int,
      syncedGeneration: row['synced_generation']! as int,
      serverId: row['server_id'] as int?,
      revision: row['revision'] as int?,
      problem: row['last_error'] as String?,
      serverVersion: conflictJson == null
          ? null
          : decodeServerEntry(jsonDecode(conflictJson)),
    ),
  );
}
