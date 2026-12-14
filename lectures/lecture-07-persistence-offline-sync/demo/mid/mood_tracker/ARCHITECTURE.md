# Mood Tracker: architecture

## Purpose

A personal mood journal, the running example of the course. The user records how they feel (a score from 1 to 10 and an optional note), looks back at the history, opens and edits single entries. Since Lecture 7 the entries live in a SQLite database on the device: the app works offline and keeps them across restarts. Signing in to the course backend, `mood-tracker-api`, is needed only to sync. Every change of an entry that has an owner is queued in a durable queue (the outbox), in the same transaction as the change. Sending is not built yet: the queue only grows.

## Layers (dependencies point down only)

| Layer | Folder | Contains | May depend on |
|---|---|---|---|
| App | `lib/main.dart`, `lib/main_mock.dart`, `lib/router.dart` | `main` (opens the database), `MoodTrackerApp` (`MaterialApp.router`), `StartupMessageApp`, `createRouter` | screens, state, data |
| Screens | `lib/screens/` | `HomeScreen`, `NewEntryScreen`, `EntryDetailScreen`, `EditEntryScreen`, `LoginScreen`, `NotFoundScreen`; local UI state only (`setState`) | state, widgets, models |
| State | `lib/state/` | Riverpod providers that own shared and asynchronous state: `localDatabaseProvider`, `httpClientProvider`, `apiClientProvider`, `sessionProvider`, `signedInUserIdProvider`, `moodRepositoryProvider`, `moodEntriesProvider`, `moodEntryProvider` | models, data |
| Widgets | `lib/widgets/` | Reusable UI: `MoodCard`, `MoodSummary`, `MoodScoreIndicator`, `MoodScoreSelector`, `MoodEntryForm`, `SyncStatusBadge`, `LoadErrorView`, `LoadingView` | models |
| Models | `lib/models/` | Pure Dart: `MoodEntry` (content only), `LocalEntry` and `EntrySync` (content, owner and sync metadata), `SyncStatus`, `ServerEntry`, the failures of a request (`ApiException` and its subclasses) | nothing from Flutter |
| Data | `lib/data/` | `LocalDatabase` (the SQLite file, schema and migrations), `MoodRepository` and `SqliteMoodRepository`, `Outbox` (the queue), `SyncApi` (the sync route, prepared, not used yet), `ApiClient` (HTTP), `apiBaseUrl`, `FakeMoodServer` (a controlled substitute for the server), `local_fixtures.dart`, `DemoServerStore` (demo only) | models, `sqflite`, `sqflite_common_ffi`, `uuid`, `package:http` |

SQL is written only in `lib/data/`. Screens use `go_router` to navigate; widgets report taps through callbacks. The folder names are this course's convention (the `ARCHITECTURE.md` template of the Agentic SDLC guide).

## Routes

| Path | Screen | What it shows |
|---|---|---|
| `/` | `HomeScreen` | The summary and the history with each entry's sync status; Sign in in the app bar while signed out |
| `/login` | `LoginScreen` | Log in, or create an account and log in; after an ended session, a short message says why |
| `/new` | `NewEntryScreen` | The form; saving stores the entry on the device and goes back to `/` |
| `/entries/:id` | `EntryDetailScreen` | The entry whose UUID is in the path, its sync status and an Edit button; `NotFoundScreen` when the app may not show such an entry |
| `/entries/:id/edit` | `EditEntryScreen` | The form with the entry's score and note; saving goes back to the detail |
| any other path | `NotFoundScreen` | Through `errorBuilder` in `createRouter` |

All routes are nested under `/`, so the history is underneath them. There is no login gate: signed out, every screen works with the entries on this device. The one redirect leaves `/login` once someone is signed in; `MoodTrackerApp` calls `router.refresh()` whenever `sessionProvider` changes.

## Where state lives

| State | Owner | Why there |
|---|---|---|
| Entries, their owner, their sync metadata, the queue | The SQLite file `mood_tracker.db` (`LocalDatabase`) | The source of truth on the device: it survives restarts and works offline |
| The open database | `localDatabaseProvider`, overridden in `main` | Opening is asynchronous; `main` opens it once before the first screen |
| The access token and the user's ID | `sessionProvider` (`Session`), in memory only | Needed to own new entries (and, from the end of Lecture 7, to sync); nothing is written to disk, so after a restart nobody is signed in |
| The list the screens show | `moodEntriesProvider(signedInUserId)` (`MoodEntriesNotifier`, an `AsyncNotifier` family, auto-dispose) | One list per account; read from the database, read again after every change |
| One entry on the detail and edit screens | `moodEntryProvider(id)`, derived from the same list | An entry the list does not contain (another account's) is not found |
| The `http.Client` | `httpClientProvider`, which also closes it | One client; tests and the demo replace it with `FakeMoodServer.client` |
| The score, the note being typed, the form key, a busy flag | `MoodEntryForm`'s and `LoginScreen`'s `State` | Only the form needs them until the user saves |

## Storage (schema version 2)

`LocalDatabase.open` opens the file with `version: 2` and runs the missing steps of `migrations` in `onUpgrade` (there is no `onCreate`, so a new install and an update run the same steps). `PRAGMA foreign_keys = ON` in `onConfigure`. A database written by a newer app version is refused (`onDatabaseVersionChangeError`), and `main` says so.

| Table | Columns | Meaning |
|---|---|---|
| `mood_entries` | `id` (UUID, primary key), `score`, `note`, `created_at` (INTEGER, microseconds since 1970 in UTC), `owner_user_id` (NULL = recorded while signed out) | Content and owner |
| `entry_sync` | `entry_id`, `status` (`SyncStatus` name), `generation`, `synced_generation`, `server_id`, `revision` | Sync metadata, one row per entry, never shown as content |
| `outbox` | `seq` (queue order), `operation_id` (UUID, unique), `entry_id`, `owner_user_id`, `generation`, `score`, `note`, `status`, `attempts`, `last_attempt_at`, `last_error`, `conflict_json` | One row per change not yet acknowledged, with a copy of the content |

Version 1 had only `mood_entries` without the owner. Step 2 adds `owner_user_id` (existing rows: NULL, so they stay on the device), creates `entry_sync` with one `localOnly` row per existing entry, and creates `outbox`. A schema change is a new step and `schemaVersion + 1`; a shipped step is never edited. Lecture 8 adds its device-only fields this way.

**Generations.** `generation` is 1 when an entry is recorded and grows by one with every saved change (saving without a change is not one). `synced_generation` is the newest generation the server acknowledged. The entry is synced when they are equal.

## Accounts on this device

- A new entry gets the signed-in user's ID (from `GET /auth/me` at login) as its owner; signed out, it gets no owner. An entry without an owner stays `localOnly`, is never sent, and is never attached to the next account that signs in.
- A change of an entry is queued for the entry's owner, whoever is signed in (from the end of Lecture 7, only the owner's session sends it).
- Signed in, the app shows the account's entries and the entries without an owner, never another account's. Signed out, it shows every entry on the device: a **teaching simplification** of Lecture 7 (one account per device), which Lecture 10 replaces with locking and an explicit decision about unassigned entries. Signed out, the entries of an account can be read but not changed (`canEdit`: no Edit button, and `MoodEntriesNotifier.edit` refuses); entries without an owner can be changed. Lecture 10 reuses `owner_user_id` without another migration.
- The list is a family keyed by `signedInUserIdProvider` with `isAutoDispose: true`. When the session changes (a login, another account, a 401), the screens watch a different list, which starts without a value and reads the database again; the old one is thrown away. A list therefore never carries another account's entries, not even while it loads. The login screen does not watch the list.

## Synchronisation

**Saving** (`SqliteMoodRepository.add` and `update`) writes the content, the sync metadata and, for an entry with an owner, a new operation with a new operation ID, in ONE transaction: all are stored or none is. Every change gets its own operation, with a copy of the content and its generation; an operation already queued keeps its copy and its ID. The entry's status becomes `pending` ("Waiting to sync"), unless an earlier change of it failed or is in conflict. An entry without an owner stays `localOnly` and nothing is queued.

**Not connected yet:** nothing is sent. The queue survives restarts (it is in the database). Prepared for the next step: `SyncApi.send` (the sync route) and the sync route of `FakeMoodServer`, checked by `test/sync_api_test.dart` and `test/fake_server_contract_test.dart`.

**Not built:** sending, background sync, pulling changes from the server, deleting entries, merging.

## Data flow

```text
save:     MoodEntryForm.onSubmit -> MoodEntriesNotifier.add(score, note)
            -> SqliteMoodRepository.add(ownerUserId: signed-in user or null)
               one transaction: mood_entries + entry_sync (+ outbox when there is an owner)
            -> the list is read again from the database: "Waiting to sync" (or "On this device only")

edit:     EditEntryScreen -> MoodEntriesNotifier.edit -> SqliteMoodRepository.update
            one transaction: content + generation + 1 (+ a new operation when there is an owner)

start:    main -> LocalDatabase.open -> runApp
log in:   LoginScreen -> SessionNotifier.logIn -> POST /auth/login -> GET /auth/me -> Session(token, userId)
```

## The server contract the app relies on

From `mood-tracker-api/README.md`, "Offline sync" (used from the end of Lecture 7; `SyncApi` is prepared). `PUT /moods/by-client-id/{client_id}` with `{"operation_id", "base_revision", "score", "note", "created_at"}` (a UTC time with `Z`; required to create, ignored on updates). Processing order: 401, 422, a known `operation_id` returns the stored answer, then 201 (created, revision 1), 404 (`base_revision` set but no such entry), 200 (revision + 1) or 409 `{"detail": {"code": "revision_conflict", "server_entry": {...}}}`, whose `operation_id` may be `null`. `client_id` and `operation_id` are unique per user; another user's IDs behave as unknown. Also used: `POST /auth/login`, `POST /auth/register`, `GET /auth/me` (`{"id": ...}`). Every request waits at most `ApiClient.timeout` (10 seconds).

## Configuration and targets

The server address is a build-time setting: `--dart-define-from-file=config/<env>.json` makes `apiBaseUrl` return it; without it, `main` explains how to start the app.

| File | Address | For |
|---|---|---|
| `config/dev-android.json` | `http://10.0.2.2:8000` | Android emulator (the default target) |
| `config/dev.json` | `http://localhost:8000` | iOS Simulator, macOS desktop (use `localhost`, not `127.0.0.1`) |

The real backend needs a host configuration after `flutter create`: `dart run tool/configure_host.dart` (with `--check` to verify): a debug-only network security configuration for `10.0.2.2` on Android, and the network client entitlement on macOS. The demo (`lib/main_mock.dart`) needs nothing. sqflite runs on Android, iOS and macOS; on Windows and Linux `useFfiOnWindowsAndLinux` switches to `sqflite_common_ffi`. The web is not a target: `main` says so.

## Data at rest

The database is a plain, unencrypted SQLite file in the app's private storage (`/data/data/<package>/databases` on Android, Documents on iOS and macOS). The notes are readable in it, and OS backups (Android Auto Backup, iCloud Backup) copy it unless excluded. The course data is synthetic; real notes would need less data on the device, or encryption at rest (for example `sqflite_sqlcipher` with a key in secure storage), with backup exclusion as an extra control.

## Tests and the controlled substitute

`FakeMoodServer` answers the same requests with the same JSON, from memory, including the sync route's processing order and planned failures (`syncFailures`: 401, 503, no answer, no answer after applying). `test/fake_server_contract_test.dart` runs the contract scenarios against it, and against the real server with `--dart-define-from-file=config/dev.json`. Which tests use what: `account_scope_test.dart`, `edit_flow_test.dart`, `login_flow_test.dart`, `mood_entries_notifier_test.dart`, `navigation_test.dart`, `pending_ui_test.dart`, `sync_api_test.dart`, `widget_test.dart` use `FakeMoodServer`; `login_request_test.dart` uses a `MockClient` with answers written in the test; `local_database_test.dart`, `mood_entry_test.dart`, `outbox_test.dart`, `restart_trace_test.dart`, `sqlite_mood_repository_test.dart`, `validation_test.dart` need no server at all; `fake_server_contract_test.dart` is the only file that can talk to the real server (with `--dart-define-from-file=config/dev.json`). Tests open SQLite through `sqflite_common_ffi` (a file in a temporary folder, closed and reopened for restarts; in memory in widget tests). `lib/main_mock.dart` runs the app on the fake with its own database file (`mood_tracker_demo.db`), the fixtures of `lib/data/local_fixtures.dart`, the demo server's state kept in `demo_server.db`, a "DEMO DATA" banner and a strip with the demo server's entry count. Passing tests against the fake do not prove that the app works with the real server.
