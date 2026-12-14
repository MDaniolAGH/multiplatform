# Mood Tracker: architecture

## Purpose

A personal mood journal, the running example of the course. The user records how they feel (a score from 1 to 10 and an optional note), looks back at the history and opens single entries.

## Layers (dependencies point down only)

| Layer | Folder | Contains | May depend on |
|---|---|---|---|
| App | `lib/main.dart`, `lib/router.dart` | `ProviderScope`, `MoodTrackerApp` (`MaterialApp.router`), `createRouter` | screens |
| Screens | `lib/screens/` | `HomeScreen`, `NewEntryScreen`, `EntryDetailScreen`, `NotFoundScreen`; no shared data, only local UI state (`setState`) where a screen needs it | state, widgets, models |
| State | `lib/state/` | Riverpod providers that own shared state: `moodRepositoryProvider`, `moodEntriesProvider` (`MoodEntriesNotifier`) | models, data |
| Widgets | `lib/widgets/` | Reusable UI: `MoodCard`, `MoodSummary`, `MoodScoreIndicator`, `MoodScoreSelector`, `MoodEntryForm` | models |
| Models | `lib/models/` | Pure Dart: `MoodEntry`, `findEntry`, `averageScore`, `maxNoteLength` | nothing from Flutter |
| Data | `lib/data/` | `MoodRepository`, `InMemoryMoodRepository`, `sampleEntries` | models |

Screens use `go_router` to navigate; widgets do not navigate, they report taps through callbacks such as `MoodCard.onTap`. The folder names are this course's convention (the `ARCHITECTURE.md` template of the Agentic SDLC guide). Flutter, Riverpod and go_router do not require them.

## Routes

| Path | Screen | What it shows |
|---|---|---|
| `/` | `HomeScreen` | The summary and the history; tapping an entry goes to `/entries/<id>`, the button goes to `/new` |
| `/new` | `NewEntryScreen` | The form; saving adds the entry and goes back to `/` |
| `/entries/:id` | `EntryDetailScreen` | The entry whose `id` is in the path, looked up in `moodEntriesProvider`; `NotFoundScreen` when no entry has that ID |
| any other path | `NotFoundScreen` | Through `errorBuilder` in `createRouter` |

`/new` and `/entries/:id` are nested under `/`, so the history is underneath them, also when the app opens straight at such an address (a deep link). The back button then returns to the history. `main` creates the router once; tests create their own with `createRouter(initialLocation: ...)`.

## Where state lives

| State | Owner | Why there |
|---|---|---|
| The list of entries every screen shows | `MoodEntriesNotifier`, through `moodEntriesProvider` | The history, the summary and the detail must agree |
| Stored entries, new IDs and creation times | `InMemoryMoodRepository`, through `moodRepositoryProvider` | The data boundary; the course backend takes its place in Lecture 6. `update(entry)` replaces a stored entry with the same ID; it is ready for Lab 5 and nothing calls it yet |
| The chosen score, the note being typed, the form key | `MoodEntryForm`'s `State` | Only the form needs them until the user saves |
| The current address | go_router | Holds only an ID, never a copy of an entry |

## Data flow

```text
start:  InMemoryMoodRepository.getAll()
          -> MoodEntriesNotifier.build()            (first state)
          -> ref.watch(moodEntriesProvider) in HomeScreen and EntryDetailScreen

save:   MoodEntryForm.onSubmit(score, note)         (on /new)
          -> NewEntryScreen: ref.read(moodEntriesProvider.notifier).add(score, note)
          -> repository.add(...)                    (gives the ID and createdAt)
          -> state = [entry, ...state]              (a new list)
          -> context.go('/'): the history shows the new list

open:   MoodCard.onTap -> context.go('/entries/<id>')
          -> EntryDetailScreen(entryId) -> findEntry(entries, entryId)
```

## Rules

- Screens and widgets never keep their own copy of the entries; they watch `moodEntriesProvider`.
- Provider state is replaced, never changed in place. Riverpod 3 notifies listeners only when the new state is not `==` to the old one, and a list changed in place is still the same object.
- `ref.watch` in `build`, `ref.read` in callbacks.
- Providers are declared by hand and are not disposed automatically, so the list lives as long as the app, even while no screen shows it.
- A screen covered by another route stops listening for a while (Riverpod 3 pauses it); it shows the latest list as soon as it is visible again.
- The repository, not the form, gives each entry its ID and creation time. IDs never change. The fixtures have fixed IDs (`sample-1` to `sample-5`); entries added while the app runs get `entry-1`, `entry-2`, and so on, which start again after every launch (teaching only).

## Not yet built

- HTTP and login (Lecture 6).
- Persistence (Lecture 7).
- App links on Android and iOS: only the browser address bar opens a deep link.
