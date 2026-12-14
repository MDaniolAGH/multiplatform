import 'mood_entry.dart';
import 'server_entry.dart';
import 'sync_status.dart';

/// An entry as this device stores it: the content the user recorded, the
/// account it belongs to, and what the device knows about the server's copy.
///
/// The three parts are kept apart on purpose, in the model as in the database
/// (`mood_entries` holds the content and the owner, `entry_sync` the sync
/// metadata): screens show [entry]; only the sync code reads or writes
/// [sync].
class LocalEntry {
  const LocalEntry({
    required this.entry,
    required this.ownerUserId,
    required this.sync,
  });

  /// What the user recorded.
  final MoodEntry entry;

  /// The server user ID of the account the entry belongs to (from
  /// `GET /auth/me` at the moment it was recorded), or `null` when it was
  /// recorded while nobody was signed in. An entry without an owner is never
  /// sent to the server, and nothing attaches it to the next account that
  /// signs in.
  final int? ownerUserId;

  /// Sync metadata. Never shown as content, never sent as content.
  final EntrySync sync;
}

/// What this device knows about the server's copy of one entry.
class EntrySync {
  const EntrySync({
    required this.status,
    required this.generation,
    required this.syncedGeneration,
    this.serverId,
    this.revision,
    this.problem,
    this.serverVersion,
  });

  final SyncStatus status;

  /// The local version of the content: 1 when the entry is recorded, plus 1
  /// for every change the user saves.
  final int generation;

  /// The newest [generation] the server has acknowledged; 0 until then.
  /// The entry is synced when it equals [generation].
  final int syncedGeneration;

  /// The server's integer ID, once the server has acknowledged the entry.
  final int? serverId;

  /// The server's revision from the last acknowledgement: the base of the
  /// next update. `null` until the server has acknowledged the entry.
  final int? revision;

  /// Why the oldest unsent change of the entry failed or was refused, read
  /// from the queue; `null` when nothing went wrong.
  final String? problem;

  /// After a conflict (409): the server's version, for the user to review.
  final ServerEntry? serverVersion;
}

/// Whether the user may change [local]: an entry without an owner always,
/// an entry of an account only while that account is signed in
/// ([signedInUserId]). Signed out, the entries of an account can be read
/// (the Lecture 7 simplification) but not changed.
bool canEdit(LocalEntry local, int? signedInUserId) =>
    local.ownerUserId == null || local.ownerUserId == signedInUserId;

/// The entry in [entries] whose ID is [id], or `null` when there is none.
LocalEntry? findLocalEntry(List<LocalEntry> entries, String id) {
  for (final local in entries) {
    if (local.entry.id == id) return local;
  }
  return null;
}
