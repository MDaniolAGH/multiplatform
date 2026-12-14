import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

/// Selects the SQLite implementation for this platform. Call it once in
/// `main`, before opening the database.
///
/// The `sqflite` plugin works on Android, iOS and macOS and sets
/// `databaseFactory` itself. Windows and Linux have no plugin: there the
/// `sqflite_common_ffi` package takes over (`sqfliteFfiInit()` and
/// `databaseFactory = databaseFactoryFfi`). The platform test uses
/// `defaultTargetPlatform`, not `dart:io`, so this file has no `dart:io`
/// import. The web is not a target of this app: `main` refuses to start there.
///
/// Limitation: with ffi, the database file is in
/// `.dart_tool/sqflite_common_ffi/databases` of the folder the app was
/// started from. That is fine for `flutter run`, not for an installed
/// desktop app (which would set a folder with `path_provider`).
void useFfiOnWindowsAndLinux() {
  if (kIsWeb) return;
  if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}

/// The Mood Tracker database on this device: one SQLite file, opened once at
/// startup and kept open while the app runs.
///
/// A plain SQLite file is not encrypted. Anyone who gets the file (a backup
/// of the phone, for example) can read the notes in it. The course data is
/// synthetic; real mood notes would need encryption or less data on the
/// device (Lecture 7, "Data at rest").
class LocalDatabase {
  LocalDatabase._(this.db);

  /// The open database. The repository and the outbox use it; no other code.
  final Database db;

  /// The newest schema version. A schema change adds one step to
  /// [migrations] and increases this number by one.
  static const schemaVersion = 2;

  /// Opens (or creates) the database at [path] with [factory] and brings it
  /// to [version], running the missing steps of [migrations].
  ///
  /// A relative [path], such as `mood_tracker.db`, is relative to the
  /// factory's databases folder: on Android `/data/data/<package>/databases`,
  /// on iOS and macOS the app's Documents folder. Tests pass their own
  /// factory and a temporary file. [version] is only lowered by the
  /// migration test, to create a database as an older app version did.
  static Future<LocalDatabase> open(
    DatabaseFactory factory,
    String path, {
    int version = schemaVersion,
  }) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: version,
        // Runs at every open, before anything else: SQLite checks the
        // REFERENCES clauses only when foreign keys are switched on.
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        // No onCreate on purpose: sqflite then calls onUpgrade from version
        // 0 for a new database, so a new install and an update of an old one
        // run exactly the same steps and end with the same schema.
        onUpgrade: (db, oldVersion, newVersion) =>
            migrate(db, oldVersion, newVersion),
        // A database written by a NEWER app version (a later lecture) is
        // refused instead of being silently "downgraded".
        onDowngrade: onDatabaseVersionChangeError,
      ),
    );
    return LocalDatabase._(db);
  }

  Future<void> close() => db.close();
}

/// The schema, as the steps that build it. Step n turns version n - 1 into
/// version n. A step that has shipped is never changed: a schema change is a
/// new step, so every existing database can catch up.
const List<List<String>> migrations = [
  // Version 1: a local journal, as an earlier app version stored it. It has
  // only the content of each entry: no account and no sync.
  [
    '''
    CREATE TABLE mood_entries (
      id TEXT PRIMARY KEY NOT NULL,
      score INTEGER NOT NULL CHECK (score BETWEEN 1 AND 10),
      note TEXT,
      created_at INTEGER NOT NULL
    )''',
  ],
  // Version 2: accounts and synchronisation (Lecture 7).
  [
    // The account an entry belongs to. Existing rows get NULL: they were
    // recorded without an account, so they stay on this device.
    'ALTER TABLE mood_entries ADD COLUMN owner_user_id INTEGER',
    // Sync metadata, one row per entry, apart from the content.
    '''
    CREATE TABLE entry_sync (
      entry_id TEXT PRIMARY KEY NOT NULL
        REFERENCES mood_entries (id) ON DELETE CASCADE,
      status TEXT NOT NULL,
      generation INTEGER NOT NULL,
      synced_generation INTEGER NOT NULL,
      server_id INTEGER,
      revision INTEGER
    )''',
    // Every existing entry: version 1 of its content, never sent.
    '''
    INSERT INTO entry_sync (entry_id, status, generation, synced_generation)
    SELECT id, 'localOnly', 1, 0 FROM mood_entries''',
    // The durable queue of operations still to send, in queue order (seq).
    '''
    CREATE TABLE outbox (
      seq INTEGER PRIMARY KEY,
      operation_id TEXT NOT NULL UNIQUE,
      entry_id TEXT NOT NULL REFERENCES mood_entries (id) ON DELETE CASCADE,
      owner_user_id INTEGER NOT NULL,
      generation INTEGER NOT NULL,
      score INTEGER NOT NULL,
      note TEXT,
      status TEXT NOT NULL,
      attempts INTEGER NOT NULL DEFAULT 0,
      last_attempt_at INTEGER,
      last_error TEXT,
      conflict_json TEXT
    )''',
    'CREATE INDEX outbox_by_entry ON outbox (entry_id)',
  ],
];

/// Brings [db] from [fromVersion] to [toVersion], one step at a time. sqflite
/// runs it inside a transaction: if a step fails, nothing is changed and the
/// version stays the same.
Future<void> migrate(
  DatabaseExecutor db,
  int fromVersion,
  int toVersion,
) async {
  for (var version = fromVersion + 1; version <= toVersion; version++) {
    for (final statement in migrations[version - 1]) {
      await db.execute(statement);
    }
  }
}

/// How times are stored: an INTEGER, microseconds since 1970-01-01 in UTC.
/// It sorts correctly and has no time zone to lose.
int toStoredTime(DateTime time) => time.toUtc().microsecondsSinceEpoch;

/// The UTC time stored by [toStoredTime].
DateTime fromStoredTime(int microseconds) =>
    DateTime.fromMicrosecondsSinceEpoch(microseconds, isUtc: true);
