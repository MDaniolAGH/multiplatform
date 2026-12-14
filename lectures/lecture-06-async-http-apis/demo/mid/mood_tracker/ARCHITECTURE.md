# Mood Tracker: architecture

## Purpose

A personal mood journal, the running example of the course. The user logs in, records how they feel (a score from 1 to 10 and an optional note), looks back at the history and opens single entries. The entries live on the course backend, `mood-tracker-api`.

## Layers (dependencies point down only)

| Layer | Folder | Contains | May depend on |
|---|---|---|---|
| App | `lib/main.dart`, `lib/main_mock.dart`, `lib/router.dart` | `ProviderScope`, `MoodTrackerApp` (`MaterialApp.router`), `createRouter` with the login redirect | screens, state |
| Screens | `lib/screens/` | `LoginScreen`, `HomeScreen`, `NewEntryScreen`, `EntryDetailScreen`, `NotFoundScreen`; local UI state only (`setState`) | state, widgets, models |
| State | `lib/state/` | Riverpod providers that own shared and asynchronous state: `httpClientProvider`, `apiClientProvider`, `sessionProvider`, `moodRepositoryProvider`, `moodEntriesProvider`, `moodEntryProvider` | models, data |
| Widgets | `lib/widgets/` | Reusable UI: `MoodCard`, `MoodSummary`, `MoodScoreIndicator`, `MoodScoreSelector`, `MoodEntryForm` | models |
| Models | `lib/models/` | Pure Dart: `MoodEntry`, `findEntry`, `averageScore`, `maxNoteLength`; the failures of a request (`ApiException` and its subclasses) and `describeFailure` | nothing from Flutter |
| Data | `lib/data/` | `MoodRepository`, `ApiMoodRepository` (JSON decoding), `ApiClient` (HTTP), `apiBaseUrl`, `FakeMoodServer` (a controlled substitute for the server) | models, `package:http` |

Screens use `go_router` to navigate; widgets do not navigate, they report taps through callbacks such as `MoodCard.onTap`. The folder names are this course's convention (the `ARCHITECTURE.md` template of the Agentic SDLC guide). Flutter, Riverpod and go_router do not require them.

## Routes

| Path | Screen | What it shows |
|---|---|---|
| `/login` | `LoginScreen` | Log in, or create an account and log in |
| `/` | `HomeScreen` | The summary and the history; tapping an entry goes to `/entries/<id>`, the button goes to `/new` |
| `/new` | `NewEntryScreen` | The form; saving sends the entry to the server and goes back to `/` |
| `/entries/:id` | `EntryDetailScreen` | The entry whose `id` is in the path, fetched from the server; `NotFoundScreen` when there is no such entry |
| any other path | `NotFoundScreen` | Through `errorBuilder` in `createRouter` |

**The login gate** is one top-level `redirect` in `createRouter`: while nobody is signed in, every address leads to `/login`; once signed in, `/login` leads to `/`. `MoodTrackerApp` calls `router.refresh()` whenever `sessionProvider` changes, so the redirect runs again right after a login. `/new` and `/entries/:id` are nested under `/`, so the history is underneath them, also after a deep link.

## Where state lives

| State | Owner | Why there |
|---|---|---|
| The access token | `sessionProvider` (`Session`), in memory only | Every `/moods` request needs it; nothing is written to disk, so a restart means logging in again |
| The list of entries every screen shows | `MoodEntriesNotifier` (an `AsyncNotifier`), through `moodEntriesProvider` | The history and the summary must agree; its state says whether the list is loading, loaded or failed |
| One entry on the detail screen | `moodEntryProvider(id)` (a `FutureProvider.family`, disposed when no screen shows it) | A link to any entry works, even one that is not in the loaded history |
| Stored entries, IDs and creation times | The server, reached through `ApiMoodRepository` | The server is the source of truth; the app keeps no copy beyond the providers |
| The `http.Client` | `httpClientProvider`, which also closes it when the `ProviderScope` is disposed | One client for the whole app; tests replace it with `FakeMoodServer.client` |
| The chosen score, the note being typed, the form key, a busy flag | `MoodEntryForm`'s and `LoginScreen`'s `State` | Only the form needs them until the user saves |
| The current address | go_router | Holds only an ID, never a copy of an entry |

## Data flow

```text
log in:  LoginScreen -> SessionNotifier.logIn -> ApiClient.logIn   (POST /auth/login, a form)
           -> state = Session.signedIn(token)                       (memory only)
           -> MoodTrackerApp: router.refresh() -> redirect from /login to /

start:   HomeScreen: ref.watch(moodEntriesProvider)
           -> MoodEntriesNotifier.build()                           (the first fetch, once)
           -> ApiMoodRepository.getAll()
           -> ApiClient.getJson('/moods')                           (Authorization: Bearer <token>)
           -> decodeEntryList: {"entries": [...]} -> List<MoodEntry> (or MalformedResponseException)
           -> AsyncValue: loading -> data (or error) -> HomeScreen

save:    MoodEntryForm.onSubmit(score, note)                         (on /new; the button is disabled while saving)
           -> MoodEntriesNotifier.add -> ApiMoodRepository.add       (POST /moods, JSON)
           -> state = AsyncData([entry, ...list])                    (a new list; if no list is on screen, it is loaded again)
           -> context.go('/'); on failure the form keeps the input

open:    MoodCard.onTap -> context.go('/entries/<id>')
           -> EntryDetailScreen: ref.watch(moodEntryProvider(id))
           -> ApiMoodRepository.getById(id)                          (GET /moods/<id>; no request for an ID that isServerId rejects)
```

## The server contract the app relies on

From `mood-tracker-api/README.md`, "API Contract".

- `POST /auth/login`: an OAuth2 password form (`application/x-www-form-urlencoded`, `username` = the email). Answer: `access_token`, `refresh_token`, `token_type`. Only the access token is kept. A wrong email or password is 401 `Incorrect email or password`, shown as a login error.
- `POST /auth/register`: JSON `{"email", "username", "password"}`; 201 with the user and no token, so the app logs in afterwards. 400 for a taken email or username; 422 for invalid input, including a password longer than 72 UTF-8 bytes.
- `GET /moods`: `{"entries": [...], "total": n}`, newest first, the first 50 entries (the default `limit`; the app does not page further).
- `GET /moods/{id}`: one entry, or 404. A non-numeric `{id}` gives 422 `int_parsing`; the app never sends one and would treat it as not found.
- `POST /moods`: `{"score": 1–10, "note": string or null}`; 201 with the created entry.
- An entry: `{"id": 7, "score": 8, "note": "..." or null, "created_at": "2026-12-07T23:29:24.415503Z"}`. The server also sends `client_id` and `revision` (added for Lecture 7); the app ignores them.
- Every `/moods` request needs `Authorization: Bearer <access token>`. Without one the server answers 401 `Not authenticated`; with a bad or expired one, 401 `Could not validate credentials`.

**IDs.** The server's integer ID becomes the String `id` of `MoodEntry` (`7` → `'7'`), so routes stay `/entries/7`. `isServerId` accepts only the decimal form of a positive integer as the app writes it; any other route ID (an old Lecture 5 link such as `sample-4`, a typo, `07`) is not found without a request.

**Times.** `created_at` always ends in `Z`. `DateTime.parse` then returns a UTC `DateTime`, which the model keeps; a time without `Z` or an offset is malformed. `formatEntryTime` converts to local time with `toLocal()` for display only.

## Configuration

The server address is a build-time setting: `flutter run --dart-define-from-file=config/dev.json` makes `String.fromEnvironment('API_BASE_URL')` (`apiBaseUrl`) return it. Without the option, `main` shows `MissingServerAddressApp`.

| File | Address | For |
|---|---|---|
| `config/dev.json` | `http://localhost:8000` | Chrome, macOS, Windows and Linux desktop, iOS Simulator (Apple platforms need the name `localhost`, not `127.0.0.1`) |
| `config/dev-android.json` | `http://10.0.2.2:8000` | Android emulator (`10.0.2.2` is the computer); needs a cleartext-HTTP exception in the debug build only |

A physical phone needs the computer's LAN address in a file of its own, and the server started with `--host 0.0.0.0` (backend README, "Connecting from Flutter"). Settings are not secrets: never put credentials, tokens or demo accounts in `config/`.

## Rules

- Screens and widgets never keep their own copy of the entries; they watch `moodEntriesProvider` or `moodEntryProvider`.
- No widget starts a request in its `build` method. The first fetch happens in `MoodEntriesNotifier.build`, which Riverpod runs when the provider is first watched, and again when the repository changes (a new login).
- Provider state is replaced, never changed in place. Riverpod 3 notifies listeners only when the new state is not `==` to the old one.
- `ref.watch` in `build`, `ref.read` in callbacks.
- `moodEntriesProvider` is declared by hand and not disposed automatically: the list lives as long as the app. `moodEntryProvider` sets `isAutoDispose: true`: an entry is fetched again each time its screen opens.
- `await` waits for an answer without blocking the app: the UI keeps running while a request is on its way. It does not move heavy computation off the UI thread.
- A failed write is not repeated automatically.
- `ApiClient` never closes the `http.Client`; `httpClientProvider` created it and closes it.

## Tests and the controlled substitute

`FakeMoodServer` (`lib/data/fake_mood_server.dart`) answers the same requests with the same JSON, from memory. The widget, navigation, login-flow and notifier tests use it, and so does `lib/main_mock.dart`. `api_mood_repository_test.dart` and `login_request_test.dart` use a `MockClient` with fixed answers written in the test; `mood_entry_test.dart` and `validation_test.dart` need no server at all. No test talks to a real server. Such tests show how the app handles given answers; they do not prove that the app works with the real server.

## Not yet built

- An empty-history message, error messages with Try again, a time limit for requests, an explicit retry policy, and returning to the login screen after a 401 (the end of Lecture 6). Until then a failed load is retried by Riverpod 3's default: up to 10 times, waiting from 200 ms up to 6.4 s, whatever the error.
- Secure storage, refresh and logout (Lecture 10).
- Persistence and synchronisation (Lecture 7).
- App links on Android and iOS: only the browser address bar opens a deep link.
