# AGENTS.md

Instructions for coding agents working in this project.

## Project

Mood Tracker: a Flutter app built by students in a university course on mobile software engineering. The student is learning, so prefer simple, readable code over clever code, and explain what you changed and why.

## Project knowledge

Read `ARCHITECTURE.md` before planning a change. It describes the layers, what each layer may depend on, where state lives and how data flows. If the code and `ARCHITECTURE.md` disagree, say so instead of guessing.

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
| `lib/main.dart` | `ProviderScope` and `MoodTrackerApp` |
| `lib/models/` | `MoodEntry` (immutable; stable `id`, score 1–10, optional note, `createdAt`, `copyWith`), `averageScore`, `maxNoteLength` |
| `lib/data/` | `MoodRepository` (the interface), `InMemoryMoodRepository`, invented sample entries with fixed IDs; never add real personal data |
| `lib/state/` | `moodRepositoryProvider`, and `moodEntriesProvider` with its `MoodEntriesNotifier`: the one shared list of entries |
| `lib/widgets/` | Reusable widgets: `MoodCard`, `MoodScoreIndicator`, `MoodSummary`, `MoodScoreSelector`, `MoodEntryForm` (with `validateScore` and `validateNote`) |
| `lib/screens/` | `HomeScreen`: the form, the summary and the history |
| `test/` | Unit, notifier and widget tests |

## Conventions

- Material widgets from `package:material_ui/material_ui.dart`, following the `material_ui` migration; never import `package:flutter/material.dart`.
- Shared and asynchronous state lives in Riverpod providers in `lib/state/`.
- State that only one widget needs (controllers, form key, selected score) stays in that widget's `State`.
- Provider state is replaced, never mutated in place: assign a new list, as in `state = [entry, ...state]`; never call `add`, `insert` or `remove` on `state`.
- `ref.watch` in `build`, `ref.read` in callbacks.
- Routes use stable IDs.
- Providers are declared by hand with `Provider` and `NotifierProvider`: no code generation, no `StateNotifier`, and no `AsyncNotifier` until the app uses Futures.
- Error messages are shown to the user in the UI, not only printed to the console.
- Use `maxNoteLength` from `lib/models/mood_entry.dart` instead of repeating the number.

## Boundaries

- Change only the files named in the task. Ask before touching any other file.
- The allowed packages are those already in `pubspec.yaml`: `material_ui`, `flutter_riverpod`, `go_router` and `intl`, plus the Flutter SDK, and `flutter_test` and `flutter_lints` for development. Adding any other package, or editing `pubspec.yaml`, needs the student's approval.
- Do not delete or weaken tests to make them pass. If a requirement has changed, update the test that checks it and say which test you changed and why.
- Do not commit, push or open pull requests; the student does that after reviewing your work.

## When you finish

Summarise: which files you changed, which acceptance criteria each change addresses, the exact `flutter analyze` and `flutter test` results, anything you did not verify, and whether `ARCHITECTURE.md` or this file needs updating.
