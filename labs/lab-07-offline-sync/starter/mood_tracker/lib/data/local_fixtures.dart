import '../models/sync_status.dart';
import 'fake_mood_server.dart';
import 'local_database.dart';

/// Synthetic entries for the demo database (`lib/main_mock.dart`) and for
/// tests. Invented data, never real user data.
///
/// Every fixture entry has an explicit initial sync state:
///
/// | Entries | Owner | Status | Generation | Server |
/// |---|---|---|---|---|
/// | the five of [fakeServerEntries] (IDs `…0001` to `…0005`) | [FakeMoodServer.demoUserId] (1) | `synced` | 1, acknowledged 1 | server IDs 1–5, revision 1, also on the fake server |
/// | [recordedSignedOutId], "Recorded before signing in." | none | `localOnly` | 1, acknowledged 0 | not on the server, never sent |
///
/// The queue is empty.
Future<void> seedFixtures(LocalDatabase database) async {
  await database.db.transaction((txn) async {
    for (final server in fakeServerEntries) {
      final id = server['client_id']! as String;
      await txn.insert('mood_entries', {
        'id': id,
        'score': server['score'],
        'note': server['note'],
        'created_at': toStoredTime(
          DateTime.parse(server['created_at']! as String),
        ),
        'owner_user_id': FakeMoodServer.demoUserId,
      });
      await txn.insert('entry_sync', {
        'entry_id': id,
        'status': SyncStatus.synced.name,
        'generation': 1,
        'synced_generation': 1,
        'server_id': server['id'],
        'revision': server['revision'],
      });
    }
    await txn.insert('mood_entries', {
      'id': recordedSignedOutId,
      'score': 6,
      'note': 'Recorded before signing in.',
      'created_at': toStoredTime(DateTime.utc(2026, 10, 24, 7, 15)),
      'owner_user_id': null,
    });
    await txn.insert('entry_sync', {
      'entry_id': recordedSignedOutId,
      'status': SyncStatus.localOnly.name,
      'generation': 1,
      'synced_generation': 0,
    });
  });
}

/// The fixture entry that was recorded while nobody was signed in.
const recordedSignedOutId = 'c3d1e8a0-7b2f-4c6d-9e1a-5f4b3a2c1d0e';
