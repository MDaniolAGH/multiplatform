# AGENTS.md

Instructions for coding agents working in this project.

## Project

Mood Tracker: a Flutter app built by students in a university course on mobile software engineering. The student is learning, so prefer simple, readable code over clever code, and explain what you changed and why.

## Project knowledge

Read `ARCHITECTURE.md` before planning a change. It describes the layers, what each layer may depend on, where state lives, how data flows and which routes exist. If the code and `ARCHITECTURE.md` disagree, say so instead of guessing.

## Commands

```bash
flutter pub get    # fetch packages
flutter analyze    # must report "No issues found!"
flutter test       # every test must pass
```

Run `flutter analyze` and `flutter test` after every change, and report their actual output. Do not claim a check passed unless you ran it.

## Layout

| Path | Contents |
|---|---|
| `lib/main.dart` | `ProviderScope` and `MoodTrackerApp` (`MaterialApp.router`) |
| `lib/router.dart` | `createRouter`: every route of the app (listed in `ARCHITECTURE.md`) |
| `lib/models/` | `MoodEntry` (immutable; stable `id`, score 1–10, optional note, `createdAt`, `copyWith`), `findEntry`, `averageScore`, `maxNoteLength`; prepared: `api_exceptions.dart` (the failures of a request, `describeFailure`) |
| `lib/data/` | `MoodRepository` (the interface), `InMemoryMoodRepository`, invented sample entries with fixed IDs; never add real personal data. Prepared: `api_config.dart` (`apiBaseUrl`), `api_client.dart` (`ApiClient` with `logIn` and `register`), `fake_mood_server.dart` (`FakeMoodServer`, a controlled substitute for the backend) |
| `lib/state/` | `moodRepositoryProvider`, and `moodEntriesProvider` with its `MoodEntriesNotifier`: the one shared list of entries. Prepared: `api_client_provider.dart` (`httpClientProvider`, `apiClientProvider`), `session_notifier.dart` (`Session`, `sessionProvider`) |
| `lib/widgets/` | Reusable widgets: `MoodCard` (with `formatEntryTime`), `MoodScoreIndicator`, `MoodSummary`, `MoodScoreSelector`, `MoodEntryForm` (with `validateScore` and `validateNote`) |
| `lib/screens/` | `HomeScreen` (the history), `NewEntryScreen`, `EntryDetailScreen`, `NotFoundScreen`; prepared: `LoginScreen` (no route leads to it yet) |
| `config/` | `dev.json` and `dev-android.json`: the server address for `--dart-define-from-file`; settings only, never credentials |
| `test/` | Unit, notifier, widget and navigation tests; `pump_app.dart` starts the app at any address |

## Conventions

- Material widgets from `package:material_ui/material_ui.dart`, following the `material_ui` migration; never import `package:flutter/material.dart`.
- Shared and asynchronous state lives in Riverpod providers in `lib/state/`.
- State that only one widget needs (controllers, form key, selected score) stays in that widget's `State`.
- Provider state is replaced, never mutated in place: assign a new list, as in `state = [entry, ...state]`; never call `add`, `insert` or `remove` on `state`.
- `ref.watch` in `build`, `ref.read` in callbacks.
- Routes use stable IDs: a path carries an entry's `id`, never the entry itself, and the screen looks the entry up in `moodEntriesProvider`. An ID that matches no entry shows `NotFoundScreen`.
- Navigate with `context.go` to a path listed in `ARCHITECTURE.md`. A new route goes into `lib/router.dart` and into the routes table of `ARCHITECTURE.md` in the same change.
- Providers are declared by hand with `Provider` and `NotifierProvider`: no code generation, no `StateNotifier`, and no `AsyncNotifier` until the app uses Futures.
- Error messages are shown to the user in the UI, not only printed to the console.
- Use `maxNoteLength` from `lib/models/mood_entry.dart` instead of repeating the number.

## Boundaries

- Change only the files named in the task. Ask before touching any other file.
- The allowed packages are those already in `pubspec.yaml`: `material_ui`, `flutter_riverpod`, `go_router`, `http` and `intl`, plus the Flutter SDK, and `flutter_test` and `flutter_lints` for development. `http` is there for Lecture 6 and not used yet. Adding any other package, or editing `pubspec.yaml`, needs the student's approval.
- The files marked "prepared" above are for Lecture 6 and are not connected to the app yet. Do not connect them unless the task asks for it.
- Do not delete or weaken tests to make them pass. If a requirement has changed, update the test that checks it and say which test you changed and why.
- Do not commit, push or open pull requests; the student does that after reviewing your work.

## When you finish

Summarise: which files you changed, which acceptance criteria each change addresses, the exact `flutter analyze` and `flutter test` results, anything you did not verify, and whether `ARCHITECTURE.md` or this file needs updating.
