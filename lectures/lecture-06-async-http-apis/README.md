# Lecture 6: Asynchronous Programming, HTTP and APIs

<!-- glossary-skip: Provider, tokens, branch, Semantics, http -->

<div class="lab-meta" markdown>
<div class="lab-meta__row"><span class="lab-meta__label">Course</span> Multiplatform Mobile Software Engineering in Practice</div>
<div class="lab-meta__row"><span class="lab-meta__label">Duration</span> 90 min</div>
<div class="lab-meta__row"><span class="lab-meta__label">Prerequisites</span> Lecture 5 and Lab 5: the finished Lecture 5 app is today's starting point. Lab 6 follows this lecture in the same meeting</div>
</div>

<div class="grid cards" markdown>

- :material-target:{ .lg .middle } **Learning Outcomes**

    ---

    By the end of this lecture, you will be able to:

    - [ ] Trace an `async` function through `await`, and explain why `await` neither runs heavy computation in parallel nor cancels the request
    - [ ] Decode the server's login and list answers into typed Dart values through an injected HTTP client, send the access token in a bearer header, and keep times in UTC until they are shown
    - [ ] Show loading, data, empty, error and signed-out states with a deliberate retry policy, and send the user back to the login screen after a 401
    - [ ] Check valid and invalid answers with tests, and say which checks used the fake server and which used the real one

- :material-clock-outline:{ .lg .middle } **Programme (90 min)**

    ---

    | Section | Duration |
    |---------|----------|
    | 1. Today's target | 5 min |
    | 2. The starting model: a list that is simply there | 10 min |
    | 3. Starter → mid: a login, a request and a list | 20 min |
    | 4. Trace the request | 10 min |
    | 5. Mid → end: when the answer is bad or missing, with an agent review | 20 min |
    | 6. Predict the screens | 15 min |
    | 7. Recap and individual check | 10 min |

</div>


---

## Get the Code

Today's example lives in the course repository, in three complete projects. Lecture 6 starts from **Lecture 5's `end` checkpoint**, not from the Lab 5 solution: you do not need your Edit note action today.

| Folder | What it is |
|---|---|
| `lectures/lecture-06-async-http-apis/demo/starter/mood_tracker` | **Start here.** Lecture 5's `end`, unchanged in behaviour, plus prepared files that are not connected yet: `config/`, `ApiClient` with the login request, `SessionNotifier`, `LoginScreen`, `FakeMoodServer`, and the `http` package |
| `lectures/lecture-06-async-http-apis/demo/mid/mood_tracker` | After Section 3: a login screen, and the entries come from the server through an `AsyncNotifier` |
| `lectures/lecture-06-async-http-apis/demo/end/mood_tracker` | After Section 5: an empty state, errors with Try again, a time limit, a deliberate retry policy, back to the login screen after a 401, and the tests that check them |

The projects ship without platform folders. Copy one out of the repository first:

```bash
cp -r lectures/lecture-06-async-http-apis/demo/starter/mood_tracker ~/flutter-work/l06
cd ~/flutter-work/l06
flutter create --platforms=android,ios,web .
flutter pub get
flutter test
flutter run -d chrome
```

!!! warning "Flutter 3.50.2 or later is required"
    The projects need Dart 3.14.2 or later (`sdk: ^3.14.2` in `pubspec.yaml`), which comes with Flutter 3.50.2 and later; with an older Flutter, `flutter pub get` fails. Run `flutter upgrade` first (see [Getting Ready](../../resources/GETTING_READY.md), Step 3).

Copy `demo/mid` and `demo/end` out the same way, each into its own folder (for example `~/flutter-work/l06-mid` and `~/flutter-work/l06-end`), and complete them with the same four commands.

### Running `mid` and `end`: with the course backend, or with demo data

From `mid` on, the app talks to the course backend, `mood-tracker-api`, and needs to know its address. Start the backend and create the synthetic demo account with the commands in its README: [Setup](../../mood-tracker-api/README.md#setup), steps 1 to 4 (Python 3.11 or newer). The README also explains how to make a token last a whole lecture ([Environment Variables](../../mood-tracker-api/README.md#environment-variables)) and how to reset the data ([Database schema changes](../../mood-tracker-api/README.md#database-schema-changes)). You can also register an account of your own in the app.

Then pass the address when you start the app. It comes from a small settings file:

```bash
# Chrome or desktop, with the backend on this computer
flutter run -d chrome --dart-define-from-file=config/dev.json

# Android emulator: inside the emulator, 10.0.2.2 is your computer
flutter run --dart-define-from-file=config/dev-android.json

# No backend at all: the same app on a fake server, marked DEMO DATA
flutter run -d chrome -t lib/main_mock.dart
```

`config/dev.json` holds one setting:

```json
{
  "API_BASE_URL": "http://localhost:8000"
}
```

The app reads it with `String.fromEnvironment`:

```dart
// lib/data/api_config.dart (lines 14–16), mid checkpoint
/// A setting is not a secret: anyone who has the app can read it. Never put
/// passwords, tokens or demo accounts into a config file.
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');
```

Which address reaches the server depends on where the app runs; the backend README's table [Connecting from Flutter](../../mood-tracker-api/README.md#connecting-from-flutter) is the reference (`localhost` for Chrome, desktop and the iOS Simulator, `10.0.2.2` for the Android emulator, your computer's network address for a phone).

<div class="grid" markdown>
<figure markdown>
![The Mood Tracker history with a red DEMO DATA banner in the bottom corner: 5 entries, average 6.8, five cards](images/end-history-demo-data.png){ width="260" }
<figcaption><code>lib/main_mock.dart</code>: demo data from <code>FakeMoodServer</code>.</figcaption>
</figure>
<figure markdown>
![A screen that says: No usable server address (API_BASE_URL). Start the app with: flutter run --dart-define-from-file=config/dev.json, or, without a server, with demo data: flutter run -t lib/main_mock.dart](images/end-no-server-address.png){ width="260" }
<figcaption>Started without a settings file.</figcaption>
</figure>
</div>

!!! warning "Android emulator, iOS Simulator, macOS desktop and phones: documented, not tried"
    The course authors ran the app in Chrome and in tests only. The steps below come from reading the files that `flutter create` generates; nobody has run them on an emulator, a simulator or a device yet. If you try them, tell the instructor what happened.

    - **Android emulator:** `http://10.0.2.2:8000` is plain HTTP, which Android refuses by default. Add the element `<application android:usesCleartextTraffic="true"/>` inside `<manifest>` in `android/app/src/debug/AndroidManifest.xml` (the file `flutter create` generates there holds only the INTERNET permission), so that only the debug build allows it. Android's documentation says this attribute is being deprecated and will be ignored for apps that target API level 38 or later; it works for the API level Flutter 3.50 targets, and the long-term route is a debug-only [Network Security Configuration](https://developer.android.com/privacy-and-security/security-config). A release build also needs `<uses-permission android:name="android.permission.INTERNET"/>` in `android/app/src/main/AndroidManifest.xml`.
    - **macOS desktop:** add the entitlement `com.apple.security.network.client` to both `macos/Runner/DebugProfile.entitlements` and `macos/Runner/Release.entitlements`; Flutter's macOS guide asks for the same change in both files. Without it the sandboxed app cannot send requests at all, in debug or release.
    - **iOS Simulator:** use the name `localhost`, not `127.0.0.1`: App Transport Security still allows plain connections to `localhost`, but not to an IP address (backend README).
    - **A phone:** see the backend README. Android needs the debug-only cleartext exception, and an iPhone needs an App Transport Security (ATS) exception for your computer's address (`NSExceptionDomains`, or `NSAllowsLocalNetworking`, in `ios/Runner/Info.plist`), removed again before any release.

    Never ship a release build with a cleartext exception.

---

## 1. Today's Target (5 min)

In Lecture 5 the entries were in the app's memory. Today they live on a server: the course backend. The app logs in, asks the server for the entries, and shows them.

<div class="grid" markdown>
<figure markdown>
![The Log in screen: "Mood Tracker keeps your entries on the course server.", Email and Password fields, a Log in button and "No account yet? Create one"](images/end-login.png){ width="260" }
<figcaption>Signed out: every address shows the login screen.</figcaption>
</figure>
<figure markdown>
![The history after logging in to the real backend with the seeded demo account: 8 entries, average 6.5, seven synthetic notes and one entry without a note, one note with Polish letters, times in local time](images/end-history-real-backend.png){ width="260" }
<figcaption>The seeded demo account on the real backend.</figcaption>
</figure>
</div>

In class, the instructor logs in, opens an entry, then stops the server and opens another entry, starts the server again and taps Try again.

??? question "What did the app have to handle that the Lecture 5 app never had to?"
    Waiting: the list is not there at once. Failure: the server may be down, slow or send something unexpected. Logging in: the server answers only a signed-in user. A common answer is "the app copies the database", but it does not: it asks for the entries each time it needs them, and keeps only what it shows.

---

## 2. The Starting Model: A List That Is Simply There (10 min)

In `starter`, the repository answers at once, and the notifier's first state is whatever it returns:

```dart
// lib/data/mood_repository.dart (lines 9–18), starter checkpoint
abstract class MoodRepository {
  /// All stored entries, newest first.
  List<MoodEntry> getAll();

  /// Stores a new entry and returns it.
  ///
  /// The repository, not the caller, gives the entry its ID and its creation
  /// time, just as the server will in Lecture 6.
  MoodEntry add({required int score, String? note});
}
```

```dart
// lib/state/mood_entries_notifier.dart (lines 27–32), starter checkpoint
class MoodEntriesNotifier extends Notifier<List<MoodEntry>> {
  @override
  List<MoodEntry> build() {
    // The first state comes from the repository.
    return ref.watch(moodRepositoryProvider).getAll();
  }
```

??? question "Predict: `getAll` must now ask a server. The answer takes 300 ms, or never comes. What must change in its signature? What should the history show during those 300 ms? And if the answer is an error? (1 minute alone, then in pairs)"
    `getAll` can no longer return a `List<MoodEntry>`, because the list does not exist yet when the function returns. It returns a `Future<List<MoodEntry>>` instead. Besides the list, the history needs a way to show that it is still loading. An error is a third situation of its own, not the same as having no entries.

Five ideas carry the rest of the lecture:

- A **`Future`** is a value that is not there yet: a promise that a result will arrive later, either a value or an error. `Future<List<MoodEntry>>` means "a list of entries, later".
- **`async` and `await`**: a function marked `async` returns a `Future`. Inside it, `await` waits for another `Future` to complete. While that function waits, the rest of the app keeps running: Flutter keeps drawing and handles taps. `await` does not start a second thread, and it does not make heavy computation run in parallel.
- An **HTTP request** goes to an address such as `http://localhost:8000/moods` with a method (`GET` to read, `POST` to send), headers and sometimes a body. The **response** has a **status code** (200 or 201 for success, 401 "who are you?", 404 "no such thing", 422 "this input is invalid", 5xx "the server had a problem") and a body.
- **JSON** is the text format of the bodies: `{"entries": [...], "total": 8}`. Decoding JSON turns that text into Dart maps and lists, and then, in this app, into typed `MoodEntry` objects.
- Dart runs your code **one task at a time**. Waiting for the network costs that thread nothing: the request is handed to the platform, and when the answer arrives, the rest of the `async` function is scheduled to run.

!!! note "Futures and streams"
    A `Future` delivers one value, later. A `Stream` delivers many values over time, such as live updates from a server. Today uses Futures only.

---

## 3. Starter → Mid: A Login, a Request and a List (20 min)

### The login request

The server's contract is in the [backend README, API Contract](../../mood-tracker-api/README.md#api-contract), and the running server shows the same contract as an interactive page at `http://localhost:8000/docs`. Logging in is unusual: `POST /auth/login` takes a **form**, not JSON, and the field called `username` holds the email. The answer contains an `access_token`.

The request is prepared in `starter`:

```dart
// lib/data/api_client.dart (lines 22–48), starter checkpoint
  /// POST /auth/login. Returns the access token.
  ///
  /// The body is an OAuth2 password form, not JSON:
  /// `username=<email>&password=<password>`. Given a Map, package:http sends
  /// exactly that, as `application/x-www-form-urlencoded`.
  Future<String> logIn({
    required String email,
    required String password,
  }) async {
    final response = await _send(
      _http.post(
        _url('/auth/login'),
        body: {'username': email, 'password': password},
      ),
    );
    // Here a 401 means a wrong email or password, not an expired session.
    if (response.statusCode == 401) {
      throw LoginFailedException(
        _errorDetail(response) ?? 'Incorrect email or password',
      );
    }
    final json = _decode(response);
    // The answer also holds a refresh token and the token type. Lecture 6
    // keeps only the access token, and only in memory.
    if (json case {'access_token': String token}) return token;
    throw const MalformedResponseException('no access_token in the answer');
  }
```

- `_http` is an `http.Client` that `ApiClient` receives from outside (it is **injected**). The app passes a real one; tests pass a fake one. Whoever creates a client also closes it.
- `if (json case {'access_token': String token})` is a **map pattern**: it matches only if the decoded JSON is a map with a String under `access_token`, and names that String `token`.
- A 401 from the login is a wrong password, shown on the login screen. It is not an ended session (that comes in Section 5).

<figure markdown>
![The login screen with student@example.com typed in, a masked password and the red message "Incorrect email or password"](images/end-login-wrong-password.png){ width="260" }
<figcaption>A 401 from <code>POST /auth/login</code>: a login error.</figcaption>
</figure>

### What happens while the request waits

The first change adds a test file, `test/login_request_test.dart`, that checks `logIn` with a **`MockClient`**: a fake `http.Client` that never touches the network and hands every request to a function in the test. Here the fake holds its answer back until the test releases it. The test records four events in a list:

- **A**, just before it calls `api.logIn(...)`, **without** `await` (it keeps the returned `Future` in a variable);
- **B**, on the line right after that call;
- **C**, after letting every pending task run;
- **D**, after it releases the fake server's answer and then awaits the login.

??? question "Predict: in which order are A, B, C and D recorded? If calling an `async` function waited for the server's answer, what would happen in this test? (1 minute, alone)"
    A, B, C, D. Calling `logIn` runs it only up to its first `await` (the request is now on its way), and then the caller gets a `Future` back at once and continues: B is recorded long before the answer exists. Nothing is blocked while the request waits, so C runs too. Only when the test releases the answer does `logIn` continue after its `await` and finish, and D follows.

    If the call waited for the answer, the test would never reach the line that releases it: it would hang.

```dart
// test/login_request_test.dart (lines 70–101), mid checkpoint
  test('await pauses logIn, not the code that called it', () async {
    final events = <String>[];
    // The server's answer, held back until the test completes it.
    final answer = Completer<http.Response>();
    final client = MockClient((request) => answer.future);
    final api = ApiClient(client, baseUrl: 'http://server.test');

    events.add('before logIn');
    // logIn runs until its first await and then returns a Future at once.
    final login = api.logIn(
      email: 'student@example.com',
      password: 'secret123',
    );
    events.add('logIn returned a Future');

    // Let every pending task run. The request is waiting for the server,
    // and nothing is blocked: this line runs, and so would the UI.
    await Future<void>.delayed(Duration.zero);
    events.add('still waiting for the server');

    answer.complete(tokenAnswer());
    // Only now does logIn continue after its await and finish.
    final token = await login;
    events.add('logIn finished with $token');

    expect(events, [
      'before logIn',
      'logIn returned a Future',
      'still waiting for the server',
      'logIn finished with token-abc',
    ]);
  });
```

### The repository returns Futures

The first live edit changes the repository's interface:

```dart
// lib/data/mood_repository.dart (lines 9–21), mid checkpoint
abstract class MoodRepository {
  /// The newest entries, newest first.
  Future<List<MoodEntry>> getAll();

  /// The entry with this [id], or `null` when there is no such entry.
  Future<MoodEntry?> getById(String id);

  /// Stores a new entry and returns it as the server saved it.
  ///
  /// The server, not the caller, gives the entry its ID and its creation
  /// time.
  Future<MoodEntry> add({required int score, String? note});
}
```

After this edit, `flutter analyze` lists every place that still expects an immediate list. That list is a map of the change: each caller must now wait for an answer that may fail.

### Sending the token

After logging in, every `/moods` request carries the access token in a header:

```dart
// lib/data/api_client.dart (lines 71–77), mid checkpoint
  /// GET [path] with the access token; returns the decoded JSON body.
  Future<Object?> getJson(String path, {required String accessToken}) async {
    final response = await _send(
      _http.get(_url(path), headers: _authorization(accessToken)),
    );
    return _decode(response);
  }
```

```dart
// lib/data/api_client.dart (lines 99–103), mid checkpoint
  /// The header that proves who is asking. The token travels only here and
  /// is never printed or logged.
  Map<String, String> _authorization(String accessToken) => {
    'Authorization': 'Bearer $accessToken',
  };
```

The **access token** is a long string that the server issued at login. `Authorization: Bearer <token>` means "whoever bears this token may act as this user": the server asks for no other proof. That is why the token is treated like a password: it is never printed, logged, written to disk or pasted into a pull request. The app keeps it **in memory only**, in `sessionProvider`:

```dart
// lib/state/session_notifier.dart (lines 5–22), mid checkpoint
/// Who is signed in, kept in memory only.
///
/// The app keeps the access token and nothing else: no refresh token, no
/// password, nothing on disk. After a restart the user logs in again.
/// Secure storage, refresh and logout arrive in Lecture 10.
class Session {
  /// Nobody is signed in.
  const Session.signedOut() : accessToken = null;

  /// Signed in with [token], the access token from POST /auth/login.
  const Session.signedIn(String token) : accessToken = token;

  /// Sent as `Authorization: Bearer <token>` with every /moods request.
  /// Never print or log it.
  final String? accessToken;

  bool get isSignedIn => accessToken != null;
}
```

After a restart, the user logs in again. Keeping the session safely on the phone, refreshing an expired token and logging out come in Lecture 10.

!!! warning "The browser's network tab shows the token"
    In Chrome's developer tools you can see the `Authorization` header of every request. Look at it, but do not screenshot it, project it or paste it anywhere.

### Decoding the answer

`GET /moods` answers `{"entries": [...], "total": n}`. `ApiMoodRepository` turns that into a `List<MoodEntry>`:

```dart
// lib/data/api_mood_repository.dart (lines 25–31), mid checkpoint
  @override
  Future<List<MoodEntry>> getAll() async {
    // GET /moods answers {"entries": [...], "total": n}, newest first, at
    // most 50 entries (the server's default page size).
    final json = await _api.getJson('/moods', accessToken: _token());
    return decodeEntryList(json);
  }
```

```dart
// lib/data/api_mood_repository.dart (lines 77–121), mid checkpoint
/// The entries in the body of GET /moods, in the order the server sent them.
List<MoodEntry> decodeEntryList(Object? json) {
  if (json case {'entries': List<Object?> entries, 'total': int _}) {
    return [for (final entry in entries) decodeEntry(entry)];
  }
  throw const MalformedResponseException('not {"entries": [...], "total": n}');
}

/// One entry as the server sends it:
/// `{"id": 7, "score": 8, "note": "...", "created_at": "2026-12-07T23:29:24Z"}`.
///
/// Fields the app does not use, such as `client_id` and `revision` (added to
/// the server for Lecture 7), are ignored. Anything else that does not match
/// is malformed: the app never guesses a missing value.
MoodEntry decodeEntry(Object? json) {
  return switch (json) {
    {
      'id': int id,
      'score': int score,
      'note': String? note,
      'created_at': String createdAt,
    }
        when score >= 1 && score <= 10 =>
      MoodEntry(
        id: '$id',
        score: score,
        note: note,
        createdAt: _parseUtc(createdAt),
      ),
    _ => throw const MalformedResponseException('not a valid entry'),
  };
}

/// Parses a server time. The server always ends it with Z (UTC), and
/// DateTime.parse then returns a UTC DateTime. The app keeps it in UTC and
/// converts it to local time only for display (formatEntryTime).
DateTime _parseUtc(String text) {
  final time = DateTime.tryParse(text);
  // Without Z or an offset, DateTime.parse would read the time as local
  // time and silently shift it.
  if (time == null || !time.isUtc) {
    throw const MalformedResponseException('created_at is not a UTC time');
  }
  return time;
}
```

**Decoding** happens in two steps. `jsonDecode` (inside `ApiClient`) turns the text into untyped Dart values: maps, lists, numbers and strings. Then `decodeEntry` checks every field's type with one map pattern, as in Flutter's "Fetch data from the internet" cookbook, and builds a typed `MoodEntry`. Three decisions are worth remembering:

- **IDs.** The server's ID is the integer `7`; the app keeps it as the String `'7'` (`id: '$id'`), the type Lecture 5 introduced. Routes stay `/entries/7`. An ID that cannot be a server ID, such as an old link to `/entries/sample-4`, is not found without sending a request (`isServerId` in the same file).
- **Times.** `created_at` ends in `Z`, which means UTC. The model keeps it in UTC; only `formatEntryTime` converts it to the phone's local time, for display.
- **Anything unexpected is an error**, never a guess. A missing field or a wrong type throws `MalformedResponseException`.

```dart
// lib/widgets/mood_card.dart (lines 7–12), mid checkpoint
/// How the app shows the time of an entry, in one place for every screen.
///
/// Times from the server are UTC. They are converted to the device's local
/// time here, for display only; the model keeps UTC.
String formatEntryTime(DateTime time) =>
    DateFormat('EEE, d MMM yyyy · HH:mm').format(time.toLocal());
```

### An `AsyncNotifier` does the first fetch

The shared notifier now waits for the server:

```dart
// lib/state/mood_entries_notifier.dart (lines 9–40), mid checkpoint
/// The repository the app uses: the course backend, with the access token
/// of the current session.
///
/// It watches the session, so a new login creates a new repository with the
/// new token, and every provider that watches this one fetches again.
final moodRepositoryProvider = Provider<MoodRepository>((ref) {
  final session = ref.watch(sessionProvider);
  return ApiMoodRepository(
    ref.watch(apiClientProvider),
    accessToken: session.accessToken,
  );
});

/// The one list of entries that every screen shows, newest first.
///
/// An AsyncNotifier: its state is an AsyncValue, which is loading, data or
/// an error. Declared by hand, without code generation, and not disposed
/// automatically, as in Lecture 5.
final moodEntriesProvider =
    AsyncNotifierProvider<MoodEntriesNotifier, List<MoodEntry>>(
      MoodEntriesNotifier.new,
    );

/// Owns the shared list of entries and the operations that change it.
class MoodEntriesNotifier extends AsyncNotifier<List<MoodEntry>> {
  @override
  Future<List<MoodEntry>> build() async {
    // The first fetch belongs here. Riverpod runs build when a screen first
    // watches the provider, and again when the repository changes. No widget
    // starts the request in its own build method.
    return ref.watch(moodRepositoryProvider).getAll();
  }
```

- An **`AsyncNotifier`** is a notifier whose `build` returns a `Future`. Riverpod runs `build` when a screen first watches the provider, and again when something it watches changes (such as the session), when the provider is invalidated (Try again, the reload after a save) and during automatic retries.
- Its state is an **`AsyncValue`**: one of three things. `AsyncLoading` (the answer has not arrived), `AsyncData` (here is the list) or `AsyncError` (it failed, and here is why).
- **No widget starts the request in its own `build` method.** A widget's `build` runs very often; a request there would be sent again on every rebuild. Watching the provider does not send a new request.

`add` waits for the server and then puts the saved entry on top, as a new list (Lecture 5's rule):

```dart
// lib/state/mood_entries_notifier.dart (lines 42–60), mid checkpoint
  /// Saves a new entry on the server and puts it at the top of the list.
  ///
  /// When saving fails, the exception reaches the caller and the list does
  /// not change. Nothing here sends the request a second time.
  Future<void> add(int score, String? note) async {
    final repository = ref.read(moodRepositoryProvider);
    final entry = await repository.add(score: score, note: note);
    // Only AsyncData is a list on screen. While loading, or after an error,
    // the state may still carry an older list, for example one from before
    // a new login, so never build on that one.
    if (state case AsyncData(:final value)) {
      // A new list, never the old one changed in place (Lecture 5).
      state = AsyncData([entry, ...value]);
    } else {
      // No list on screen: load it again from scratch; it includes the new
      // entry.
      ref.invalidateSelf(asReload: true);
    }
  }
```

The `AsyncData` pattern is not decoration. An independent review of an earlier draft found that building on "whatever list the state carries" could show the previous account's entries to a new user after a failed load.

### One `switch`, one branch per state

```dart
// lib/screens/home_screen.dart (lines 36–67), mid checkpoint
            // One branch for each state the AsyncValue can be in.
            child: switch (entries) {
              AsyncData(:final value) => ListView(
                // Extra space at the bottom, so the button never hides the
                // last card.
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                children: [
                  MoodSummary(entries: value),
                  const SizedBox(height: 24),
                  Text(
                    'History',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final entry in value)
                    MoodCard(
                      entry: entry,
                      // The address carries only the ID. The detail screen
                      // fetches the entry by that ID.
                      onTap: () => context.go('/entries/${entry.id}'),
                    ),
                ],
              ),
              AsyncError(:final error) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  describeFailure(error),
                  textAlign: TextAlign.center,
                ),
              ),
              AsyncLoading() => const CircularProgressIndicator(),
            },
```

### The login gate

Nobody signed in means every address leads to the login screen. One `redirect` in the router decides:

```dart
// lib/router.dart (lines 15–34), mid checkpoint
GoRouter createRouter({String initialLocation = '/'}) {
  return GoRouter(
    initialLocation: initialLocation,
    // Runs before every navigation, and again whenever MoodTrackerApp calls
    // router.refresh() because the session changed.
    redirect: (context, state) {
      // The router's context is inside the ProviderScope, so it can read
      // the session. listen: false: the redirect only needs the current
      // value; MoodTrackerApp takes care of changes.
      final session = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(sessionProvider);
      final onLogin = state.matchedLocation == '/login';
      // Nobody signed in: every address leads to the login screen.
      if (!session.isSignedIn) return onLogin ? null : '/login';
      // Signed in: the login screen has done its job.
      if (onLogin) return '/';
      return null; // stay where you are
    },
```

The redirect returns a new address, or `null` to stay. The router does not notice a login by itself, so `MoodTrackerApp` asks it to check again whenever the session changes:

```dart
// lib/main.dart (lines 22–40), mid checkpoint
class MoodTrackerApp extends ConsumerWidget {
  const MoodTrackerApp({super.key, required this.router});

  /// Decides which screen to show for each address.
  final GoRouter router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // When someone logs in (or the session ends), ask the router to check
    // its redirect again, so that it leaves or shows the login screen.
    ref.listen(sessionProvider, (previous, next) => router.refresh());

    return MaterialApp.router(
      title: 'Mood Tracker',
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      routerConfig: router,
    );
  }
}
```

The router is created in `main`, so after this change use a **hot restart**, not a hot reload.

### Supporting code, prepared and explained briefly

These parts are in `mid` so that the whole app keeps working, but they are not built line by line in class:

- **The detail screen** fetches its entry from the server by ID (`GET /moods/7`), so a link works even for an entry that is not in the loaded history. Its data comes from a `FutureProvider.family`: a provider that takes a parameter, here the ID, and keeps a separate state for each value. With `isAutoDispose: true`, an entry is forgotten when no screen shows it, and fetched again next time.

    ```dart
    // lib/state/mood_entries_notifier.dart (lines 63–71), mid checkpoint
    /// One entry, fetched from the server by its ID: the detail screen's data.
    ///
    /// A family: each ID gets its own state. `isAutoDispose: true` forgets an
    /// entry when no screen shows it any more, so opening it again fetches it
    /// again.
    final moodEntryProvider = FutureProvider.family<MoodEntry?, String>(
      (ref, id) => ref.watch(moodRepositoryProvider).getById(id),
      isAutoDispose: true,
    );
    ```

- **The new-entry screen and the form** wait for the save. The form clears itself only when the entry was saved; if saving fails, the input stays, and the Save button is disabled while a save is on its way.
- **`LoginScreen` and `SessionNotifier`** log in or create an account (registering returns no token, so the app logs in right after).
- **One `http.Client` for the whole app**, created and closed by a provider:

    ```dart
    // lib/state/api_client_provider.dart (lines 7–17), mid checkpoint
    /// The one [http.Client] of the app.
    ///
    /// This provider creates the client, so it also closes it: when the
    /// ProviderScope is disposed (the app ends, or a test finishes), Riverpod
    /// runs onDispose. Tests and the demo without a server replace it with a
    /// fake client through an override.
    final httpClientProvider = Provider<http.Client>((ref) {
      final client = http.Client();
      ref.onDispose(client.close);
      return client;
    });
    ```

- **`FakeMoodServer`** answers the same requests with the same JSON, from memory, with failures planned in advance. Most tests use it (a few use a `MockClient` of their own, or need no server at all), and so does `lib/main_mock.dart`. It is a **controlled substitute**: a check that passes against it shows how the app handles those answers, not that the app works with the real server.

Run `mid` against the backend: the login screen, then a progress indicator, then the list.

---

## 4. Trace the Request (10 min)

!!! question "Sketch: 4 minutes alone, then compare in pairs"
    Draw the path from the moment the history first appears to the cards on screen, through every class it passes. Then mark where each of these three answers from the server ends up in `mid`, and what the user sees:

    1. `{"entries": [], "total": 0}`
    2. a 503 ("service unavailable")
    3. a 401 ("who are you?")

Compare your path with this one:

```mermaid
flowchart TD
  H["HomeScreen.build<br/>ref.watch(moodEntriesProvider)"] -->|"first watch"| N["MoodEntriesNotifier.build()"]
  N --> R["ApiMoodRepository.getAll()"]
  R --> C["ApiClient.getJson('/moods')<br/>Authorization: Bearer …"]
  C -->|"HTTP request"| S[("mood-tracker-api")]
  S -.->|"status code and JSON text"| J["ApiClient: check the status,<br/>jsonDecode"]
  J -.->|"maps and lists"| D["decodeEntryList:<br/>List&lt;MoodEntry&gt; or an exception"]
  D -.->|"AsyncData or AsyncError"| H
  style S fill:#0E749026,stroke:#0E7490
```

Solid arrows are calls on the way out; dotted arrows are the answer on its way back. `mid`'s `ARCHITECTURE.md` has the same path in its "Data flow" section.

??? question "Where do the three answers end up in `mid`?"
    1. **An empty list is data.** `decodeEntryList` returns an empty list, the state is `AsyncData([])`, and the data branch shows a summary with no entries and no cards.
    2. **A 503 is an error.** `ApiClient` throws a `ServerException`, so `build` fails. In `mid`, Riverpod first tries again by itself (more on that in Section 5); if the server keeps failing, the state becomes `AsyncError`, and the screen shows "The server had a problem (503). Try again later."
    3. **A 401 is also just an error in `mid`**, after the same automatic retries. The user sees "Your session has ended. Please log in again." as plain text, with no way to log in again from there.

    Only the first answer means "you have no entries". In `mid`, the first one looks like a broken summary, and nothing helps the user after the other two. Section 5 fixes all three.

---

## 5. Mid → End: When the Answer Is Bad or Missing (20 min)

### A time limit

`mid` waits for an answer forever. `end` gives every request 10 seconds:

```dart
// lib/data/api_client.dart (lines 115–132), end checkpoint
  /// Waits for the answer to a request that is already on its way, at most
  /// [timeout].
  ///
  /// A connection that fails before any answer arrives becomes a
  /// [NetworkException]; no answer in time becomes an [ApiTimeoutException].
  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      // timeout only stops the waiting. It does not cancel the request: the
      // server may still receive it and act on it. (package:http can abort
      // a request with an AbortableRequest since version 1.5.0; this app
      // does not need that.)
      return await request.timeout(timeout);
    } on TimeoutException {
      throw ApiTimeoutException(timeout);
    } on http.ClientException {
      throw const NetworkException();
    }
  }
```

A **timeout** here is a limit on how long the app waits. `Future.timeout` gives up on the waiting and reports a `TimeoutException`; Dart's documentation says the original `Future` "can still complete normally at a later time". The request itself is already on the network and is not stopped. The `http` package can abort a request with an `AbortableRequest`; this app does not use it.

### The history's states in `end`

```dart
// lib/screens/home_screen.dart (lines 36–76), end checkpoint
            // One branch for each state the AsyncValue can be in. An empty
            // list is data, not an error, and gets its own message.
            child: switch (entries) {
              AsyncData(:final value) when value.isEmpty => const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No entries yet. Tap New entry to add your first one.',
                  textAlign: TextAlign.center,
                ),
              ),
              AsyncData(:final value) => ListView(
                // Extra space at the bottom, so the button never hides the
                // last card.
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                children: [
                  MoodSummary(entries: value),
                  const SizedBox(height: 24),
                  Text(
                    'History',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final entry in value)
                    MoodCard(
                      entry: entry,
                      // The address carries only the ID. The detail screen
                      // fetches the entry by that ID.
                      onTap: () => context.go('/entries/${entry.id}'),
                    ),
                ],
              ),
              AsyncError(:final error) => LoadErrorView(
                error: error,
                // asReload: start again from scratch, with a progress
                // indicator and with the automatic retries available again.
                onRetry: () =>
                    ref.invalidate(moodEntriesProvider, asReload: true),
              ),
              // retrying: Riverpod waits before trying again by itself.
              AsyncLoading() => LoadingView(retrying: entries.retrying),
            },
```

- The first branch has a **guard**, `when value.isEmpty`: an empty list gets its own message.
- `LoadErrorView` (in `lib/widgets/load_error_view.dart`) shows why loading failed and a **Try again** button. Try again calls `ref.invalidate(moodEntriesProvider, asReload: true)`: the state becomes an `AsyncLoading` (which still carries the old error), so the progress indicator shows, and `build` runs again from scratch. Why `asReload: true` matters is explained with the retry policy below.
- `LoadingView` says "Loading failed. Trying again…" while Riverpod waits to try again by itself.

### Which failures are tried again

Riverpod 3 retries a provider that fails while it is being built, **automatically**: by default up to 10 times, waiting from 200 ms and doubling up to 6.4 s, for any failure except a programming error (an `Error`) or an error passed on from another provider (a `ProviderException`). `mid` keeps that default on purpose, as the contrast. It retries a wrong token, broken data and a missing entry just as eagerly as a server that is briefly down, and it makes every failure scenario depend on timing.

`end` sets the policy explicitly:

```dart
// lib/state/mood_entries_notifier.dart (lines 27–50), end checkpoint
/// Riverpod's automatic retry for reading entries, made explicit.
///
/// By default Riverpod 3 retries a provider that failed while loading up to
/// 10 times, whatever the error. Most failures here would only fail again:
/// a 401 needs a new login, malformed data stays malformed, a 404 stays a
/// 404, and a timeout has already made the user wait. So only a failure that
/// may pass by itself is tried again: no connection at all, or 502, 503 or
/// 504 from the server. At most twice, after 1 and after 2 seconds; then the
/// screen shows the error and a Try again button. Writes never use this: a
/// failed save is not repeated automatically.
///
/// Riverpod counts the retries of a provider and starts counting from zero
/// only when a load starts from scratch: a reload (Try again uses one), a
/// new login, or a new provider. A success does not reset the count. Every
/// load in this app starts from scratch, so each one gets at most two.
Duration? retryTransientReads(int retryCount, Object error) {
  const delays = [Duration(seconds: 1), Duration(seconds: 2)];
  if (retryCount >= delays.length) return null;
  final mayPass =
      error is NetworkException ||
      (error is ServerException &&
          const [502, 503, 504].contains(error.statusCode));
  return mayPass ? delays[retryCount] : null;
}
```

A retry function receives how many retries have happened so far and the error, and returns how long to wait before the next try, or `null` for "do not try again". `moodEntriesProvider` and the detail screen's `moodEntryProvider` both pass it as `retry: retryTransientReads` (you will see the declaration in the next subsection).

**The count is per load from scratch.** Riverpod starts counting retries from zero only when a load starts from scratch: a reload, a new login, or a new provider. A success does not reset the count. That is why Try again uses `asReload: true`: a plain `invalidate` would continue the old count, and once the automatic retries had been used up, a failure after Try again would get none (the course authors checked this with a probe test). Every load in `end` starts from scratch, so each one gets at most two automatic retries; the test "Try again gets the automatic retries again" checks it.

Automatic retry and **Try again** are different things: the first is the app's policy for failures that may pass by themselves; the second is the user's decision, after the app has said what went wrong.

### The list belongs to whoever is signed in

In Lecture 5, the list of entries lived as long as the app, and `mid` kept that rule. In `end`, `moodEntriesProvider` is deliberately **auto-disposed**:

```dart
// lib/state/mood_entries_notifier.dart (lines 52–69), end checkpoint
/// The one list of entries that every screen shows, newest first.
///
/// An AsyncNotifier: its state is an AsyncValue, which is loading, data or
/// an error. Declared by hand, without code generation.
///
/// `isAutoDispose: true`, unlike Lecture 5: the list exists only while a
/// screen shows it, because it belongs to whoever is signed in. While an
/// AsyncNotifier loads again, or after an error, Riverpod keeps its previous
/// value in the state, and after a new login that value would be the
/// previous person's list. When a session ends, the app shows the login
/// screen, which shows no list, so Riverpod throws the list away; the next
/// login starts with a new provider that has no previous value.
final moodEntriesProvider =
    AsyncNotifierProvider<MoodEntriesNotifier, List<MoodEntry>>(
      MoodEntriesNotifier.new,
      isAutoDispose: true,
      retry: retryTransientReads,
    );
```

This is a **privacy rule**, not a performance trick: data that belongs to the signed-in person must not outlive the session. In Lecture 5 the entries belonged to nobody in particular, so keeping them was harmless; here they are one person's mood journal, and the next person to log in on the same phone must never see them, not even for a moment while their own list loads. A state that carries a list does not have to be shown to leak it: the list only has to be there for some screen, now or after the next change, to show it.

The price is small: when the history is shown again after another screen replaced it, the list is fetched again. The tests "a 401 never lets the next login see the previous list" (in `test/failure_states_test.dart`) and "the list is fetched again when the history is shown again" (in `test/navigation_test.dart`) check both sides.

### Saving is never sent again by itself

The retry policy covers reading only. A failed save stays failed until the user decides:

```dart
// lib/screens/new_entry_screen.dart (lines 28–54), end checkpoint
                MoodEntryForm(
                  onSubmit: (score, note) async {
                    try {
                      // read: a callback needs the notifier once, at the
                      // moment of the tap; it must not subscribe to changes.
                      await ref
                          .read(moodEntriesProvider.notifier)
                          .add(score, note);
                    } on UnauthorizedException {
                      // The session has ended; the router is already
                      // showing the login screen with its own message.
                      return false;
                    } on Exception catch (error) {
                      // Not saved. Say why and keep the input; the user
                      // decides whether to save again. The app never sends
                      // a failed write again by itself.
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(describeFailure(error))),
                        );
                      }
                      return false;
                    }
                    if (context.mounted) context.go('/');
                    return true;
                  },
                ),
```

Why not retry a save? Reading twice does no harm. `POST /moods` creates an entry, and sending it twice can create two. When a save fails without an answer, the app cannot tell whether the server stored it, so repeating it automatically could duplicate it. HTTP's own rules say the same: a client should not automatically repeat a request that is not idempotent (one whose repetition can have a different effect), unless it knows the repeat is safe (RFC 9110, section 9.2.2). Lecture 7 makes saves safe to repeat, with IDs that the phone creates.

`context.mounted` checks that the screen still exists after the `await`: the user may have left it while the request was on its way.

### A 401 ends the session

A **401** response means "the request has no valid credentials". On a `/moods` request it has two shapes: `{"detail": "Not authenticated"}` (no token was sent) and `{"detail": "Could not validate credentials"}` (a bad or expired token). The app treats both the same way: the session is over. Every `/moods` request goes through one method, so the rule lives in one place:

```dart
// lib/data/api_mood_repository.dart (lines 84–98), end checkpoint
  /// Sends one request with the access token. Every /moods request passes
  /// here, so a 401 is handled in one place: [onUnauthorized] ends the
  /// session, and the exception still reaches the caller. A 401 is never
  /// retried: the same token would be refused again.
  Future<Object?> _withToken(
    Future<Object?> Function(String token) request,
  ) async {
    final token = _token();
    try {
      return await request(token);
    } on UnauthorizedException {
      onUnauthorized?.call(token);
      rethrow;
    }
  }
```

`moodRepositoryProvider` connects `onUnauthorized` to the session:

```dart
// lib/state/mood_entries_notifier.dart (lines 15–25), end checkpoint
final moodRepositoryProvider = Provider<MoodRepository>((ref) {
  final session = ref.watch(sessionProvider);
  return ApiMoodRepository(
    ref.watch(apiClientProvider),
    accessToken: session.accessToken,
    // A 401 from any /moods request ends the session; the router then shows
    // the login screen. (The notifier object never changes, so watching it
    // never rebuilds this provider.)
    onUnauthorized: ref.watch(sessionProvider.notifier).expire,
  );
});
```

```dart
// lib/state/session_notifier.dart (lines 60–71), end checkpoint
  /// The server refused [token] (401): forget it, so the router shows the
  /// login screen with a short message.
  ///
  /// Only when [token] is still the current one. A late 401 for a token from
  /// before the last login must not end the new session, and several
  /// requests failing at once end the session only once.
  void expire(String token) {
    if (state.accessToken != token) return;
    state = const Session.signedOut(
      message: 'Your session has ended. Please log in again.',
    );
  }
```

The session changes, `MoodTrackerApp` calls `router.refresh()`, and the redirect you saw in Section 3 does the rest. A 401 from `POST /auth/login` is different: that is a wrong password, handled on the login screen.

### Review an agent's proposal (about 6 min)

In class, a coding agent gets this task on a copy of `mid`. Your job is to review what it proposes.

**Before the agent runs** (1 minute, no AI), write down the intended behaviour of the history after the change and one check that would show it. Then compare with the example.

??? note "An example answer"
    A valid answer shows the entries; an empty answer shows a "no entries" message; a failure (no connection, a 5xx, broken JSON, a timeout) shows why and offers Try again; a 401 returns to the login screen. Check: with the fake server's malformed answer, the history must not say "no entries"; or: a 401 must cause exactly one `GET /moods` request.

**The task**, given to GitHub Copilot (agent mode) or Mistral Vibe with the project open, so that the agent reads `AGENTS.md`:

```text
Read AGENTS.md and ARCHITECTURE.md first. Implement the bounded `GET /moods`
read against the backend's documented JSON contract, using the access token
from the session provider. Inject the client, expose loading/data/empty/error
states, return the user to login on a 401, and verify a valid and a
malformed response. Do not invent fields, place requests inside a widget's
build method, swallow errors as empty data, retry a 401, retry writes, or
store the token anywhere but in memory.
```

If there is no live model or no time, the instructor shows a proposal **written in advance by the course authors**, in the form an agent's answer would take, and says so. Review it exactly as you would review a live one. Answer these questions about it:

1. Which files changed? Did the scope grow?
2. Did it change existing tests? Why?
3. Does a failure ever become an empty list?
4. Is a 401 retried?
5. Where does the token go?
6. Does the summary match the code?
7. What evidence supports accepting it?

??? question "What to look for"
    - **Files and scope:** the time limit in `ApiClient`, the 401 path and the retry policy in the repository and the providers, the states in `HomeScreen`, and tests. A new package, a new layer, a `FutureBuilder` or edits to unrelated screens widen the scope.
    - **Changed tests:** an edited assertion needs a reason. A test changed from "malformed is an error" to "malformed is an empty list" now agrees with a bug; `AGENTS.md` says never to weaken tests to make them pass.
    - **Failures as data:** look for a `catch` that returns `[]`.
    - **401:** look at the `retry:` function. One that retries every error also retries a 401 and broken data.
    - **The token:** only in the `Authorization` header and in `sessionProvider`. A `print`, a `debugPrint`, a log or a file is a finding.
    - **Summary versus code:** if it says "a 401 returns to login", find the line that ends the session.
    - **Evidence:** the real output of `flutter analyze` and `flutter test`, plus a check written from the task's requirements. A green suite is not enough if the tests encode the wrong behaviour, and a failing test the agent calls "unrelated" is evidence against its own change until shown otherwise.

    The course authors wrote such a check, run through the providers against `FakeMoodServer`: `end` passes all 6 of its tests, `mid` passes 4.


### Evidence: the tests in `end`

`end` adds three test files:

- `test/failure_states_test.dart` (12 tests) plays failure scenarios against `FakeMoodServer`: an empty answer, broken data, no answer at all, a 503, a failed detail, Try again after used-up retries, a 500, four cases of a 401, and a failed save.
- `test/retry_policy_test.dart` (2 tests) checks `retryTransientReads` on its own: which errors it retries, and after how long.
- `test/real_server_test.dart` (7 tests) talks to the **real** backend:

```dart
// test/real_server_test.dart (lines 1–10), end checkpoint
// This file talks to a REAL mood-tracker-api, unlike every other test here,
// which use FakeMoodServer. It is skipped unless a server address is given:
//
//   flutter test test/real_server_test.dart --dart-define-from-file=config/dev.json
//
// Start the server first (mood-tracker-api/README.md, "Setup"). Each run
// registers a new synthetic account with an invented address ending in
// @example.com and a password made up on the spot, so no password is stored
// anywhere. Delete the server's database file to clean up (README,
// "Database schema changes").
```

The two kinds of evidence answer different questions. Tests against the fake show how the app handles answers that you chose, including failures you cannot easily cause on a real server. The real-server test shows that the answers the app expects are the answers the server actually sends: IDs, UTC times, a 404, a 422 for a non-numeric ID, both shapes of a 401, the password rule. When you report results, say which is which.

---

## 6. Predict the Screens (15 min)

Run `end` on the fake server, already signed in, with a planned scenario:

```bash
flutter run -d chrome -t lib/main_mock.dart --dart-define=MOCK_SIGNED_IN=true --dart-define=MOCK_SCENARIO=malformed-then-ok
```

Before each run, write down alone: which states you will see, in which order, and how many `GET /moods` requests the fake server will receive. Then run it and compare in pairs.

??? question "1. `malformed-then-ok`: the first answer is broken JSON, every later answer is the five entries."
    Loading, then the error "The server sent data the app does not understand." with Try again. **One request**: broken data is not something that passes by itself, so `retryTransientReads` returns `null`. Tap Try again: loading, then the five entries. Two requests in total.

    ![The history showing a crossed-out cloud icon, "The server sent data the app does not understand." and a Try again button, with the DEMO DATA banner](images/end-error-malformed-demo-data.png){ width="260" }

    In `mid`, the same scenario shows the list after a moment, with no message at all: Riverpod's default retry asked again after 200 ms. The test "malformed data is an error, and Try again loads the list" in `test/failure_states_test.dart` checks the `end` behaviour.

??? question "2. `unavailable-then-ok`: the first two answers are 503, then the five entries."
    Loading, then "Loading failed. Trying again…" while the app waits 1 second, the same message while it waits 2 seconds, then the five entries. **Three requests**, and the user pressed nothing: a 503 may pass by itself, so the policy retries it, and the third answer is the list. The test "a 503 is retried by itself, at most twice" in `test/failure_states_test.dart` checks the policy.

??? question "3. `expired`: the first answer is a 401, every later answer is the five entries. Log in again (any email and password work on the fake). How many requests in total, and why does the list appear without pressing anything?"
    Loading, then the login screen with "Your session has ended. Please log in again." After logging in, loading, then the five entries. **Two requests**: the 401 is not retried. Nobody asks for the list again by hand: while the login screen is shown, no screen watches the list, so Riverpod throws the auto-dispose list provider away. After the login, the router shows the history again, the history watches the list, and a new provider runs `MoodEntriesNotifier.build`, with the new session's repository: a fresh fetch, with no list from before.

    ![The login screen with a highlighted message "Your session has ended. Please log in again." above the Email and Password fields, with the DEMO DATA banner](images/end-session-ended-demo-data.png){ width="260" }

    The test "returns to the login screen with a message, not retried" (group "a 401") checks it.

---

## 7. Recap and Individual Check (10 min)

Answer these three questions alone, on paper, without generative AI; the documentation and the code are allowed. This page does not give the answers: check yours against Sections 5 and 6 and the code, then compare with a partner. (Lab 6 has an individual check of its own, about your refresh code.)

1. The server answers with a 503 (or with broken JSON). Why must the history not show an empty list, and what does the `end` app show instead?
2. `ApiClient._send` uses `request.timeout(...)` with 10 seconds. After 10 seconds without an answer, what happens to the request, and what happens in the app?
3. A request to `/moods` returns 401. What does the app do, and why does it not retry the request?

### Next

- **Lab 6 (straight after this lecture):** add a **Refresh** action to the history that keeps the last list on screen while it refreshes, and after a refresh fails. You start from a prepared copy of `end` with a slow fake server, so no backend and no login are needed. Details: [Lab 6](../../labs/lab-06-http-api/README.md).
- **Lecture 7: persistence and offline synchronisation.** Entries are saved on the phone first and sent later, with IDs created on the phone, so that sending a save twice is safe.

---

## Team Project: Sprint 3

Sprint 3 brings API integration, authentication and persistence to **your own product** (not the Mood Tracker). Whatever your backend, keep today's boundaries:

- A repository in `lib/data/` whose methods return Futures.
- An `AsyncNotifier` in `lib/state/` whose `build` does the first fetch, and whose state covers loading, data, empty and error.
- A deliberate retry policy, written down.
- No requests in a widget's `build`.

!!! note "Your team's backend"
    - **The course backend:** reuse the minimal login as taught today.
    - **Firebase or Supabase:** sign in with the platform's client SDK. The SDK manages tokens and the session itself, so check in its documentation how and where it stores the session, and record that in `ARCHITECTURE.md`. Authorisation must be enforced on the server, with [Firebase Security Rules](https://firebase.google.com/docs/rules) or [Supabase Row Level Security](https://supabase.com/docs/guides/database/postgres/row-level-security). A check in the app is not authorisation: anyone can change the app.

Settings that differ between environments, such as a server address, go in `config/<env>.json` and reach the app through `--dart-define-from-file`. Settings are not secrets, and no demo account or password goes into a release configuration ([Launch guide, section 4](../../guides/launch/README.md#release-engineering)). Update `AGENTS.md` and `ARCHITECTURE.md` in the same pull request as the code, using the templates in Section 7 of the [Agentic SDLC guide](../../guides/agentic-sdlc/README.md#7-templates). Saving data on the phone comes in Lecture 7, and keeping the session safely on the phone in Lecture 10.

---

## Quick Quiz

<quiz>
`logIn` is an `async` function that awaits an HTTP request. A screen calls `final future = api.logIn(...);` without `await`, and on the next line prints "sent". When is "sent" printed?

- [ ] After the server has answered the login
- [x] Right away, while the request is still on its way
- [ ] Not at all, because the Future is not awaited
- [ ] When the login fails with an exception
</quiz>

<quiz>
A recipe app keeps the user's access token in memory. Where should it travel with each request to a protected endpoint?

- [ ] In the address, as `?token=...`
- [ ] In the JSON body of every request, including GET requests
- [ ] In a file that the app writes once and the server reads
- [x] In the `Authorization` header, as `Bearer <token>`
</quiz>

<quiz>
A read request fails. Which failure is it reasonable to try again automatically, after a short wait?

- [ ] A 401, because the token may work the second time
- [ ] Broken JSON, because the next answer may be complete
- [x] A 503, because the server may be back in a moment
- [ ] A 404, because the entry may appear by then
</quiz>

<quiz>
A server sends `"created_at": "2026-12-07T23:29:24Z"`. What should the app's model keep?

- [x] A UTC `DateTime`, converted to local time only when it is shown
- [ ] A local `DateTime`, converted once while the JSON is decoded
- [ ] The original text, parsed again on every screen that shows it
- [ ] The text without the `Z`, so that it reads as local time
</quiz>

<quiz>
A recipe app must load `GET /recipes` when its home screen first appears. Where should that request start?

- [ ] In the home screen widget's `build` method
- [ ] In a `FutureBuilder` inside the home screen's `build`
- [x] In an `AsyncNotifier`'s `build`, which the screen watches
- [ ] In `main`, before `runApp`, so the list is ready in time
</quiz>

<quiz>
All of a team's tests run against a fake server and pass. What do they show?

- [ ] That the app works with the real server
- [x] That the app handles the answers the fake gives
- [ ] That the real server's contract has not changed
- [ ] That the app behaves the same on every device
</quiz>

---

## Further Reading

- [Mood Tracker API](../../mood-tracker-api/README.md): the backend's setup, contract, errors and the "Connecting from Flutter" table.
- [Flutter: Fetch data from the internet](https://docs.flutter.dev/cookbook/networking/fetch-data): the decoding pattern used today, and why requests do not belong in `build`.
- [Dart: Asynchronous programming: futures, async, await](https://dart.dev/libraries/async/async-await): the same ideas with small exercises.
- [Agentic SDLC: From Idea to Merge](../../guides/agentic-sdlc/README.md): the pull-request and `ARCHITECTURE.md` templates for your team.

## Code and Verification

The code on this page is quoted from the `demo/starter`, `demo/mid` and `demo/end` projects; each excerpt names its file and lines.

Checked with **Flutter 3.50.3 / Dart 3.14.3**, with http 1.7.0, flutter_riverpod 3.5.0 and go_router 18.2.0. In all three projects `dart format` changes nothing and `flutter analyze` reports no issues. The tests pass: 35 in `starter`, 64 in `mid`, and 78 in `end`, where the 7 real-server tests are skipped without a server address. Every other test runs against `FakeMoodServer` or a `MockClient`, not the real server.

Against a copy of the real course backend (whose own 173 tests passed): `test/real_server_test.dart` passed all 7 tests in `end` and in a copy of `mid` with the same file added. The seeded demo account, read through the app's own request path, gave 8 entries with UTC times. The web build of `end`, driven in headless Chrome, showed "Incorrect email or password" for a wrong password and, for the seeded account, 8 entries with an average of 6.5, Polish letters intact and times in local time. With a server whose tokens lasted 1 minute, the next `GET /moods` after the expiry got a 401, and the app ended the session with "Your session has ended. Please log in again." After a new login, the list started loading with no value left from the ended session, then showed the new session's entries. A probe test showed that a plain `invalidate` after the automatic retries were used up allowed no new automatic retry, which is why Try again uses `asReload: true`.

The screenshots are static captures of web builds of `end` at 800 × 900. Only the login screens and the real-backend history show the real service; the screen started without a settings file talks to no server; the others are of `FakeMoodServer`, marked by the DEMO DATA banner.

**Not run:** `flutter run` on any device; an Android emulator, an iOS Simulator, macOS desktop or a physical phone (the platform steps under "Get the Code" come from reading the generated files); a hot reload or hot restart in a browser; a live coding-agent run of the review in Section 5.

**Known limits, stated in the code:** the app shows the first 50 entries only; after a 401 while saving, the typed note is lost; a save that timed out may still have been stored; there is no logout yet (Lecture 10).

## Sources

Official documentation and standards. Flutter, Riverpod and the packages change often, so re-check before relying on details.

- Dart: [Asynchronous programming: futures, async, await](https://dart.dev/libraries/async/async-await), [Asynchronous programming: Streams](https://dart.dev/libraries/async/using-streams); API reference: [DateTime.parse](https://api.flutter.dev/flutter/dart-core/DateTime/parse.html), [DateTime.toLocal](https://api.flutter.dev/flutter/dart-core/DateTime/toLocal.html), [Future.timeout](https://api.flutter.dev/flutter/dart-async/Future/timeout.html)
- Flutter: [Fetch data from the internet](https://docs.flutter.dev/cookbook/networking/fetch-data), [Make authenticated requests](https://docs.flutter.dev/cookbook/networking/authenticated-requests), [Building macOS apps](https://docs.flutter.dev/platform-integration/macos/building) (the network client entitlement)
- Packages: [http](https://pub.dev/packages/http) (testing with `MockClient`, aborting requests) and its [changelog](https://pub.dev/packages/http/changelog); go_router topic [Redirection](https://pub.dev/documentation/go_router/latest/topics/Redirection-topic.html)
- Riverpod: [What's new in Riverpod 3.0](https://riverpod.dev/docs/whats_new), [Automatic retry](https://riverpod.dev/docs/concepts2/retry), [Family](https://riverpod.dev/docs/concepts2/family), [Automatic disposal](https://riverpod.dev/docs/concepts2/auto_dispose)
- HTTP: RFC 9110, HTTP Semantics: [Idempotent methods](https://www.rfc-editor.org/rfc/rfc9110#name-idempotent-methods), [401 Unauthorized](https://www.rfc-editor.org/rfc/rfc9110#name-401-unauthorized)
- Android: [the `<application>` element](https://developer.android.com/guide/topics/manifest/application-element) (`android:usesCleartextTraffic`)
- Team project: [Firebase Security Rules](https://firebase.google.com/docs/rules), [Supabase Row Level Security](https://supabase.com/docs/guides/database/postgres/row-level-security)
- Course: the [Mood Tracker API README](../../mood-tracker-api/README.md), the [Launch guide](../../guides/launch/README.md#release-engineering), section 4
