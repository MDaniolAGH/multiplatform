# Mood Tracker: architecture

## Purpose

A personal mood journal, the running example of the course. The user records how they feel (a score from 1 to 10 and an optional note) and looks back at the history.

## Layers (dependencies point down only)

| Layer | Folder | Contains | May depend on |
|---|---|---|---|
| App | `lib/main.dart` | `ProviderScope` around `MoodTrackerApp` | screens |
| Screens | `lib/screens/` | `HomeScreen`; no shared data, only local UI state (`setState`) where a screen needs it | state, widgets, models |
| State | `lib/state/` | Riverpod providers that own shared state: `moodRepositoryProvider`, `moodEntriesProvider` (`MoodEntriesNotifier`) | models, data |
| Widgets | `lib/widgets/` | Reusable UI: `MoodCard`, `MoodSummary`, `MoodScoreIndicator`, `MoodScoreSelector`, `MoodEntryForm` | models |
| Models | `lib/models/` | Pure Dart: `MoodEntry`, `averageScore`, `maxNoteLength` | nothing from Flutter |
| Data | `lib/data/` | `MoodRepository`, `InMemoryMoodRepository`, `sampleEntries` | models |

The folder names are this course's convention (the `ARCHITECTURE.md` template of the Agentic SDLC guide). Flutter and Riverpod do not require them.

## Where state lives

| State | Owner | Why there |
|---|---|---|
| The list of entries the app shows | `MoodEntriesNotifier`, through `moodEntriesProvider` | Several widgets show it; soon several screens will |
| Stored entries, new IDs and creation times | `InMemoryMoodRepository`, through `moodRepositoryProvider` | The data boundary; the course backend takes its place in Lecture 6 |
| The chosen score, the note being typed, the form key | `MoodEntryForm`'s `State` | Only the form needs them until the user saves |

## Data flow

```text
start:  InMemoryMoodRepository.getAll()
          -> MoodEntriesNotifier.build()            (first state)
          -> HomeScreen: ref.watch(moodEntriesProvider)
          -> MoodSummary, MoodCard

save:   MoodEntryForm.onSubmit(score, note)
          -> HomeScreen: ref.read(moodEntriesProvider.notifier).add(score, note)
          -> repository.add(...)                    (gives the ID and createdAt)
          -> state = [entry, ...state]              (a new list)
          -> every widget that watches rebuilds
```

## Rules

- Screens and widgets never keep their own copy of the entries; they watch `moodEntriesProvider`.
- Provider state is replaced, never changed in place. Riverpod 3 notifies listeners only when the new state is not `==` to the old one, and a list changed in place is still the same object.
- `ref.watch` in `build`, `ref.read` in callbacks.
- Providers are declared by hand and are not disposed automatically, so the list lives as long as the app.
- The repository, not the form, gives each entry its ID and creation time. IDs never change. The fixtures have fixed IDs (`sample-1` to `sample-5`); entries added while the app runs get `entry-1`, `entry-2`, and so on, which start again after every launch (teaching only).

## Not yet built

- Separate screens and routes for the history, an entry and a new entry (later in Lecture 5).
- HTTP and login (Lecture 6).
- Persistence (Lecture 7).
