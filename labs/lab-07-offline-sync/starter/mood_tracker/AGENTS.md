# AGENTS.md

Instructions for coding agents working in this project.

## Project

Mood Tracker: a Flutter app built by students in a university course on mobile software engineering. The student is learning, so prefer simple, readable code over clever code, and explain what you changed and why.

## Lab 7

This is the Lab 7 starter: the Lecture 7 `end` app plus the supplied `Outbox.summary()` query (`OutboxSummary`), the `lab` scenario of the in-process mock, and ONE supplied defect in the code that applies an acknowledgement. The task and its acceptance criteria are in `ACCEPTANCE.md`. `test/lab_self_check_test.dart` and three other tests (listed in `ACCEPTANCE.md`) fail until the task is done; do not change the self-check.

## Project knowledge

Read `ARCHITECTURE.md` before planning a change. It describes the layers, where state lives, the database schema, the accounts rule, how synchronisation works and which routes exist. The server's API contract is in `mood-tracker-api/README.md` ("Offline sync") and on the running server's `/docs` page. If the code and `ARCHITECTURE.md` disagree, say so instead of guessing.

## Commands

```bash
flutter pub get    # fetch packages
flutter analyze    # must report "No issues found!"
flutter test       # every test must pass; no server and no device needed (fakes and a temporary database only)
flutter test test/fake_server_contract_test.dart --dart-define-from-file=config/dev.json  # also against the real server (it must run)
flutter test test/real_server_sync_test.dart --dart-define-from-file=config/dev.json      # the outbox against the real server
flutter run -t lib/main_mock.dart                                  # demo data, no server (Android emulator by default)
flutter run -t lib/main_mock.dart --dart-define=MOCK_SCENARIO=lab --dart-define=MOCK_SIGNED_IN=true   # the lab scenario
flutter run -t lib/main_mock.dart --dart-define=MOCK_SCENARIO=slow-sync   # other scenarios: see FakeMoodServer.scenarioNames
flutter run --dart-define-from-file=config/dev-android.json        # the real server, from the Android emulator
dart run tool/configure_host.dart --check                          # host configuration for the real server
```

The checkpoint has no platform folders: run `flutter create --platforms=android,ios .` once in a working copy. Run `flutter analyze` and `flutter test` after every change, and report their actual output. Do not claim a check passed unless you ran it. Say which checks used `FakeMoodServer` and which the real server, and which ran on a device: a test on the computer does not show that the app works on a phone.

## Layout

| Path | Contents |
|---|---|
| `lib/main.dart` | Opens the database (`LocalDatabase.open`), recovers interrupted sends (`Outbox.recoverInterrupted`), `ProviderScope`, `MoodTrackerApp`; `StartupMessageApp` without a server address, on the web, or when the database cannot be opened |
| `lib/main_mock.dart` | The same app on `FakeMoodServer` with its own database files (`MOCK_SCENARIO`, `MOCK_SIGNED_IN`, `MOCK_RESET`), a "DEMO DATA" banner and the demo server's entry count |
| `lib/router.dart` | `createRouter`: every route (listed in `ARCHITECTURE.md`) and the one redirect away from `/login` |
| `lib/models/` | `MoodEntry` (content only: UUID `id`, score 1–10, optional note, `createdAt` in UTC, `copyWith`), `LocalEntry` and `EntrySync` (owner and sync metadata), `SyncStatus`, `ServerEntry`, `api_exceptions.dart` (`describeFailure`), `findEntry`, `findLocalEntry`, `averageScore`, `maxNoteLength` |
| `lib/data/` | `LocalDatabase` (schema version 2, `migrations`, `useFfiOnWindowsAndLinux`, `toStoredTime`), `MoodRepository`, `SqliteMoodRepository`, `Outbox` (with the supplied `summary()`) and `OutboxOperation`, `OutboxSummary`, `SyncApi` (`decodeServerEntry`), `SyncWorker` and `SyncReport`, `ApiClient`, `apiBaseUrl`, `FakeMoodServer`, `local_fixtures.dart` (synthetic entries with documented sync states), `DemoServerStore` (demo only); never add real personal data |
| `lib/state/` | `localDatabaseProvider`, `httpClientProvider`, `apiClientProvider`, `sessionProvider` (`Session`, `SessionNotifier` with `expire`), `signedInUserIdProvider`, `moodRepositoryProvider`, `moodEntriesProvider` (family by account, `MoodEntriesNotifier` with `add` and `edit`), `moodEntryProvider`, `syncWorkerProvider`, `syncProvider` (`SyncNotifier` with `syncNow`, `keepMine`, `useServerVersion`) |
| `lib/widgets/` | `MoodCard` (with `formatEntryTime`), `MoodScoreIndicator`, `MoodSummary`, `MoodScoreSelector`, `MoodEntryForm` (with `validateScore`, `validateNote`), `SyncStatusBadge` (with `syncStatusLabel`), `ConflictReview`, `LoadErrorView`, `LoadingView` |
| `lib/screens/` | `HomeScreen` (with `syncReportMessage`), `NewEntryScreen`, `EntryDetailScreen`, `EditEntryScreen`, `LoginScreen` (with `validateEmail`, `validateUsername`, `validatePassword`), `NotFoundScreen` |
| `config/` | `dev-android.json`, `dev.json`: the server address (`API_BASE_URL`) for `--dart-define-from-file` |
| `tool/configure_host.dart` | Host configuration for the real server after `flutter create`, with `--check` |
| `test/` | Against `FakeMoodServer`: `account_scope_test.dart`, `acknowledgement_guard_test.dart`, `edit_flow_test.dart`, `lab_self_check_test.dart`, `login_flow_test.dart`, `mood_entries_notifier_test.dart`, `navigation_test.dart`, `outbox_summary_test.dart`, `pending_ui_test.dart`, `sync_api_test.dart`, `sync_flow_test.dart`, `sync_worker_test.dart`, `widget_test.dart`. Against `MockClient` answers written in the test: `login_request_test.dart` (and one test of `sync_api_test.dart`). No server at all: `local_database_test.dart`, `mood_entry_test.dart`, `outbox_test.dart`, `restart_trace_test.dart`, `sqlite_mood_repository_test.dart`, `validation_test.dart`. `fake_server_contract_test.dart` runs the contract scenarios against `FakeMoodServer` and, with a server address, also against the real server; `real_server_sync_test.dart` runs the outbox against the real server and is skipped without a server address. Every database test uses SQLite through `sqflite_common_ffi` on the computer. Helpers: `test_database.dart` (`openTestDatabase`, `reopenTestDatabase`), `pump_app.dart` (`pumpApp`: the app at any address, signed in or not), `sync_test_helpers.dart` (`workerFor`, `HoldingServer`) |

## Conventions

- Material widgets from `package:material_ui/material_ui.dart`; never import `package:flutter/material.dart`.
- Shared and asynchronous state lives in Riverpod providers in `lib/state/`. State that only one widget needs stays in that widget's `State`.
- SQL only in `lib/data/` (`LocalDatabase`, `SqliteMoodRepository`, `Outbox`). Always pass values as arguments (`?` and `whereArgs`), never by string interpolation. Inside `db.transaction((txn) async {...})` use only `txn`.
- The database is the source of truth. After a change, read the list again from it; never keep a second copy of the entries in a widget.
- A change of an entry and its queued operation are written in ONE transaction (`Outbox.enqueue` takes the `Transaction`). Every change is a new operation with a new operation ID; a resend keeps its ID; never reuse an ID for a new change.
- Sync metadata (`entry_sync`, `EntrySync`, `SyncStatus`) stays apart from the content (`mood_entries`, `MoodEntry`). Never add a sync field to `MoodEntry`, never send sync metadata as content.
- An acknowledgement clears only the operation that was sent and only its generation (`Outbox.acknowledge`). Never mark an entry synced, or delete its other operations, because one operation was acknowledged.
- Request outcomes are mapped as in `ARCHITECTURE.md`, "Synchronisation": a 401 leaves the operation pending and ends the session; a timeout, no connection or a 5xx marks it failed with the same ID; a 409 marks the entry conflict; a 422 or another 4xx marks it failed with the reason. Nothing is retried automatically, and there is no background sync.
- `base_revision` is read when the operation is sent (`Outbox.acknowledgedRevision`), never stored with the operation.
- Schema changes: add a step to `migrations` and increase `LocalDatabase.schemaVersion`; never edit a step that has shipped; test a new database and an upgraded one.
- Times are UTC in the model and in the database (INTEGER microseconds, `toStoredTime`). Only `formatEntryTime` converts to local time, for display.
- Accounts: a new entry's owner is the signed-in user (`signedInUserIdProvider`), or none when signed out. Signed in, never show or send another account's entries. Signed out, never let the user change an entry of an account (`canEdit`). Screens watch `moodEntriesProvider(ref.watch(signedInUserIdProvider))`; never show a value that an `AsyncLoading` or `AsyncError` carries from another account, and never watch the list on the login screen.
- Provider state is replaced, never mutated in place. `ref.watch` in `build`, `ref.read` in callbacks. Providers are declared by hand: no code generation, no `StateNotifier`.
- HTTP goes only through `ApiClient`, with the one `http.Client` from `httpClientProvider`. Every request has a time limit (`ApiClient.timeout`, 10 seconds); `Future.timeout` does not cancel the request.
- The access token lives only in memory, in `sessionProvider`. Never write it to disk, never print or log it, never put it in a config file, a fixture or a pull request.
- The database file is not encrypted: use synthetic data only, never real notes, in fixtures, tests and demos.
- The server address comes only from `--dart-define-from-file=config/<env>.json`. Config files hold settings, never passwords, tokens or demo accounts. Never add a release-wide cleartext exception: `tool/configure_host.dart` changes debug builds only.
- Routes use stable IDs: a path carries an entry's UUID, never the entry itself. A new route goes into `lib/router.dart` and into the routes table of `ARCHITECTURE.md` in the same change.
- Use `maxNoteLength` from `lib/models/mood_entry.dart` instead of repeating the number.

## Boundaries

- Change only the files named in the task. Ask before touching any other file.
- The allowed packages are those already in `pubspec.yaml`: `material_ui`, `flutter_riverpod`, `go_router`, `http`, `intl`, `sqflite`, `sqflite_common_ffi` and `uuid`, plus the Flutter SDK, and `flutter_test` and `flutter_lints` for development. Adding any other package (for example `drift`, `hive` or `dio`), or editing `pubspec.yaml`, needs the student's approval.
- Do not delete or weaken tests to make them pass. If a requirement has changed, update the test that checks it and say which test you changed and why.
- Do not commit, push or open pull requests; the student does that after reviewing your work.

## When you finish

Summarise: which files you changed, which acceptance criteria each change addresses, the exact `flutter analyze` and `flutter test` results, whether anything ran against the real server or on a device, what you checked in the database and on the server, anything you did not verify, and whether `ARCHITECTURE.md` or this file needs updating.
