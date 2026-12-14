# Lecture 7: Persistence and Offline Synchronization

<!-- glossary-skip: Provider, branch, Semantics, http, SQLite, sqflite, PUT, ISO 8601 -->

<div class="lab-meta" markdown>
<div class="lab-meta__row"><span class="lab-meta__label">Course</span> Multiplatform Mobile Software Engineering in Practice</div>
<div class="lab-meta__row"><span class="lab-meta__label">Duration</span> 90 min</div>
<div class="lab-meta__row"><span class="lab-meta__label">Prerequisites</span> Lecture 6: its end checkpoint is today's starting point (not the Lab 6 solution). Lab 7 follows this lecture in the same meeting</div>
</div>

<div class="grid cards" markdown>

- :material-target:{ .lg .middle } **Learning Outcomes**

    ---

    By the end of this lecture, you will be able to:

    - [ ] Explain why entries survive a restart (a database file, a schema version, a migration that keeps rows), and tell an entry's content apart from its sync status
    - [ ] Trace one local change and its queued operation through a single transaction, and say what happens if any step fails
    - [ ] Explain what the server must provide so that sending a change again is safe and an outdated change is caught
    - [ ] Review an acknowledgement guard, and check with the queue and the server's copy that an older acknowledgement cannot clear a newer edit

- :material-clock-outline:{ .lg .middle } **Programme (90 min)**

    ---

    | Section | Duration |
    |---------|----------|
    | 1. Today's target | 5 min |
    | 2. The starting model: what the phone stores | 10 min |
    | 3. Starter → mid: a restart, a transaction and a queue | 20 min |
    | 4. Saved on this device, or synced? | 10 min |
    | 5. Mid → end: sending the queue, with an agent review | 20 min |
    | 6. Stopped in the middle of a send | 11 min |
    | 7. Who can read the file? | 6 min |
    | 8. Recap and individual check | 8 min |

</div>


---

## Get the Code

Today's example lives in the course repository, in three complete projects. Lecture 7 starts from **Lecture 6's `end` checkpoint**, not from the Lab 6 solution: you do not need your Refresh button today.

| Folder | What it is |
|---|---|
| `lectures/lecture-07-persistence-offline-sync/demo/starter/mood_tracker` | **Start here.** Entries now live in a SQLite database on the device and survive a restart. Signed out, the app still works; signing in (the Lecture 6 login) gives new entries an owner. A prepared edit flow changes an entry's score and note. Prepared but not connected yet: the queue of changes to send, the sync client and the fake server's sync route. Nothing is sent |
| `lectures/lecture-07-persistence-offline-sync/demo/mid/mood_tracker` | After Section 3: saving a change also queues it, in the same transaction; every entry shows its sync status. Still nothing is sent |
| `lectures/lecture-07-persistence-offline-sync/demo/end/mood_tracker` | After Section 5: Sync now sends the queue; acknowledgements, failures, a 401 and conflicts are handled; an interrupted send is recovered at the next start; the tests that check all of it |

The projects ship without platform folders. Copy one out of the repository, outside any synced folder, and start the **Android emulator** first:

```bash
cp -r lectures/lecture-07-persistence-offline-sync/demo/starter/mood_tracker ~/flutter-work/l07
cd ~/flutter-work/l07
flutter create --platforms=android,ios .
flutter pub get
flutter test
flutter run -t lib/main_mock.dart --dart-define=MOCK_SIGNED_IN=true
```

Copy `demo/mid` and `demo/end` out the same way, each into its own folder (for example `~/flutter-work/l07-mid` and `~/flutter-work/l07-end`), and complete them with the same commands. All three use the same app ID and database file on the emulator, so switching checkpoints keeps the data; uninstall the app to start clean.

!!! warning "Flutter 3.50.2 or later is required"
    The projects need Dart 3.14.2 or later (`sdk: ^3.14.2` in `pubspec.yaml`), which comes with Flutter 3.50.2 and later; with an older Flutter, `flutter pub get` fails. Run `flutter upgrade` first (see [Getting Ready](../../resources/GETTING_READY.md), Step 3).

!!! warning "The first test run and the first build need the network"
    The `sqflite_common_ffi` package downloads a prebuilt SQLite the first time you run `flutter test` (for your computer) and the first time you build for Android. On the course authors' machine, the first Android build also installed an Android NDK and took almost three minutes; later builds took a few seconds. Run `flutter test` and one build at home, before the lab, not on a crowded classroom network.

### Where it runs

Lectures 5 and 6 ran in Chrome. **Lecture 7 does not run in Chrome**: the entries live in a SQLite database, and the `sqflite` package has no web support. Started in a browser, the app shows a message instead.

| Target | Status |
|---|---|
| Android emulator | **The default.** The course authors ran the app's storage and sync code on an API 36 emulator |
| iOS Simulator, macOS desktop | Supported by `sqflite`; not run by the course authors |
| Windows, Linux desktop | Pre-wired through `sqflite_common_ffi`; not run by the course authors. The database file then lands in `.dart_tool/sqflite_common_ffi/databases` of the project folder |
| Web (Chrome) | Not a target: the app explains this and stops |

### Demo data, or the real backend

**The default is the in-process fake server**, `lib/main_mock.dart`: no Python, no network and no host configuration. It is a controlled substitute for the course backend that answers the same contract; a "DEMO DATA" banner marks it, and a strip at the bottom shows how many entries the demo server holds. Any email and password log in, as the demo user. The demo server keeps its state across restarts of the app, like a real server would.

| Option | What it does |
|---|---|
| `--dart-define=MOCK_SIGNED_IN=true` | Starts signed in, skipping the login screen |
| `--dart-define=MOCK_SCENARIO=<name>` | Plays a scenario: `normal`, `offline`, `slow-sync`, `timeout-after-commit`, `expired-on-sync`, `server-error-on-sync`, `conflict`, `wrong-password` |
| `--dart-define=MOCK_RESET=true` | Deletes the demo data on the device and on the demo server, and starts again from the fixtures |

**The real backend is optional.** Start it with the commands in its README ([Setup](../../mood-tracker-api/README.md#setup); if an older database file is in the way, [Database schema changes](../../mood-tracker-api/README.md#database-schema-changes) explains the reset). The Android emulator then reaches your computer over plain HTTP at `10.0.2.2`, which Android blocks by default, so run a prepared script once, after `flutter create`:

```bash
dart run tool/configure_host.dart           # applies the settings
dart run tool/configure_host.dart --check   # only checks them
flutter run --dart-define-from-file=config/dev-android.json
```

```dart
// tool/configure_host.dart (lines 1–26), end checkpoint
// Host configuration for the OPTIONAL real-backend route (mood-tracker-api
// on this computer, over plain HTTP). The default demo, lib/main_mock.dart,
// needs none of it.
//
// The checkpoints ship without platform folders. After
//
//   flutter create --platforms=android,ios .
//
// run, in the project folder:
//
//   dart run tool/configure_host.dart           # applies the settings
//   dart run tool/configure_host.dart --check   # only checks them
//
// Both are safe to run again. The check exits with code 1 and says what is
// missing.
//
// What it does:
// - Android emulator (config/dev-android.json, http://10.0.2.2:8000): Android
//   blocks plain HTTP by default for apps that target Android 9 or newer. A
//   network security configuration in the DEBUG source set allows it for the
//   domain 10.0.2.2 only. A release build is never changed.
// - iOS Simulator (config/dev.json, http://localhost:8000): nothing to change;
//   use the name localhost, not 127.0.0.1. The check looks at config/dev.json.
// - macOS, only if a macos/ folder exists: a sandboxed app needs the
//   com.apple.security.network.client entitlement for any request; added to
//   both entitlements files.
```

The course authors checked the script on folders generated for Android, iOS and macOS, and then used the Android route on the emulator; the iOS Simulator and macOS routes were not run.

---

## 1. Today's Target (5 min)

In Lecture 6 every entry lived on the server, and without a network the app could show nothing. Now imagine recording a mood on the train, with no signal, then editing it, and the phone kills the app. Nothing may be lost, and when the network is back, the server must end up with exactly one entry, with the edit.

In class, the instructor runs `end` on the emulator with the demo server: records an entry, edits it, stops the app, starts it again, and taps **Sync now**.

??? question "What did the app have to remember while it was offline?"
    The entry itself, that it is not on the server yet, and the edit. A common answer is "the app keeps a copy of the server", but this app does the opposite: the phone's database is the source of truth, and the server receives what the phone queued. (The Lecture 7 app does not even read the server's list.)

---

## 2. The Starting Model: What the Phone Stores (10 min)

### One file, opened once

The entries are in one **SQLite** file on the device: a small database engine that keeps tables in a single file, with no server process. `main` opens it once at startup and keeps it open:

```dart
// lib/data/local_database.dart (lines 54–77), starter checkpoint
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
```

`main` passes the relative path `mood_tracker.db`, which `sqflite` places in the platform's databases folder; on Android that is the app's private `databases` folder.

### Version 1, then version 2

A database has a **schema**: which tables exist and which columns they have. The file stores a **schema version**, a number. When a new app version needs a different schema, it brings old files up to date with a **migration**: a step that turns version *n* − 1 into version *n* and keeps the rows that are already there. Here the earlier app version kept a simple journal (version 1); Lecture 7 adds accounts and synchronisation (version 2):

```dart
// lib/data/local_database.dart (lines 82–135), starter checkpoint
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
```

??? question "Trace it: a user of the version 1 app recorded three entries. The new app opens the same file and runs step 2. How many rows are in each of the three tables afterwards, and what owner, status and generation does each entry have? (2 minutes alone, then in pairs)"
    `mood_entries`: the same three rows, each with `owner_user_id` NULL (nobody was signed in when they were recorded). `entry_sync`: three rows, each `localOnly`, generation 1, synced generation 0. `outbox`: no rows. None of the three entries will ever be sent: without an owner, nothing queues them.

    A common misconception is that changing `onCreate` updates existing databases. `onCreate` runs only for a brand-new file, which is why this app has none: a new install runs the same steps from version 0 as an old file runs from version 1. The test "a version 1 database is migrated and keeps its rows" (in `test/local_database_test.dart`) checks the trace, and "a new install and an upgrade end with the same schema" checks the second point.

### Three ways to name an entry

In Lecture 5, entries had fixed IDs such as `sample-4`; in Lecture 6, the server's integer, such as `7`. Neither works offline: an entry recorded on the train needs a name before the server has seen it. So the phone now creates the ID itself, a **UUID**: a 128-bit random identifier written as 36 characters, such as `6b0f4c1e-2d3a-4e5f-8a9b-000000000005`, so unlikely to repeat that two phones can create IDs independently. The same UUID names the entry in the database, in links (`/entries/<uuid>`) and on the server (as `client_id`). The server's integer ID becomes **sync metadata**: something the phone learns from the server's answer and stores apart from the content.

Times follow the same rule as in Lecture 6, with one change in storage: `created_at` is the moment the user recorded the entry, stored as an integer (microseconds since 1970 in UTC), and the server keeps that time when the entry arrives later, instead of the moment of the upload.

### Whose entry is it?

After logging in, the app asks the server who is signed in (`GET /auth/me`) and gives every new entry that account's ID as its owner. An entry recorded while nobody is signed in has **no owner**: it stays on this device, is never sent, and nothing attaches it to the next account that signs in. Signed in, you see your account's entries and the unassigned ones; the list belongs to one account (`moodEntriesProvider(signedInUserId)`, an auto-dispose family), so after another account signs in, no frame shows the previous account's entries, the privacy rule from Lecture 6.

The login gate of Lecture 6 is gone: signed out, the history, the form and the detail all work, because the entries are on the phone. You sign in only to sync.

!!! warning "A teaching simplification until Lecture 10: one account per device"
    **Signed out, every entry on this device is readable,** including the entries of an account that is not signed in; only unassigned entries can be changed. On a shared phone this means that anyone who opens the app while nobody is signed in can read everyone's synced and unsynced notes. Do not use it that way with real data. Lecture 10 replaces this with entries locked per account and an explicit decision about unassigned entries.

### What the user wrote, and where it stands

Version 2 keeps three kinds of information in three tables: `mood_entries` holds what the user wrote and whose it is; `entry_sync` holds where each entry stands between the phone and the server; `outbox` holds the changes still to send. In Dart, `MoodEntry` is the content only, and the sync state is a separate value:

```dart
// lib/models/sync_status.dart (lines 1–29), end checkpoint
/// Where an entry stands between this device and the server.
///
/// This is transport state, not content: it is stored apart from the entry
/// (in the `entry_sync` table) and never sent to the server. The same values
/// describe a queued operation (in the `outbox` table): `pending`, `syncing`,
/// `failed` or `conflict`.
enum SyncStatus {
  /// Saved on this device and not queued. An entry recorded while nobody was
  /// signed in has no owner and stays like this: it is never sent.
  localOnly,

  /// A change is queued and waits for the next sync.
  pending,

  /// A change of this entry is being sent right now.
  syncing,

  /// The server has acknowledged the newest local version.
  synced,

  /// The last attempt failed: no answer in time, no connection, a server
  /// error (5xx), or a refusal such as 422. The change stays queued with the
  /// same operation ID.
  failed,

  /// The server holds a newer version (409). The local change is kept and
  /// waits until the user has reviewed both versions.
  conflict,
}
```

---

## 3. Starter → Mid: A Restart, a Transaction and a Queue (20 min)

### After a restart

The first change adds a test file, `test/restart_trace_test.dart`. Its first test records an entry while signed out, closes the database (as when the app is closed) and opens the same file again.

??? question "Predict: after reopening, which of these are the same as before: the ID, the note, the creation time, the status? (1 minute, alone)"
    All four. The ID is the same UUID, the note is unchanged, the creation time is the same instant (still UTC), and the status is still `localOnly`, with generation 1 and synced generation 0. Nothing about the entry lived only in memory.

```dart
// test/restart_trace_test.dart (lines 11–29), end checkpoint
  test('an entry recorded signed out is still there after a restart', () async {
    final path = newTestDatabasePath();
    final before = await reopenTestDatabase(path);
    final saved = await SqliteMoodRepository(before)
        .add(score: 7, note: 'Recorded on the train', ownerUserId: null);
    await before.close(); // the app is closed

    final after = await reopenTestDatabase(path); // and started again
    final entries = await SqliteMoodRepository(after)
        .getAll(signedInUserId: null);

    final local = entries.single;
    expect(local.entry.id, saved.entry.id); // the same UUID
    expect(local.entry.note, 'Recorded on the train');
    expect(local.entry.createdAt, saved.entry.createdAt); // still UTC
    expect(local.ownerUserId, isNull);
    expect(local.sync.status, SyncStatus.localOnly);
    expect((local.sync.generation, local.sync.syncedGeneration), (1, 0));
  });
```

The **generation** is the local version of an entry's content: 1 when it is recorded, plus 1 for every change the user saves. The **synced generation** is the newest one the server has acknowledged, 0 until then. The second test in the file edits an entry, restarts, and finds generation 2. These two numbers matter in Section 5.

### Saving a change and queuing it

In `starter`, saving an entry writes two rows:

```dart
// lib/data/sqlite_mood_repository.dart (lines 47–76), starter checkpoint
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
    // One transaction: both rows are stored, or neither is.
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
        'status': SyncStatus.localOnly.name,
        'generation': 1,
        'synced_generation': 0,
      });
    });
    return _readOne(_database.db, entry.id);
  }
```

A **transaction** groups several database writes so that they are stored together or not at all. If anything inside it throws, SQLite **rolls back**: the file is as if none of the writes had happened. Inside the callback, every write goes through `txn`, never through `db`: a call through `db` waits until the transaction has finished, while the transaction waits for that call, so neither ever finishes (the `sqflite` documentation warns about this deadlock).

The **outbox** is a table that works as a durable queue: each row is one **operation**, one change still to send. An operation has its own UUID (the **operation ID**), the generation it carries, and a copy of the score and note at that moment, so sending it again sends exactly the same request. `Outbox.enqueue(txn, …)` adds one; it takes a transaction on purpose.

??? question "Predict: `mid` adds one call, `_outbox.enqueue(...)`, for entries that have an owner. Should it go inside the transaction or after it? And if it throws, which rows of this save remain? (1 minute, alone)"
    Inside, using `txn`. If it throws, the whole transaction rolls back, and none of the three rows of this save remains: no entry, no sync row, no operation.

    Two `await`s in a row, outside a transaction, are not atomic: if the app is killed between them, the phone keeps an entry whose change is never queued, so it never reaches the server, and nobody notices.

The result in `mid`:

```dart
// lib/data/sqlite_mood_repository.dart (lines 53–95), mid checkpoint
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
```

A test proves the rollback on purpose. It makes every operation get the same operation ID, so the second save breaks the `UNIQUE` rule of `operation_id` inside its own transaction:

```dart
// test/outbox_test.dart (lines 36–58), mid checkpoint
  test('if queuing fails, the entry is not saved either', () async {
    final database = await openTestDatabase();
    // Every operation gets the same ID, so the second insert breaks the
    // UNIQUE rule of operation_id, inside the transaction of the save.
    final repository = SqliteMoodRepository(
      database,
      outbox: Outbox(
        database,
        newOperationId: () => '6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b',
      ),
    );
    await repository.add(score: 7, ownerUserId: 1);

    await expectLater(
      repository.add(score: 3, note: 'Never half saved', ownerUserId: 1),
      throwsA(anything),
    );

    // All or nothing: no entry, no sync row, no operation of the second save.
    expect(await database.db.query('mood_entries'), hasLength(1));
    expect(await database.db.query('entry_sync'), hasLength(1));
    expect(await database.db.query('outbox'), hasLength(1));
  });
```

Editing works the same way: `update` raises the generation by one and queues a **new** operation with a new operation ID that carries the new generation, in one transaction. An operation queued earlier keeps its own copy and its own ID; queued operations are never merged.

### What the screens show

Every card and the detail screen now show a small badge, read from `entry_sync`:

```dart
// lib/widgets/sync_status_badge.dart (lines 5–13), mid checkpoint
/// The words the app uses for each [SyncStatus].
String syncStatusLabel(SyncStatus status) => switch (status) {
  SyncStatus.localOnly => 'On this device only',
  SyncStatus.pending => 'Waiting to sync',
  SyncStatus.syncing => 'Syncing…',
  SyncStatus.synced => 'Synced',
  SyncStatus.failed => 'Sync failed',
  SyncStatus.conflict => 'Needs review',
};
```

Run `mid` with the demo data: signed in, a saved entry says "Waiting to sync"; signed out, "On this device only"; the fixtures say "Synced". Stop the app and start it again: the badges are the same. `mid` sends nothing yet.

---

## 4. Saved on This Device, or Synced? (10 min)

In `end`, a worker sends each queued operation to the server. The server answers with an **acknowledgement**: a message that says "I applied this operation; here is the entry's server ID and its new revision".

!!! question "Sketch: 4 minutes alone, then compare in pairs"
    Draw four boxes and the arrows between them: the **local save**, the **queued operation**, the **send** and the **acknowledgement**. Write in each box what it contains. Then mark the moment when "saved on this device" becomes true, and the moment when "synced" becomes true.

Compare your sketch with this one:

```mermaid
flowchart TD
  U["Save or edit"] --> T["One transaction on the phone:<br/>mood_entries, the content<br/>entry_sync, the status<br/>outbox, the operation: its ID,<br/>its generation and a copy"]
  T -->|"Sync now"| W["SyncWorker:<br/>one run at a time"]
  W -->|"PUT /moods/by-client-id/UUID<br/>operation ID, base revision"| API[("mood-tracker-api<br/>or the demo server")]
  API -.->|"acknowledgement:<br/>server ID, revision"| W
  W -.->|"remove the sent operation,<br/>record what was synced"| T
  style API fill:#0E749026,stroke:#0E7490
```

??? question "Where do the two facts become true?"
    **Saved on this device** becomes true when the transaction commits: from then on the change survives a crash or a restart. **Synced** becomes true only when the server acknowledges the operation that carries the newest generation of the entry.

    A common misconception is "a 200 means everything I have is on the server". A 200 or 201 acknowledges one operation, the one that was sent, carrying one generation. Anything the user saved after it was sent is not covered.

`mid`'s `ARCHITECTURE.md` describes the same path in its "Data flow" section.

---

## 5. Mid → End: Sending the Queue (20 min)

### The server's side of the deal

Sending later is only safe if the server cooperates. The course backend has one route for it, `PUT /moods/by-client-id/{client_id}`, described in full in the [backend README, "Offline sync"](../../mood-tracker-api/README.md#offline-sync-lecture-7). In short:

- The path names the entry by its UUID, so the same route creates the entry the first time and updates it afterwards.
- The body carries the operation ID. If the server has already applied that operation for this user, it returns the **stored acknowledgement**, the same answer as the first time, and changes nothing. That makes the request **idempotent**: sending it twice has the same effect as sending it once.
- Every entry on the server has a **revision**: a number that starts at 1 and goes up by one with each change the server applies. The body's `base_revision` says which revision this change was based on (`null` for a create). If the server's revision is different, someone else changed the entry in the meantime: the server answers **409 Conflict**, applies nothing, and sends its own version for the user to review.
- `created_at` is the moment the user recorded the entry; the server keeps it.

```dart
// lib/data/sync_api.dart (lines 33–46), end checkpoint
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
```

The fake server implements the same contract. The course authors ran the same 17 contract scenarios against both, and both passed.

### One worker, one run at a time

The prepared `SyncWorker` sends the queue when the user taps Sync now, in the foreground only, one operation at a time, in queue order:

```dart
// lib/data/sync_worker.dart (lines 59–80), end checkpoint
  /// Sends the queued operations of the user [userId] with [accessToken].
  ///
  /// [onUnauthorized] is called with the token when the server refuses it
  /// (401). [onProgress] is called whenever the state of an operation has
  /// changed, so that the screens can read the list again.
  ///
  /// A call while a run is in progress returns that run, with the token and
  /// the user it was started with. That is safe because the session changes
  /// during a run only through a 401, which stops the run.
  Future<SyncReport> run({
    required String accessToken,
    required int userId,
    required void Function(String token) onUnauthorized,
    void Function()? onProgress,
  }) {
    return _running ??= _run(
      accessToken,
      userId,
      onUnauthorized,
      onProgress,
    ).whenComplete(() => _running = null);
  }
```

`_running ??= …` makes the worker **serialized**: while a run is in progress, a second Sync now gets the same `Future` instead of starting a second run, so no operation is ever sent twice at the same time. Inside the run, each operation goes like this:

```dart
// lib/data/sync_worker.dart (lines 100–113), end checkpoint
      await _outbox.markSyncing(operation, _clock());
      onProgress?.call();
      // Read NOW, not when the operation was queued: if an earlier operation
      // of this entry was acknowledged a moment ago, this is its revision.
      final baseRevision = await _outbox.acknowledgedRevision(
        operation.entryId,
      );
      try {
        final acknowledgement = await _api.send(
          operation,
          baseRevision: baseRevision,
          accessToken: accessToken,
        );
        await _outbox.acknowledge(operation, acknowledgement);
```

The base revision is read just before sending. An edit queued while the entry's create was still on its way therefore goes out based on the revision that the create's acknowledgement brought back, not on "nothing".

### What an acknowledgement may clear

Here is the situation the whole design exists for:

| Moment | `outbox` | `entry_sync` of the entry |
|---|---|---|
| Operation A (generation 1) is being sent | A, `syncing` | generation 1, synced 0, `syncing` |
| The user saves an edit, B (generation 2) | A `syncing`, B `pending` | generation 2, synced 0 |
| A's acknowledgement arrives | B `pending` | generation 2, synced 1, `pending` |

A's acknowledgement covers what A carried, generation 1, and nothing newer. So only A leaves the queue, the synced generation becomes 1, and the entry stays pending because generation 2 exists. B keeps its own operation and reaches the server with the next send. This is the **generation guard**, the line written live in class:

```dart
// lib/data/outbox.dart (lines 183–222), end checkpoint
  /// The server acknowledged [sent] with [acknowledgement] (200 or 201).
  ///
  /// THE GENERATION GUARD. The acknowledgement covers the version this
  /// operation carried, generation `sent.generation`, and nothing newer:
  /// the user may have edited the entry while the request was on its way.
  /// So only this operation leaves the queue, the synced generation becomes
  /// `sent.generation`, and the entry is synced only if no newer version
  /// exists. A newer edit keeps its own operation and stays pending.
  Future<void> acknowledge(OutboxOperation sent, ServerEntry acknowledgement) {
    return _database.db.transaction((txn) async {
      await txn.delete(
        'outbox',
        where: 'operation_id = ?',
        whereArgs: [sent.operationId],
      );
      final rows = await txn.query(
        'entry_sync',
        columns: ['generation'],
        where: 'entry_id = ?',
        whereArgs: [sent.entryId],
      );
      final currentGeneration = rows.single['generation']! as int;
      final syncedGeneration = sent.generation;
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
```

Two details carry the guard: the delete is by `operation_id`, not by entry, and the synced generation is `sent.generation`, not the entry's current one. A test checks the durable rows directly:

```dart
// test/acknowledgement_guard_test.dart (lines 40–59), end checkpoint
  test('acknowledging A leaves a newer edit B pending', () async {
    final created = await repository.add(score: 4, note: 'A', ownerUserId: 1);
    final a = (await outbox.nextToSend(1))!;
    await outbox.markSyncing(a, DateTime.utc(2026, 12, 14, 9));
    // While A is on its way, the user saves generation 2 (B).
    await repository.update(created.entry.id, score: 6, note: 'B');

    await outbox.acknowledge(a, acknowledgementOf(a));

    final queue = await outbox.operations();
    expect(
      [for (final op in queue) (op.generation, op.note, op.status)],
      [(2, 'B', SyncStatus.pending)],
    );
    final local = (await repository.getAll(signedInUserId: 1)).single;
    expect(local.sync.status, SyncStatus.pending);
    expect((local.sync.generation, local.sync.syncedGeneration), (2, 1));
    // What the server acknowledged is remembered: B is based on revision 1.
    expect((local.sync.serverId, local.sync.revision), (1, 1));
  });
```

### Every answer has a rule

The worker's doc comment states what each answer does:

```dart
// lib/data/sync_worker.dart (lines 28–44), end checkpoint
/// PREPARED for Lecture 7: sends the queue to the server, one operation at a
/// time, in queue order, when the user asks for it (Sync now). It runs in
/// the foreground only: no background scheduling.
///
/// Serialized: while a run is in progress, another call does not start a
/// second run; it gets the result of the running one. Two runs could
/// otherwise send the same operation at the same time.
///
/// How each answer is handled:
///
/// | Answer | The operation | The run |
/// |---|---|---|
/// | 200 or 201 | leaves the queue; acknowledged for the generation it carried (`Outbox.acknowledge`) | continues |
/// | 401 | stays `pending`; the session ends | stops |
/// | 409 | `conflict`, with the server's version; later changes of the entry wait | continues with other entries |
/// | timeout, no connection, 5xx, an answer it cannot read | `failed`, same operation ID; the server may have applied it, so it is sent again later | stops |
/// | 404, 422, another 4xx | `failed`, with the reason; later changes of the entry wait | continues with other entries |
```

The states an entry moves through, with the answers that move it:

```mermaid
stateDiagram-v2
  [*] --> localOnly: saved signed out
  [*] --> pending: saved signed in
  pending --> syncing: Sync now
  syncing --> synced: acknowledged, newest generation
  syncing --> pending: 401
  syncing --> pending: acknowledged,<br/>older generation
  syncing --> failed: timeout, no connection, 5xx, 404, 422
  failed --> syncing: next Sync now
  syncing --> conflict: 409
  conflict --> pending: Keep mine
  conflict --> synced: Use the server's
  synced --> pending: edited
```

- **A timeout proves nothing.** The app stopped waiting; the server may have applied the operation. It stays queued as `failed` with the **same** operation ID, and the server answers the resend with its stored acknowledgement. The test below plays exactly that against the fake server.
- **A 401** leaves the operation `pending`, stops the run and ends the session, as in Lecture 6. The entries stay visible, the app bar offers **Sign in**, and after signing in, Sync now sends the work. Token lifetime is the server's setting, and the app has no refresh yet, so a long time offline usually ends with a 401 at the next sync.
- **A conflict (409)** holds the entry and every later change of it. The detail screen shows both versions: **Keep mine** replaces the queued changes with one new operation (a new operation ID, based on the server's revision), **Use the server's** takes the server's version.

!!! warning "A known limit: a refused change is held, with no way to discard it yet"
    When the server refuses a change with 404 or 422, the operation stays `failed` with the reason, and so does every later change of that entry. Every Sync now sends it again and gets the same refusal; there is no "discard this change" action in Lecture 7. With the app's own validation a 422 is practically impossible; a 404 can follow a reset of the server's database. A test pins this behaviour so that it cannot change unnoticed.

```dart
// test/sync_worker_test.dart (lines 64–87), end checkpoint
  test('timeout after commit: the resend gets the stored acknowledgement, '
      'and the server keeps one entry', () async {
    server.syncFailures.add(FakeFailure.noAnswerAfterApply);
    final local = await repository.add(score: 7, ownerUserId: demoUser);
    final queued = (await outbox.operations()).single;

    final first = await sync();

    // The server applied it, but the app could not know: no answer in time.
    expect(first.stoppedBy, isA<ApiTimeoutException>());
    expect(server.entriesOf(demoUser), hasLength(1));
    final failed = (await outbox.operations()).single;
    expect(failed.operationId, queued.operationId); // the same ID
    expect((failed.status, failed.attempts), (SyncStatus.failed, 1));
    expect(await statusOf(local.entry.id), SyncStatus.failed);

    final second = await sync();

    expect(second.sent, 1);
    expect(syncRequestsTo(server), 2);
    expect(server.entriesOf(demoUser), hasLength(1)); // not two
    expect(server.acknowledgementCount(demoUser), 1);
    expect(await statusOf(local.entry.id), SyncStatus.synced);
  });
```

Why not simply send a plain `POST /moods` again after a timeout? Because a `POST` is not idempotent: if the first one was applied, the second creates a duplicate. HTTP's own rules say a client should not repeat such a request automatically unless it knows the repeat is safe (RFC 9110, section 9.2.2). The operation ID is exactly what makes it safe here.

### Review an agent's fix (about 5 min)

The instructor shows a working copy of `end` with **one** change planted in `Outbox.acknowledge`, labelled as defective; the public `end` is not damaged. The task for the agent:

```text
Fix only the supplied acknowledgement-generation defect: an edit at
generation B occurs while generation A is being sent; acknowledging A must
leave B pending. Preserve the atomic queue, stable operation IDs, and server
replay contract. Check durable state and remote backend state. Do not merely
hide or reset the pending badge.
```

**Before the agent runs** (1 minute, no AI), write down the intended behaviour in one sentence and one check you would accept as evidence. Then compare with the example.

??? note "An example answer"
    After A is acknowledged, B is still queued with its own operation ID and the entry is pending; after the next sync, the server has B. Evidence: the rows in `outbox` and `entry_sync` (durable state) and the server's copy of the entry (remote state), not the badge alone.

By default the review uses a proposal **written in advance by the course authors**, in the form an agent's answer would take, and labelled as such; a live run is optional. Review it as you would review a live one:

1. Which files changed? Which of them did the task need?
2. Did the scope grow? Is any change outside `Outbox.acknowledge` justified by the task?
3. Does the explanation match the code? After A's acknowledgement, which rows are in `outbox` for the entry?
4. Which tests changed, and why? Does any change make a test weaker, or skip it?
5. What evidence supports accepting it: the durable state, the server's state, or only the badge?

??? question "What to look for"
    - **The `where` clause of the delete, and the generation it records.** Those two lines are the guard. A fix that changes what the badge says but still deletes by entry has hidden the defect, not fixed it: the badge says "Waiting to sync" while nothing is queued.
    - **Changes outside the method.** The task names one defect and says to preserve the queue, the operation IDs and the server's replay contract. A change to how the queue or the startup treats operations needs a reason from the task.
    - **Tests.** A removed `expect`, a new `skip:`, a test rewritten to match the new behaviour: each makes a green suite worth less. A test called "flaky" needs evidence that it is.
    - **Evidence.** Durable state (the queue rows) and remote state (the server ends with B), as the task asks.

    The course authors wrote a check from the task's requirements: `end` passes all 5 of its tests, the defective copy 2.


### Evidence: the tests in `end`

`end` adds four test files and a helper, all against the fake server or with no server:

- `test/acknowledgement_guard_test.dart` (3 tests): the guard, checked on the durable rows and on the server's copy.
- `test/sync_worker_test.dart` (15 tests): every answer in the table above, the serialized run, the owner rule, and the conflict review.
- `test/sync_flow_test.dart` (6 tests): the same through the screens: Sync now, Sign in after a 401, a timeout message, a conflict reviewed.
- `test/real_server_sync_test.dart` (5 tests) runs against the **real** backend and is skipped without a server address: `flutter test test/real_server_sync_test.dart --dart-define-from-file=config/dev.json`.

The tests against the fake show how the app handles answers you choose, including ones you cannot easily cause on a real server, such as a lost answer. The real-server tests show that the real server behaves as the app assumes. Report them separately.

---

## 6. Stopped in the Middle of a Send (11 min)

Run `end` on the emulator with the fake server, signed in, in the `slow-sync` scenario: the demo server applies each sync request at once but answers only after 8 seconds.

```bash
flutter run -t lib/main_mock.dart --dart-define=MOCK_SIGNED_IN=true --dart-define=MOCK_SCENARIO=slow-sync
```

Record an entry, tap Sync now, and stop the app within the 8 seconds (stop it from the IDE or the terminal). Before you start it again, write down alone:

1. Which status does the operation have in the database right now?
2. What should the app do with that operation at its next start: delete it, mark it failed, or something else? Why?
3. After the restart and Sync now, how many more entries will the demo server have than before you recorded this one?

??? question "What happens, and why"
    1. **`syncing`.** The worker stored that status before the request left (`markSyncing`), and the answer never arrived in this process. The server, meanwhile, had already applied the operation.
    2. **It waits again, unchanged.** At every start, `main` returns interrupted operations to `pending`, with the same operation IDs:

        ```dart
        // lib/main.dart (lines 38–40), end checkpoint
          // Operations left in "syncing" were interrupted when the app stopped: they
          // wait again, with the same operation IDs.
          await Outbox(database).recoverInterrupted();
        ```

        ```dart
        // lib/data/outbox.dart (lines 274–295), end checkpoint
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
        ```

    3. **Exactly one.** The resend carries the same operation ID; the demo server recognises it and returns its stored acknowledgement without applying it again. The strip goes up by one in total, not two.

    A common misconception is "the app should delete an interrupted operation to avoid duplicates". If the app was stopped before the request reached the server, deleting it loses the user's change for good, and if the request did reach the server, deleting is unnecessary: the server's replay rule already prevents the duplicate.

The same path was checked twice more. The test "a restart in the middle of a send: …" in `test/sync_worker_test.dart` closes and reopens a database file mid-send. And on the Android emulator, against the real backend, the course authors killed the app's process while the server had applied a send whose answer was lost: in the next process, the operation came back as `pending` with the same ID, the resend got the stored acknowledgement, and the server held 2 entries for that account, not 3.

---

## 7. Who Can Read the File? (6 min)

In class, the instructor runs a prepared command that copies the database file of a debug build off the emulator (with `adb`) and prints the notes with the `sqlite3` tool. On the course authors' run, it printed the notes in clear text, with their sync statuses and the queued operation: no app and no password were needed.

??? question "Who can read this file?"
    Anyone who gets a copy of it. The file is not encrypted; only the operating system's app sandbox keeps other apps out. A copy can leave the phone in several ways: a debug build lets developer tools copy it, as in class, and the phone's backups copy app data by default.

Facts to know about your own app:

- **Android Auto Backup** is on by default (`android:allowBackup` defaults to `true`) and includes the folder returned by `getDatabasePath()`, which is where `sqflite` keeps its databases on Android. The manifest that `flutter create` generates does not set `android:allowBackup`, and the installed debug app reported `ALLOW_BACKUP` on the course authors' emulator.
- **On iOS**, `sqflite` keeps its databases in the app's Documents folder, and iCloud Backup includes app data except the purgeable folders `/tmp` and `/Library/Caches`. Marking a file as excluded from backup is a request to the system.

Options, safer design first: **store less** on the phone; **encrypt at rest**, for example with `sqflite_sqlcipher` (a fork of `sqflite` with SQLCipher encryption; check its maintenance status), with the key in the platform's secure storage (Lecture 10); and **exclude** sensitive files from backups as an additional control. The course data is synthetic, so the teaching app keeps the file plain; real mood notes would not be acceptable that way.

The final project's gate includes **"no plaintext sensitive data"**. If your data inventory ([Launch guide, section 2](../../guides/launch/README.md#data)) marks locally stored data as sensitive, encrypt it at rest or do not store it on the device; excluding it from backups alone does not meet the rule. The Launch guide's [section 3](../../guides/launch/README.md#risk) lists the matching MASVS-STORAGE checks, and OWASP's weakness catalogue names the backup risk "Sensitive Data Not Excluded From Backup" (MASWE-0006).

---

## 8. Recap and Individual Check (8 min)

Answer these three questions alone, on paper, without generative AI; the documentation and the code are allowed. This page does not give the answers: check yours against Sections 2, 5 and 6 and the code, then compare with a partner.

1. Where is an entry's sync status stored, and why not in `MoodEntry`?
2. Sync now times out after 10 seconds. Does that prove the server rejected the entry? What does the app do, and why is sending it again safe?
3. Operation A (generation 1) is being sent; the user saves generation 2. A's acknowledgement arrives. What may it clear, and what must stay?

### Next

- **Lab 7 (straight after this lecture):** add a **pending-work indicator** to the history (how many changes wait to sync, the latest failure, "Sign in to sync") with a Retry that uses the same worker, and fix a defect planted in the acknowledgement guard. You start from a prepared copy of `end` on the fake server, on the Android emulator; no backend is needed. Details: [Lab 7](../../labs/lab-07-offline-sync/README.md).
- **Lecture 8: device capabilities and platform integration.** It adds device-only data to this database, with a migration to version 3.

---

## Team Project: Sprint 3

This adds the persistence part to the sprint 3 section of [Lecture 6](../lecture-06-async-http-apis/README.md#team-project-sprint-3). In your own product (not the Mood Tracker):

- **The minimum:** durable local storage with a schema version and at least one tested migration. A test should show that a new database and an upgraded one end with the same schema, and that the upgrade keeps existing rows.
- **An outbox is optional.** It only works if your backend provides operation IDs and revision checks. The course backend does (`PUT /moods/by-client-id/{client_id}` is the model). Firebase and Supabase have their own offline behaviour: check in the documentation of the SDK you chose what it actually provides offline, rather than assuming it, and record it in `ARCHITECTURE.md`.
- **Data at rest:** if your data inventory marks locally stored data as sensitive, encrypt it at rest or do not store it on the device; excluding it from backups alone does not meet the gate.
- Update `AGENTS.md` and `ARCHITECTURE.md` in the same pull request as the code, using the templates in Section 7 of the [Agentic SDLC guide](../../guides/agentic-sdlc/README.md#7-templates).

---

## Quick Quiz

<quiz>
Version 3 of a recipe app needs a new column in a table that already exists on users' phones. Where does the change go?

- [ ] Into the version 1 `CREATE TABLE` statement, since that defines the table
- [x] Into a new migration step for version 3, with the schema version raised to 3
- [ ] Into `onCreate`, which runs when the new app version starts
- [ ] Into a startup routine that deletes the old file and creates a new one
</quiz>

<quiz>
A to-do app writes a task row and a history row inside one transaction. The second insert fails. What is in the database afterwards?

- [ ] The task row, because it was written first
- [ ] The history row only, because it failed last
- [ ] Both rows, with the second one marked as failed
- [x] Neither row: the whole transaction was rolled back
</quiz>

<quiz>
A request timed out, and the client cannot know whether the server applied it. Which request can it safely send again?

- [x] One that carries an operation ID the server remembers with its answer
- [ ] A plain POST that creates a row, as long as the network is back
- [ ] Any request, because a timeout means the server never received it
- [ ] Only a request whose first answer was a 409
</quiz>

<quiz>
During a sync, the server answers 401 for a queued operation. What should happen to it?

- [ ] It is deleted, because the server refused it
- [ ] It is marked failed and sent again at once
- [x] It stays pending until the user signs in and syncs again
- [ ] It is sent with the next account that signs in
</quiz>

<quiz>
Device A synced an entry, so the server holds revision 2. Device B, still based on revision 1, sends its own edit. What does the server answer?

- [ ] 200, and B's edit replaces A's
- [x] 409 with its own version, and it applies nothing
- [ ] 404, because revision 1 no longer exists
- [ ] 201, and a second copy of the entry is created
</quiz>

<quiz>
A team stores health notes in a plain SQLite file and excludes the file from backups. Does that meet "no plaintext sensitive data"?

- [ ] Yes: without backups, the file never leaves the phone
- [ ] Yes: only the app itself can open its private folder
- [ ] It depends on whether the phone has a screen lock
- [x] No: the notes are still plaintext; encrypt them or keep them off the device
</quiz>

---

## Further Reading

- [Mood Tracker API, "Offline sync"](../../mood-tracker-api/README.md#offline-sync-lecture-7): the sync route's request, processing order and answers.
- [Flutter: Offline-first support](https://docs.flutter.dev/app-architecture/design-patterns/offline-first): the same idea in Flutter's architecture guide, with a synchronisation flag instead of a queue.
- [sqflite: opening a database](https://github.com/tekartik/sqflite/blob/master/sqflite/doc/opening_db.md): where the file lives, versions and `onUpgrade`.
- [Launch guide](../../guides/launch/README.md): the data inventory and the storage checks for your team.

## Code and Verification

The code on this page is quoted from the `demo/starter`, `demo/mid` and `demo/end` projects; each excerpt names its file and lines. There are no screenshots: the app's interface was not driven on the emulator, and the web, where earlier screenshots were taken, is not a target.

Checked with **Flutter 3.50.3 / Dart 3.14.3**, with sqflite 2.4.7, sqflite_common_ffi 2.4.8 (SQLite 3.54.1 in the host tests), uuid 4.7.0, and the Lecture 6 packages unchanged. In all three projects `dart format` changes nothing and `flutter analyze` reports no issues. The tests pass: 98 in `starter`, 112 in `mid`, and 136 in `end`, where the 5 real-server tests are skipped without a server address. The host tests run real SQLite through `sqflite_common_ffi` (files, closed and reopened, for the restart tests; in-memory databases in the widget tests), with the fake server or no server.

**Against a copy of the real course backend** (whose own 173 tests passed): the same 17 contract scenarios passed against the fake server and against the real one. The 5 real-server outbox tests passed: a lost answer replayed to one row, an edit during a held send reaching the server, a 409 resolved with Keep mine (revision 3), a refused token leaving the operation pending, and a restart in the middle of a send recovered and applied once.

**On the Android emulator** (API 36, arm64) against the real backend, two integration tests that were not shipped called the storage and sync code through the real `sqflite` plugin. The database file was in the app's `databases` folder. Plain HTTP to `10.0.2.2` worked through the debug-only configuration written by `tool/configure_host.dart`, whose `--check` failed before and passed after. The app's process was killed in the middle of a send, and the prepared DEMO-4 command printed the notes in clear text from the copied file. In a new process the operation was recovered with the same ID, and after logging in it was resent: the server held 2 entries, not 3. The installed debug app reported `ALLOW_BACKUP`. The first Android build took almost three minutes and downloaded SQLite; later builds took about 7 seconds.

**Not run:** the iOS Simulator, macOS, Windows, Linux or a physical phone; the app's full interface on the emulator (the screens are covered by host widget tests); a hot reload; a live coding-agent run.

**Known limits, stated in the code:** a change the server refuses (404, 422) is held and resent on every Sync now, with no discard action; the app does not read the server's list, so entries created elsewhere are not shown; signed out, every entry on the device is readable (until Lecture 10).

## Sources

Official documentation and standards. Packages and platform rules change, so re-check before relying on details.

- SQLite and Flutter: [sqflite](https://pub.dev/packages/sqflite), [sqflite: opening a database](https://github.com/tekartik/sqflite/blob/master/sqflite/doc/opening_db.md), [sqflite_common_ffi](https://pub.dev/packages/sqflite_common_ffi), [sqflite_sqlcipher](https://pub.dev/packages/sqflite_sqlcipher), [uuid](https://pub.dev/packages/uuid); SQLite: [Transactions](https://www.sqlite.org/lang_transaction.html), [ALTER TABLE](https://www.sqlite.org/lang_altertable.html); Flutter: [Persist data with SQLite](https://docs.flutter.dev/cookbook/persistence/sqlite), [Offline-first support](https://docs.flutter.dev/app-architecture/design-patterns/offline-first)
- Riverpod: [Family](https://riverpod.dev/docs/concepts2/family)
- HTTP: RFC 9110, HTTP Semantics: [Idempotent methods](https://www.rfc-editor.org/rfc/rfc9110#name-idempotent-methods)
- Platforms: Android [Network security configuration](https://developer.android.com/privacy-and-security/security-config) and [Auto Backup](https://developer.android.com/identity/data/autobackup); Apple [Optimizing your app's data for iCloud Backup](https://developer.apple.com/documentation/foundation/optimizing-your-app-s-data-for-icloud-backup) and [NSAllowsLocalNetworking](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsallowslocalnetworking); Flutter [Building macOS apps](https://docs.flutter.dev/platform-integration/macos/building) (the network client entitlement)
- Security: [OWASP MASVS-STORAGE](https://mas.owasp.org/MASVS/05-MASVS-STORAGE/)
- Course: the [Mood Tracker API README](../../mood-tracker-api/README.md), the [Launch guide](../../guides/launch/README.md)
