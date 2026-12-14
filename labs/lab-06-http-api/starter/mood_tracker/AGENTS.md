# AGENTS.md

Instructions for coding agents working in this project.

## Project

Mood Tracker: a Flutter app built by students in a university course on mobile software engineering. The student is learning, so prefer simple, readable code over clever code, and explain what you changed and why.

## Project knowledge

`ACCEPTANCE.md` holds the acceptance criteria of the current task. `test/lab_self_check_test.dart` checks some of them and fails until the task is done; never change it to make it pass.

Read `ARCHITECTURE.md` before planning a change. It describes the layers, what each layer may depend on, where state lives, how data flows, which routes exist and how the app finds the server. The server's API contract is in `mood-tracker-api/README.md` and on the running server's `/docs` page. If the code and `ARCHITECTURE.md` disagree, say so instead of guessing.

## Commands

```bash
flutter pub get    # fetch packages
flutter analyze    # must report "No issues found!"
flutter test       # every test must pass; no server needed (fakes only)
flutter test test/real_server_test.dart --dart-define-from-file=config/dev.json  # the real server must be running
flutter run -d chrome --dart-define-from-file=config/dev.json   # the real server must be running
flutter run -d chrome -t lib/main_mock.dart                      # demo data, no server
flutter run -d chrome -t lib/main_lab.dart                       # the lab fixture: slow, scripted, signed in
```

Run `flutter analyze` and `flutter test` after every change, and report their actual output. Do not claim a check passed unless you ran it. Say which checks used `FakeMoodServer` and which used the real server: a passing test against the fake does not show that the app works with the real server.

## Layout

| Path | Contents |
|---|---|
| `lib/main.dart` | `ProviderScope` and `MoodTrackerApp` (`MaterialApp.router`; refreshes the router when the session changes); `MissingServerAddressApp` when no server address was given |
| `lib/main_mock.dart` | The same app with `FakeMoodServer` instead of the server (`MOCK_SCENARIO`, `MOCK_SIGNED_IN`) |
| `lib/main_lab.dart` | The same app on `LabRefreshFixture` (`lib/data/lab_refresh_fixture.dart`), signed in; `LAB_FIXTURE=expired` for the 401 variant |
| `lib/router.dart` | `createRouter`: every route of the app and the login redirect (listed in `ARCHITECTURE.md`) |
| `lib/models/` | `MoodEntry` (immutable; `String id`, score 1–10, optional note, `createdAt` in UTC, `copyWith`), `findEntry`, `averageScore`, `maxNoteLength`; `api_exceptions.dart`: the failures of a request and `describeFailure` |
| `lib/data/` | `MoodRepository` (the interface, Futures), `ApiMoodRepository` (with `decodeEntry`, `decodeEntryList`, `isServerId`), `ApiClient`, `apiBaseUrl` (`api_config.dart`), `FakeMoodServer` and its invented entries `fakeServerEntries`; never add real personal data |
| `lib/state/` | `httpClientProvider`, `apiClientProvider`, `sessionProvider` (`Session`, `SessionNotifier` with `expire`), `moodRepositoryProvider`, `moodEntriesProvider` (`MoodEntriesNotifier`, an `AsyncNotifier`), `moodEntryProvider` (one entry by ID), `retryTransientReads` (the retry policy) |
| `lib/widgets/` | Reusable widgets: `MoodCard` (with `formatEntryTime`), `MoodScoreIndicator`, `MoodSummary`, `MoodScoreSelector`, `MoodEntryForm` (with `validateScore` and `validateNote`), `LoadErrorView` and `LoadingView` |
| `lib/screens/` | `LoginScreen` (with `validateEmail`, `validateUsername`, `validatePassword`), `HomeScreen` (the history), `NewEntryScreen`, `EntryDetailScreen`, `NotFoundScreen` |
| `config/` | `dev.json`, `dev-android.json`: the server address (`API_BASE_URL`) for `--dart-define-from-file` |
| `test/` | Widget, navigation, login-flow, failure and notifier tests against `FakeMoodServer`; decoding and login-request tests against `MockClient` answers written in the test; model, validation and retry-policy tests without any server; `real_server_test.dart` against the real server, skipped without a server address. `lab_self_check_test.dart` uses `LabRefreshFixture`. `pump_app.dart` starts the app at any address, signed in or not |

## Conventions

- Material widgets from `package:material_ui/material_ui.dart`, following the `material_ui` migration; never import `package:flutter/material.dart`.
- Shared and asynchronous state lives in Riverpod providers in `lib/state/`. State that only one widget needs (controllers, form key, a busy flag) stays in that widget's `State`.
- The first fetch of data belongs in a provider: `AsyncNotifier.build` or a `FutureProvider`. Never start a request in a widget's `build` method, and never wrap a provider's request in a separate `FutureBuilder`.
- A screen that watches an async provider handles all three states of the `AsyncValue`: loading, data and error. An empty list is data ("No entries yet"); a failure is shown with `LoadErrorView` and its Try again button, never as an empty list.
- Provider state is replaced, never mutated in place: assign a new list, as in `state = AsyncData([entry, ...current])`.
- Data of the signed-in person lives in auto-dispose providers (`moodEntriesProvider`, `moodEntryProvider`), so it never outlives a session. Never show a value that an `AsyncLoading` or `AsyncError` still carries from before a login.
- `ref.watch` in `build`, `ref.read` in callbacks.
- Providers are declared by hand with `Provider`, `NotifierProvider`, `AsyncNotifierProvider` and `FutureProvider`: no code generation, no `StateNotifier`.
- HTTP goes only through `ApiClient`, with the one `http.Client` from `httpClientProvider` (which also closes it). Do not create another `http.Client` or call the top-level `http.get`/`http.post` functions.
- JSON is decoded into typed values in `lib/data/`. An answer that does not match the API contract throws `MalformedResponseException`; never turn a failure into an empty list, and never invent fields the contract does not have.
- `createdAt` stays in UTC in the model. Only `formatEntryTime` converts it, with `toLocal()`, for display.
- Entry IDs: the server's integer ID is kept as a String (`7` becomes `'7'`). An ID that `isServerId` rejects is not found, without a request.
- The access token lives only in memory, in `sessionProvider`. Never write it to disk, never print or log it, never put it in a config file, a test fixture for the real server or a pull request. The refresh token is not kept.
- Every request has a time limit (`ApiClient.timeout`, 10 seconds). `Future.timeout` only stops the waiting; it does not cancel the request.
- Automatic retry is explicit: reads use `retryTransientReads` (no connection, or 502/503/504; at most two retries, after 1 and 2 seconds, per load that starts from scratch: Riverpod does not reset the count after a success, so start a new load with `asReload: true`). Never retry a 401, malformed data or any other error automatically, and do not change Riverpod's retry for these providers without updating `ARCHITECTURE.md`.
- A 401 from any `/moods` request ends the session (`ApiMoodRepository` calls `SessionNotifier.expire` with the refused token; a late 401 for an older token is ignored), and the router shows the login screen with a short message. A 401 is never retried. A 401 from `/auth/login` is a wrong password, not an ended session.
- A failed write (saving an entry) is never sent again automatically; the form keeps the input and the user decides.
- The server address comes only from `--dart-define-from-file=config/<env>.json` (`apiBaseUrl`). Config files hold settings, never passwords, tokens or demo accounts.
- Routes use stable IDs: a path carries an entry's `id`, never the entry itself. A new route goes into `lib/router.dart` and into the routes table of `ARCHITECTURE.md` in the same change.
- Error messages are shown to the user in the UI, not only printed to the console.
- Use `maxNoteLength` from `lib/models/mood_entry.dart` instead of repeating the number.

## Boundaries

- Change only the files named in the task. Ask before touching any other file.
- The allowed packages are those already in `pubspec.yaml`: `material_ui`, `flutter_riverpod`, `go_router`, `http` and `intl`, plus the Flutter SDK, and `flutter_test` and `flutter_lints` for development. Adding any other package (for example `dio` or a storage package), or editing `pubspec.yaml`, needs the student's approval.
- Do not delete or weaken tests to make them pass. If a requirement has changed, update the test that checks it and say which test you changed and why.
- Do not commit, push or open pull requests; the student does that after reviewing your work.

## When you finish

Summarise: which files you changed, which acceptance criteria each change addresses, the exact `flutter analyze` and `flutter test` results, whether anything ran against the real server, anything you did not verify, and whether `ARCHITECTURE.md` or this file needs updating.
