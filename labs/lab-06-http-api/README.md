# Lab 6: Async Data and Refresh

<!-- glossary-skip: branch -->

<div class="lab-meta" markdown>
<div class="lab-meta__row"><span class="lab-meta__label">Course</span> Multiplatform Mobile Software Engineering in Practice</div>
<div class="lab-meta__row"><span class="lab-meta__label">Duration</span> 90 min in class</div>
<div class="lab-meta__row"><span class="lab-meta__label">Assessment</span> Not graded: from Lab 4 onwards, labs prepare you for the team project</div>
<div class="lab-meta__row"><span class="lab-meta__label">Prerequisites</span> Lecture 6, earlier in this meeting; Lab 5 (the notifier, the agent workflow and the pull request)</div>
</div>

In [Lecture 6](../../lectures/lecture-06-async-http-apis/README.md), the Mood Tracker started loading its entries from a server: the history shows a progress indicator, then the list, "No entries yet", or an error with Try again, and a 401 sends the user back to the login screen. Until now the list was loaded once. In this lab the user asks for it again: a **Refresh** button loads the list while the old one stays on screen, and if the refresh fails, the old list stays too.

<div class="grid cards" markdown>

- :material-target:{ .lg .middle } **Learning Objectives**

    ---

    By the end of this lab, you will be able to:

    - [ ] Say what an `AsyncValue` holds while a provider loads again, and after that load fails
    - [ ] Start a second load of a provider from scratch, keep showing the list its state still carries, and refuse an overlapping load
    - [ ] Show progress, the old list and a failure at the same time, and keep "no entries" apart from "could not load"
    - [ ] Keep a 401 on the lecture's path (back to the login screen), not on the retry path
    - [ ] Check the request count with an injected server, and record fixture results apart from real-server results in a pull request

- :material-clock-outline:{ .lg .middle } **Time Estimate**

    ---

    | Section | Duration | Priority |
    |---------|----------|----------|
    | Setup and the task | ~10 min | Core |
    | Part 1: Plan the change | ~10 min | Core |
    | Part 2: Refresh | ~35 min | Core |
    | Part 3: Verify and review | ~15 min | Core |
    | Part 4: Empty after a failure, and a 401 | ~12 min | Core |
    | Part 5: Individual check and pull request | ~8 min | Core |
    | Optional extensions | if time allows | Optional |

    These times are a plan, not a measurement. Tell your instructor if a part takes much longer.

</div>

!!! info "Task modes in this lab"
    The AI rules change from part to part:

    | Part | AI coding tools |
    |---|---|
    | Setup, Part 1 | **No.** Your own reasoning; documentation, the lecture page and the code are allowed. Hints after you have written your plan. |
    | Part 2 | **Allowed** (agent-assisted), if you review every change. A route without AI is included. |
    | Part 3 | An agent may help you diagnose a failure; the evidence is what **you** observed. |
    | Part 4 | Write your prediction first; after that, help is allowed. |
    | Part 5 | **No generative AI** for the individual answers. |

    Not using AI costs you nothing. See the [AI tools policy](../../resources/ai-tools-policy.md).

!!! note "Coding agents"
    Both course agents, **GitHub Copilot** (agent mode in VS Code) and **Mistral Vibe**, read `AGENTS.md` if you start them in the `mood_tracker` folder, as in [Lab 4, Part 3.3](../lab-04-interaction-state/README.md). This project's `AGENTS.md` changed again in Lecture 6: read it once yourself. It now says that the first fetch belongs in a provider, that a failure is never shown as an empty list, which errors may be retried automatically and that a new load starts from scratch, that a 401 is never retried, that the list never outlives a session, and where the access token may live.

---

## Setup and the Task (~10 min)

The starter is the Lecture 6 app plus four things prepared for this lab:

- `LabRefreshFixture` (`lib/data/lab_refresh_fixture.dart`): a slow, scripted stand-in for the server. Every answer takes 2 seconds, so a refresh in progress can be seen, and the list answers follow a fixed script.
- `lib/main_lab.dart`: the app on that fixture, **already signed in**. You need no server and no login.
- `ACCEPTANCE.md` with the criteria, and a self-check test.

It does not depend on your Lab 5 work.

!!! warning "Flutter 3.50.2 or later required"
    Run `flutter --version` first. The starter needs Dart 3.14.2 or later (`sdk: ^3.14.2` in `pubspec.yaml`), which comes with Flutter 3.50.2 and later. With an older Flutter, `flutter pub get` stops with *version solving failed*; run `flutter upgrade` (see [Getting Ready](../../resources/GETTING_READY.md), Step 3).

```bash
cd course-materials
git pull
mkdir -p ~/flutter-work/lab6
cp -r labs/lab-06-http-api/starter/mood_tracker ~/flutter-work/lab6/
cd ~/flutter-work/lab6/mood_tracker
flutter create --platforms=android,ios,web .
flutter pub get
git init
git add .
git commit -m "Start from the Lab 6 starter"
git branch -M main
```

Keep the working copy outside a synced folder (OneDrive, iCloud Drive, Dropbox): Flutter writes thousands of build files, and sync tools handle them badly. `flutter create` adds the platform folders and a `.gitignore`; it does not change `lib/`, `test/`, `config/` or `pubspec.yaml`.

Put the starting point on GitHub now, so that Part 5 needs only a push and a pull request. Create an empty repository named `mood-tracker-lab6` (no README, no `.gitignore`), then:

```bash
git remote add origin git@github.com:<your-username>/mood-tracker-lab6.git
git push -u origin main
```

Run the tests:

```bash
flutter test
```

Three tests fail, on purpose. The last line reads `+78 ~7 -3: Some tests failed.`: 78 passed, 7 skipped (the tests against the real server, which need a server address), and 3 failed, all in `test/lab_self_check_test.dart`:

```text
The finder "Found 0 widgets with widget matching predicate: []" (used in a call to "tap()") could
not find any matching widgets.
```

The tests look for a button with the tooltip **Refresh**, and there is none yet. They pass once the task is done.

Start the app on the fixture:

```bash
flutter run -d chrome -t lib/main_lab.dart
```

A "LAB FIXTURE" banner marks it. After 2 seconds the history shows the five entries you know from Lecture 5 (5 entries, average score 6.8). The answers to the list request follow this script:

```dart title="lib/data/lab_refresh_fixture.dart (excerpt)"
/// | Request | Answer |
/// |---|---|
/// | 1 (the first load) | the five sample entries |
/// | 2 | six entries: "Added on another device." is new, on top |
/// | 3 | 500 Internal Server Error; the six entries stay on the server |
/// | 4 and later | an empty list: everything was deleted on another device |
```

To start the script again, restart the app: ++shift+r++ in its terminal, or quit with `q` and run it again.

??? note "Optional: the real backend instead of the fixture"
    The criteria are checked on the fixture. If you also want to try your refresh against the course backend, start it with the commands in its [README](../../mood-tracker-api/README.md) ("Setup", steps 1 to 3; Python 3.11 or newer), then run the app with its real entry point:

    ```bash
    flutter run -d chrome --dart-define-from-file=config/dev.json
    ```

    Log in with an account you create on the login screen ("No account yet? Create one"), or with a demo account you created yourself with the seed script (README, step 4). For targets other than Chrome, see the README's section "Connecting from Flutter". Never paste a password or a token into a prompt, a commit or the pull request. Results from the real server go into their own line of the evidence table; they do not replace the fixture checks.

### The task

> The history gets a **Refresh** action that loads the list from the server again. While it loads, and if it fails, the list that was last loaded successfully stays on screen.

A note on words: **Refresh** is the user's action. In the code it becomes a Riverpod **reload** (Part 1), not Riverpod's own `ref.refresh`, which is a different thing with a similar name.

Open `ACCEPTANCE.md` in the project folder. It is the full text of the criteria; in short:

| Criterion | What must be true |
|---|---|
| **LAB-AC-1** One bounded request, with progress | The app bar has an icon button with the tooltip **Refresh**. A tap sends one `GET /moods`, with the lecture's time limit (10 seconds), and shows a progress indicator until the answer arrives. |
| **LAB-AC-2** No overlapping requests | Tapping Refresh again while a refresh runs sends no second request. Your own test shows it with an injected server. |
| **LAB-AC-3** The list stays visible | While a refresh runs, the entries on screen stay, and the summary still counts them. |
| **LAB-AC-4** A failed refresh keeps the list and offers a deliberate retry | The last successful list stays, with a message that starts with **Could not refresh** and says why, and a **Try again** button. Nothing is retried automatically after a 500. |
| **LAB-AC-5** A successful refresh replaces the list | The new list replaces the old one and the failure message disappears. An empty answer is a result too: "No entries yet. Tap New entry to add your first one.", not the old list and not an error. |

**A 401 is not a failed refresh.** If the server answers a refresh with 401, the lecture's rule applies: the session ends and the login screen says "Your session has ended. Please log in again." After logging in again, the history never shows the list of the ended session.

**Out of scope:** pull-to-refresh, refreshing every few seconds or in the background (no polling, no timers), refreshing a single entry, saving the list on the device (Lecture 7), changing the retry policy or the time limit.

### Exercise 0: State the expected behaviour

Before you open any code, write three short lines, for example in a text file you will later paste into your pull request. Use the fixture's script:

1. During the first refresh (2 seconds), the history shows …; after it, …
2. After the second refresh, the history shows …
3. After **Try again**, the history shows …

??? success "Compare with the criteria"
    1. The five entries and the summary 5 / 6.8, with a progress indicator; then six entries with "Added on another device." on top (6 entries, average score 6.7).
    2. The same six entries, with a message starting "Could not refresh" that names the server problem (500), and a Try again button.
    3. "No entries yet. Tap New entry to add your first one.": the list is empty because the server said so, not because something failed.

---

## Part 1: Plan the Change (~10 min)

!!! abstract "TL;DR"
    A refresh is a second load of the same provider. Riverpod can run that second load in two ways, which leave different things in the `AsyncValue` and treat the automatic retries differently; `AGENTS.md` says which one this project uses. Decide which states show the list, and where the "one request at a time" rule lives.

### How the history decides what to show today

```dart title="lib/screens/home_screen.dart (excerpt)"
            child: switch (entries) {
              AsyncData(:final value) when value.isEmpty => const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No entries yet. Tap New entry to add your first one.',
                  textAlign: TextAlign.center,
                ),
              ),
              AsyncData(:final value) => ListView(
```

```dart title="lib/screens/home_screen.dart (excerpt)"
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

A pattern such as `AsyncError(:final error)` matches the **class** of the state. The first branch that matches wins.

### What an AsyncValue holds during a second load

In Lecture 6, a state was loading, data or an error. During a second load it can be more than one of these at once: Riverpod keeps the last value (and the last error) in the new state. Which class the state has depends on **how** the second load started. From the [`AsyncValue` API reference](https://pub.dev/documentation/flutter_riverpod/latest/flutter_riverpod/AsyncValue-class.html) and the flutter_riverpod 3.5.0 source:

| How the provider loads again | While it loads | If that load fails |
|---|---|---|
| **A refresh**: `ref.invalidate(provider)`, `ref.refresh(provider)` or, inside the notifier, `ref.invalidateSelf()` | Still an `AsyncData` holding the last list; its `isLoading` (and `isRefreshing`) is true | An `AsyncError` that still holds the last list: `hasValue` is true |
| **A reload**: `ref.invalidate(provider, asReload: true)` or `ref.invalidateSelf(asReload: true)` (`ref.refresh` has no such option), or something the provider watches changed | An `AsyncLoading` that may still carry the last list (`isReloading` is true) | An `AsyncError` that may still carry the last list |
| **An automatic retry** (the retry policy, `retryTransientReads`) | An `AsyncLoading` whose `retrying` is true; it may still carry the last list | After the last try, an `AsyncError` |

Useful properties on every `AsyncValue`: `isLoading`, `hasValue`, `hasError`, `value` (the list it holds, or `null`), `error`, and `requireValue` (the list, or an exception if there is none).

Two more facts from the project's `ARCHITECTURE.md` matter for this task:

- **Retries are counted per provider.** Riverpod starts counting from zero only when a load starts from scratch (a reload, or a new provider), not after a success. A refresh without `asReload: true` therefore shares whatever retries earlier loads left over. That is why `AGENTS.md` asks every new load to start from scratch, with `asReload: true`, as Try again and `add` already do.
- **The list never outlives a session.** `moodEntriesProvider` is auto-dispose: when a session ends, the login screen replaces the history, nothing shows the list, and Riverpod throws it away. The next login starts with a new provider that has no previous value. `AGENTS.md` adds: never show a value that an `AsyncLoading` or `AsyncError` still carries from before a login.

Apply the table and `AGENTS.md`'s rule for new loads to your refresh: which state will it produce while it loads, and after it fails? Exercise 1.1 asks for exactly that.

### 1.1 Exercise 1.1: Name the states

For each moment, write the class of the state and the values of `isLoading` and `hasValue` that your design will produce:

| Moment | Class | `isLoading` | `hasValue` | What the screen should show |
|---|---|---|---|---|
| The first load (no list yet) | | | | |
| The first refresh, while it runs | | | | |
| After the second refresh failed with 500 | | | | |
| After Try again returned an empty list | | | | |
| The first load after logging in again after a 401 | | | | |

### 1.2 Exercise 1.2: Plan the change

Name the files you will change and the ones you will not. Write where the "one request at a time" rule lives, and what the Refresh button calls.

### 1.3 Exercise 1.3: Choose your checks

For each criterion, and for the 401 rule, write how you will show it: a test (the self-check, or your own) or a step in the running app.

### 1.4 Explain your plan to a partner (~2 min)

Take turns. The listener asks one question: *"Which state does your screen get right after logging in again, and what does it show then?"*

??? tip "Hint 1: The notifier or the screen?"
    Sort the criteria. Sending one request and refusing an overlapping one are about the data: they belong to the notifier. Progress, the list staying, and the "Could not refresh" message are about the screen.

??? tip "Hint 2: Which files"
    Two files in `lib/`: a new method in `lib/state/mood_entries_notifier.dart`, and the button plus what each state shows in `lib/screens/home_screen.dart`. A test file in `test/`. Nothing in `lib/data/` changes: the request, the time limit, the retry policy and the 401 path of the first load are reused as they are. `ARCHITECTURE.md` changes in the same pull request.

??? tip "Hint 3: The order of the branches"
    List the states from Exercise 1.1 that must show the list and the ones that must not. Then put the branches in an order in which no state reaches the wrong branch first.

### Self-Check: Part 1

- [ ] Your plan names the files you will change and the ones you will not.
- [ ] You can say which state your refresh produces while it loads and after it fails, and which of your branches will show each.
- [ ] Every criterion and the 401 rule has a planned check.
- [ ] You explained the plan to a partner.

---

## Part 2: Refresh (~35 min)

!!! abstract "TL;DR"
    One notifier method starts a new load from scratch, and does nothing while a load runs. The history gets a Refresh button and learns to show a list that a loading or failed state still carries: the old list with a progress indicator, or with a "Could not refresh" message and Try again. Your own test counts the requests.

Start a branch for the change:

```bash
git switch -c refresh
```

You can implement this part by hand (2.1 to 2.3) or delegate it to an agent (read 2.4 first). Either way, the requirements in 2.1 to 2.3 apply, and you must be able to explain every line.

### 2.1 Exercise 2.1: The notifier method (LAB-AC-1, LAB-AC-2)

Add a method to `MoodEntriesNotifier` that loads the list again. It must:

1. use the same request as the first load, so that the time limit, the retry policy and the 401 rule apply unchanged (no new request code, no timer);
2. start the load from scratch, as `AGENTS.md` asks, so that it gets its own automatic retries;
3. do nothing while a load is already running.

The notifier already has one method that loads the list again, at its end:

```dart title="lib/state/mood_entries_notifier.dart (excerpt)"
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

`add` reloads only when there is no list on screen. Your refresh starts while a list is on screen; the experiment below shows what the starter's screen does with that.

??? tip "Hint 1"
    The provider already knows how to load the list: its `build`. Your method does not fetch anything itself; it makes Riverpod run `build` again, in the way `AGENTS.md` asks for a new load.

??? tip "Hint 2"
    "Is a load running?" is a property of the state (Part 1). Check it first, and return when it is true.

??? tip "Hint 3"
    The whole method fits in two statements. The button can use the same property of the state to disable itself: an `IconButton` whose `onPressed` is `null` is shown disabled.

??? question "Experiment: your method with the starter's screen (predict first, ~2 min)"
    Before you change the `switch` (Exercise 2.2), add the button from 2.2's boilerplate and let it call your method. Predict what the history shows during the first refresh and after the second one (the 500), then run the app and the self-check.

    ??? success "What happens, and why"
        During the first refresh the five entries disappear and the full-screen progress indicator of the first load appears for 2 seconds; then the six entries. After the second refresh, the six entries give way to the full-screen error with Try again. The first two self-check tests fail, both finding no entries where they expect them. The list was in the state all the time (`hasValue` is true): during the refresh the state is an `AsyncLoading` that still carries the list, and after the failure an `AsyncError` that still holds it. The starter's `switch` shows the list in neither case: those states reach its `AsyncLoading()` branch and its `AsyncError` branch, which show `LoadingView` and `LoadErrorView`. Changing the method would not help: a refresh without `asReload: true` keeps the list on screen while it loads, but not after a failure, and it shares the retries left over from earlier loads (Part 1). The fix belongs in the screen.

### 2.2 Exercise 2.2: The button and what the history shows (LAB-AC-1, 3, 4, 5)

In `HomeScreen`:

- an icon button in the app bar with the tooltip exactly **Refresh** (the self-check finds it by its tooltip);
- while a refresh runs: the old list and the summary, plus any progress indicator (a `LinearProgressIndicator` above the list works well);
- after a failed refresh: the old list, plus a message that starts with **Could not refresh** and says why, and a **Try again** button;
- after a successful refresh: the new list, or "No entries yet. Tap New entry to add your first one." for an empty one;
- the first load, and a first load that failed, look as they do now (`LoadingView`, `LoadErrorView`);
- after logging in again, never the list of the ended session.

The lecture's history has no app-bar actions yet. This is the boilerplate for the button; it contains nothing of the task:

```dart title="Boilerplate: an app-bar action (no task logic)"
      appBar: AppBar(
        title: const Text('Mood Tracker'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              // Your code: ask the notifier to refresh.
            },
          ),
        ],
      ),
```

For the reason in the message, reuse the text the rest of the app shows:

```dart title="lib/models/api_exceptions.dart (excerpt)"
/// The text the app shows for [error]: the failure's own message, or a
/// general one for anything that is not an [ApiException].
String describeFailure(Object error) => error is ApiException
    ? error.message
    : 'Something went wrong. Please try again.';
```

`describeFailure` is not part of `material_ui`: `home_screen.dart` needs `import '../models/api_exceptions.dart';`. If you write a small widget of your own that takes the list, its `List<MoodEntry>` field needs `import '../models/mood_entry.dart';`, and if the screen reads `sessionProvider`, it needs `import '../state/session_notifier.dart';`. `IconButton`, `Icons` and `LinearProgressIndicator` come from `material_ui`, which the file already imports.

??? tip "Hint 1"
    Go through your table from Exercise 1.1 row by row: which row shows which of `LoadingView`, `LoadErrorView`, or the list (with or without progress, with or without the failure message)?

??? tip "Hint 2"
    The list, the progress indicator and the failure message can be one widget that takes three inputs: the list, whether a refresh runs, and the error of a failed refresh (or `null`). Then each branch of the `switch` only decides which inputs to pass.

??? tip "Hint 3"
    A pattern can also check properties of the object, not only its class. For example, `AsyncLoading(:final value?)` matches only an `AsyncLoading` that still carries a list, and `AsyncError(:final error, :final value?)` only an `AsyncError` that still holds one. A `when` clause adds a condition from outside the state, such as whether someone is signed in. Choose the patterns, and their order, from your table; the first match wins.

### 2.3 Exercise 2.3: Your test of the request count (LAB-AC-2)

The self-check tests use the app from the outside and do not count the requests of a double tap. Your own test does: inject a server, start a refresh, start another one before the first has finished, and check that the server received one list request for both.

Start from the setup in `test/mood_entries_notifier_test.dart`:

```dart title="test/mood_entries_notifier_test.dart (excerpt)"
void main() {
  late FakeMoodServer server;
  late ProviderContainer container;

  setUp(() {
    // A known server with two entries, and a session that is signed in.
    server = FakeMoodServer(
      entries: [
        for (final entry in fakeServerEntries)
          if (entry['id'] == 2 || entry['id'] == 1) entry,
      ],
    );
    // ProviderContainer.test disposes the container when the test ends.
    container = ProviderContainer.test(
      overrides: [
        httpClientProvider.overrideWithValue(server.client),
        sessionProvider.overrideWithBuild(
          (ref, notifier) => const Session.signedIn(FakeMoodServer.accessToken),
        ),
      ],
    );
    // The list is auto-dispose: something must listen, as a screen would.
    container.listen(moodEntriesProvider, (previous, next) {});
  });

  Future<List<String>> idsInState() async {
    final entries = await container.read(moodEntriesProvider.future);
    return entries.map((entry) => entry.id).toList();
  }
```

`FakeMoodServer` records every request in `server.requests` (for example `'GET /moods'`). The lab fixture counts list requests for you, and its delay can be shortened for a fast test:

```dart title="lib/data/lab_refresh_fixture.dart (excerpt)"
class LabRefreshFixture {
  LabRefreshFixture({
    this.delay = const Duration(seconds: 2),
    this.expireOnSecondLoad = false,
  });

  final Duration delay;
  final bool expireOnSecondLoad;

  /// The server behind the script. Its stored entries change as the script
  /// goes on.
  final FakeMoodServer server = FakeMoodServer();

  /// How many GET /moods requests arrived so far. Tests check that a
  /// refresh sends one request and that a second tap sends none.
  int listRequests = 0;

  /// The [http.Client] to give the app (through httpClientProvider).
  late final http.Client client = MockClient(_handle);
```

Then check your test itself: comment out your guard, run the test, and watch it fail; restore the guard. A test that still passes without the guard proves nothing about it.

If you create a container of your own (for example one on the fixture), add the same `container.listen` line: the list provider is auto-dispose, and in the app a screen keeps it alive.

??? tip "Hint"
    Wait for the first load with `await container.read(moodEntriesProvider.future)`. Then call your method twice, without awaiting in between, and only then await `moodEntriesProvider.future` again. The first load plus one refresh is two list requests.

### 2.4 If you delegate to an agent

Ask for a plan first and compare it with your own plan from Part 1:

```text
Read AGENTS.md, ARCHITECTURE.md and ACCEPTANCE.md. Plan how to meet
LAB-AC-1 to LAB-AC-5 and the 401 rule. You may change
lib/state/mood_entries_notifier.dart, lib/screens/home_screen.dart,
new files in test/, and ARCHITECTURE.md. Do not change
test/lab_self_check_test.dart, the retry policy or the time limit.
Show me the plan before you edit anything.
```

When it has finished, review the diff (`git status`, `git diff`) and look for:

- a `Timer`, `Stream.periodic` or anything else that refreshes by itself (no polling);
- a new `http.Client`, a request started in a widget's `build`, or a `FutureBuilder` around the request;
- a refresh that is not a load from scratch (no `asReload: true`), or one that fetches inside the method (for example with `AsyncValue.guard`) instead of running `build`: the first shares the retries left over from earlier loads, the second skips the retry policy;
- a list that disappears while a refresh runs or after it fails;
- `isAutoDispose: true` removed from `moodEntriesProvider`;
- a failed refresh shown as an empty list, or a 401 shown as "Could not refresh";
- a list shown from any state after a new login, before the new list has arrived;
- `retry:` or `retryTransientReads` changed or removed;
- a change to `test/lab_self_check_test.dart` or `pubspec.yaml`;
- `ARCHITECTURE.md` without the refresh in its data flow.

!!! note "No access to a coding agent?"
    Do 2.1 to 2.3 yourself with the hints, review your own diff with the same list, and write "No AI used" in the pull request.

### Self-Check: Part 2

- [ ] A tap on **Refresh** keeps the list visible, with progress, on the fixture.
- [ ] A second tap while a refresh runs does nothing.
- [ ] Your own test counts the requests and fails without your guard.
- [ ] `ref.watch` appears only in `build`, `ref.read` only in callbacks.
- [ ] `flutter test` passes, including the three self-check tests.

Commit your work:

```bash
git add lib test ARCHITECTURE.md
git commit -m "Refresh the history while keeping the last list"
```

---

## Part 3: Verify and Review (~15 min)

!!! abstract "TL;DR"
    Run the checks and every criterion yourself, on the fixture, then let a partner review your change against your plan. An agent can help you find a cause; the evidence is what you saw.

### 3.1 The gate

```bash
flutter analyze
flutter test
```

Expect "No issues found!" and a last line that ends in `All tests passed!`, still with `~7` skipped. Copy both real results into your notes for the pull request.

### 3.2 Each criterion by hand

Run `flutter run -d chrome -t lib/main_lab.dart` and follow the script. Write down what you saw, criterion by criterion: the pull request needs it.

| Criterion | Do this | You should see |
|---|---|---|
| LAB-AC-1, LAB-AC-3 | Tap **Refresh** once | For 2 seconds: progress, and the five entries with 5 / 6.8; then six entries, "Added on another device." on top |
| LAB-AC-4 | Tap **Refresh** again | For 2 seconds: progress over the six entries; then the six entries, "Could not refresh. The server had a problem (500). Try again later." and **Try again** |
| LAB-AC-5 | Tap **Try again** | Progress, then "No entries yet. Tap New entry to add your first one."; no failure message |
| LAB-AC-2 | Restart the app (++shift+r++, or quit with `q` and run it again). Tap **Refresh** twice quickly, wait, then tap it once more | After the double tap: the six entries. After the next refresh: the 500 failure of the script. If you get the empty list instead, the double tap sent two requests and moved the script on by two steps |

The 401 rule is checked by the third self-check test, and by hand in Part 4.

### 3.3 Peer review (~7 min)

Swap with your partner from Part 1. The reviewer reads the diff (`git diff main`) with the author's plan next to it, and checks:

- [ ] The diff matches the plan; nothing unrelated changed; `test/lab_self_check_test.dart` is unchanged.
- [ ] Nothing refreshes by itself: no timer, no polling.
- [ ] The refresh reuses the provider's `build` and starts from scratch: no new request code, the retry policy and the time limit unchanged.
- [ ] The screen never shows a list it should not: not during the first load, not after a new login.
- [ ] A failure is never shown as an empty list, and a 401 is not a "Could not refresh".
- [ ] The test for LAB-AC-2 fails without the guard (ask the author to show it).
- [ ] `ARCHITECTURE.md` describes the code as it now is.

Then the reviewer asks: *"Which line of your code decides that a failed refresh keeps the list, and which test would fail without it?"* The author answers from the code, not from memory. The full checklist is in [Guide 3, section 5.10, Review and Merge](../../guides/agentic-sdlc/README.md#stage-review).

### Self-Check: Part 3

- [ ] You have the real `flutter analyze` and `flutter test` results.
- [ ] You tried every criterion on the fixture and wrote down what you saw.
- [ ] A partner reviewed your diff, and you answered their question.

---

## Part 4: Empty After a Failure, and a 401 (~12 min)

!!! abstract "TL;DR"
    Two screens can look similar and mean opposite things: "you have no entries" and "the entries could not be loaded". For each step, write a one-line prediction **before** you run it. After that, help is allowed.

### 4.1 Stale data, then an empty answer

Part 3 showed you the screens; now predict the state behind them. Restart the app and run the script to the failed refresh (two refreshes). With the six entries and the failure message on screen, write down the state's class and the values of `hasValue` and `hasError`. Then write the same for the moment after **Try again**, and one sentence on how a user tells the two screens apart. Then tap **Try again**.

??? success "What happens, and why"
    With the failure message on screen, the state is an `AsyncError` that still holds the six entries: `hasValue` and `hasError` are both true. The six entries on screen are **stale**: they are what the server said last time, not what it says now, and the message says so. After Try again, the state is an `AsyncData` holding an empty list: `hasValue` is true and `hasError` is false. "No entries yet" is the server's **answer**, so the old list must go. Showing the six entries with no message would hide the failure; showing "No entries yet" after the 500 would claim the server said something it never said.

### 4.2 A 401 during a refresh

Run `flutter run -d chrome -t lib/main_lab.dart --dart-define=LAB_FIXTURE=expired`. In this variant the first refresh gets 401, and any email and password log in again. Before you run it, predict: after logging in again, what does the history show while the first list loads, and how many entries arrive? Which state does the history get at that moment (class, `hasValue`), and why? Then try it.

??? success "What happens, and why"
    The tap on Refresh leads to the login screen with "Your session has ended. Please log in again.": the repository's 401 path ends the session, nothing is retried, and no "Could not refresh" appears, because asking again with the same token would be refused again. After logging in, the history shows the progress indicator of a first load, then **six** entries: the server still has them, and the fixture's script continues with the step that the 401 replaced. While the list loads, the state is the `AsyncLoading` of a **new** provider, with `hasValue` false. The list provider is auto-dispose, so Riverpod threw the old list away while the login screen was shown; the five entries of the ended session cannot appear, and nothing of them is left in the state.

!!! note "No browser (emulator or phone)?"
    Everything in this part works on any target: the fixture needs no address bar. Pass the `--dart-define` option to `flutter run` as above.

### Self-Check: Part 4

- [ ] You wrote a prediction before each step, and you can explain any prediction that was wrong.
- [ ] You can say, for your own screen, how a user tells "no entries" from "could not refresh".

---

## Part 5: Individual Check and Pull Request (~8 min)

!!! abstract "TL;DR"
    Answer three questions on your own, without generative AI (documentation and the code are allowed). Then push your branch and open the pull request with your evidence.

### 5.1 Individual check

These questions ask about **your own code**. Write short answers in your own words; they go into the pull request.

1. Quote the line or lines in your code that stop a second tap from starting a second request while one is pending. Then say, for your app, whether a tap on Refresh can start a request at each of these two moments, and why: while Riverpod waits to retry a failed load by itself; while the first list after logging in again is loading.
2. Quote the branch or condition of your `HomeScreen` that decides what the user sees at each of these two moments, and say what that is: a refresh that fails while the history says "No entries yet"; a tap on Refresh while the full-screen error of a failed first load is shown.
3. The fixture fails with a 500. Suppose instead that, right after the app has started and loaded its list, the server answered your first refresh with 503 three times in a row. Using your code and `retryTransientReads`, describe what the user sees from the tap until nothing changes any more, and how many `GET /moods` requests the refresh sends.

### 5.2 Open the pull request

Your repository on GitHub has `main` since Setup. Push your branch:

```bash
git push -u origin refresh
```

Open a pull request from `refresh` to `main` in `mood-tracker-lab6`. The description follows the pull-request template of [Guide 3, section 5.9, Pull Request](../../guides/agentic-sdlc/README.md#stage-pr) (and section 7, Templates), adapted for this lab:

```markdown
## What and why
<!-- One or two sentences: the Refresh action. Link ACCEPTANCE.md. -->

## Design
<!-- Three to five lines: the new notifier method, how it keeps the list,
     where the "one request at a time" rule lives, and which state shows what. -->

## How to review
- <!-- Where to start reading -->
- <!-- The risky part, and the test that covers it -->

## Evidence
- [ ] `flutter analyze`: <!-- real result -->
- [ ] `flutter test`: <!-- real last line -->
- [ ] Ran on: <!-- Chrome, emulator or phone -->

| Criterion | How I checked it | Fixture or real server | Result |
|---|---|---|---|
| LAB-AC-1 One bounded request, with progress | | | |
| LAB-AC-2 No overlapping requests | <!-- the name of your test --> | | |
| LAB-AC-3 The list stays visible | | | |
| LAB-AC-4 A failed refresh keeps the list | | | |
| LAB-AC-5 A successful refresh replaces the list | | | |
| A 401 leads to the login screen | | | |

## Individual check (written without generative AI)
1.
2.
3.

## Documentation
<!-- What changed in ARCHITECTURE.md (and AGENTS.md, if anything), or
     "none needed, because ..." -->

## Not verified / limitations
<!-- Anything you did not check, or are unsure about. -->

## AI assistance
<!-- Tool and model, what it did, one thing you kept, changed or rejected,
     and how you checked the result. Or: "No AI used." -->
```

Every line under *Evidence* must come from output you saw; say for each check whether it ran on the fixture or on the real server. No conversation transcript is needed, and never put passwords, access tokens or personal data in a prompt or a pull request. Ask your partner from Part 3 to leave their review as a comment. If you run out of time, finish the pull request before Lab 7; the individual answers are written now, in class.

### Self-Check: Part 5

- [ ] Your individual answers are your own, written without generative AI.
- [ ] Your pull request has real results for every criterion and the 401 rule, each marked fixture or real server, and the AI note (or "No AI used").

!!! success "Checkpoint: Lab 6 complete"
    You loaded shared data a second time without losing what the user already saw, kept "empty" apart from "failed", and showed with a test that one tap means one request. This is the refresh behaviour your team's API integration needs.

---

## Optional Extensions

### Show when the list was last refreshed

From `ACCEPTANCE.md`: show when the list was last refreshed successfully, for example "Updated 14:05" under the summary. Take the time from an injected clock, not from `DateTime.now()` inside a widget, and keep the old time when a refresh fails.

The lecture did not show a provider that holds a function. This is the boilerplate for an injectable clock, and how a test fixes the time; deciding when to record the time, and where to keep it, is the task:

```dart title="Boilerplate: an injectable clock (no task logic)"
import 'package:flutter_riverpod/flutter_riverpod.dart';

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
```

```dart title="Boilerplate: a fixed time in a test"
    final container = ProviderContainer.test(
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 14, 9, 0)),
      ],
    );
```

For the text, `DateFormat` comes from `package:intl/intl.dart` (as in `lib/widgets/mood_card.dart`), not from `material_ui`. Keep the time in a provider of its own in `lib/state/`, add it to `AGENTS.md` and `ARCHITECTURE.md`, and test that a failed refresh keeps the old time.

### For your team

Write down in your project's `ARCHITECTURE.md` how the same refresh behaviour maps onto your own backend (the course API, Firebase or Supabase): what a refresh requests, what stays on screen meanwhile, and what a failure and an expired session look like.

---

## Team Project: Sprint 3

Sprint 3 brings API integration, authentication and persistence to your team's own product. Near the end of the [Lecture 6 page](../../lectures/lecture-06-async-http-apis/README.md), the team-project section lists the boundaries to keep whatever your backend: a repository in `lib/data/` that returns Futures, an `AsyncNotifier` in `lib/state/` with loading, data, empty and error states, a deliberate retry policy, no requests in a widget's `build`, settings in `config/<env>.json` and never credentials there, and `AGENTS.md` and `ARCHITECTURE.md` updated in the same pull request as the code. Read it with your team before you plan the sprint.

---

## Quick Quiz

<quiz>
The history shows a list. The notifier calls `ref.invalidateSelf(asReload: true)`. What is the state while the new answer is on its way?

- [ ] An `AsyncLoading` that holds no list until the answer arrives
- [x] An `AsyncLoading` that still carries the list, with `hasValue` true
- [ ] An `AsyncData` that still holds the list, with `isLoading` true
- [ ] An `AsyncError` that keeps the list until the answer arrives

---

**An `AsyncLoading` that still carries the list.** A reload changes the class to `AsyncLoading`, but Riverpod keeps the last value in it. Without `asReload`, the state would stay an `AsyncData` with `isLoading` true. Either way the list is still in the state; whether the user sees it depends on the screen's `switch`.
</quiz>

<quiz>
A refresh fails with 500 while six entries are on screen. What should the history show?

- [ ] `LoadErrorView` over the whole screen, with Try again
- [ ] An empty history, because the server did not send a list
- [x] The six entries, a "Could not refresh" message and Try again
- [ ] A progress indicator until Riverpod retries the 500 by itself

---

**The six entries with the message.** The `AsyncError` still holds the last list, so the screen can keep it and say that it is stale. An empty history would claim the server answered "no entries". The retry policy never retries a 500.
</quiz>

<quiz>
After the failed refresh, Try again returns `{"entries": [], "total": 0}`. What does the state hold now?

- [x] An `AsyncData` with an empty list; the screen says "No entries yet"
- [ ] An `AsyncError` that still holds the six entries
- [ ] An `AsyncData` with the six entries, because an empty answer is suspicious
- [ ] An `AsyncLoading`, until a non-empty answer arrives

---

**An empty `AsyncData`.** An empty list is a successful answer and replaces the old one. Keeping the six entries would show data the server no longer has.
</quiz>

<quiz>
Your Refresh button calls a method that returns at once while `state.isLoading` is true. The user taps Refresh three times within half a second. The first tap starts a refresh, and each fixture answer takes 2 seconds, so the other two taps arrive while it is still loading. How many `GET /moods` requests do the three taps send?

- [ ] Three, one for each tap
- [ ] Two: the first tap and the last one
- [ ] None, because the taps cancel each other
- [x] One, for the first tap

---

**One.** The first tap starts the load and sets `isLoading`; the next two taps find a load running and return. That is LAB-AC-2, and your own test checks it.
</quiz>

<quiz>
The server answers a refresh with 401. What should the app do?

- [ ] Keep the list and show "Could not refresh" with Try again
- [x] End the session and show the login screen with a message
- [ ] Retry the request once, in case the token was refused by mistake
- [ ] Show an empty history until the user logs in again

---

**The login screen.** The same token would be refused again; only a new login gives a valid one. That is the lecture's 401 rule, and it applies to a refresh as to any other `/moods` request.
</quiz>

---

## Summary

| Concept | Key takeaway |
|---------|--------------|
| A refresh and a reload | `invalidate`/`refresh`/`invalidateSelf()` keep the class and the value of the last state while loading; `asReload: true` or a changed dependency gives an `AsyncLoading` that still carries the value |
| Retries | Riverpod counts automatic retries per provider and starts again from zero only for a load from scratch, never after a success: start a new load with `asReload: true` |
| Combined states | An `AsyncError` can still hold a list, and an `AsyncLoading` can still carry one: check `hasValue` and `isLoading`, not only the class |
| A list per session | The list provider is auto-dispose, so a new login starts without the previous person's list; never show a value carried from before a login |
| One request at a time | The notifier refuses a second load while `isLoading` is true; the button can show that by being disabled |
| Empty versus failed | `AsyncData([])` is the server's answer ("No entries yet"); an `AsyncError` holding a list is stale data with a message |
| A 401 | Ends the session and goes to the login screen; never retried, never a "Could not refresh" |
| Evidence | The fixture makes the script repeatable; say which checks used it and which used the real server |

---

## Troubleshooting

??? question "`flutter pub get` fails with *version solving failed*"
    Your Flutter is older than 3.50.2. Check with `flutter --version` and upgrade; the starter needs Dart 3.14.2 or later (`sdk: ^3.14.2` in `pubspec.yaml`), which an older SDK does not have.

??? question "The self-check cannot find the Refresh button"
    The tests find it with `find.byTooltip('Refresh')`. The tooltip must be exactly `Refresh`, on a widget in the history's app bar, and the history must show it once the first load has finished.

??? question "The self-check finds 5 entries instead of 6, or no login screen, although the app works by hand"
    The tests wait for the fixture's 2-second answer only while something on screen animates, such as a progress indicator. Without one during the refresh, the test stops waiting before the answer arrives. Show a progress indicator while a refresh runs (LAB-AC-1); then run the tests again.

??? question "The list disappears while a refresh runs"
    A reload puts an `AsyncLoading` in the state, and it still carries the list (`hasValue` is true). The starter's `AsyncLoading()` branch shows `LoadingView` for every `AsyncLoading`, also one that carries a list. Do not change the method to make it disappear: see the experiment in Exercise 2.1, the table in Part 1 and Exercise 2.2's hints.

??? question "The list disappears when a refresh fails"
    The starter's `AsyncError(:final error)` branch matches every `AsyncError`, also one that still holds a list. See the table in Part 1, and Exercise 2.2's hints.

??? question "`Undefined name 'describeFailure'`, `Undefined class 'MoodEntry'` or `Undefined name 'sessionProvider'`"
    These are not part of `material_ui`. Add `import '../models/api_exceptions.dart';` for `describeFailure`, `import '../models/mood_entry.dart';` for `MoodEntry`, and `import '../state/session_notifier.dart';` for `sessionProvider`.

??? question "*No usable server address (API_BASE_URL)*, or *Cannot reach the server* (real backend only)"
    `lib/main.dart` needs the server address: run it with `--dart-define-from-file=config/dev.json`, or use `lib/main_lab.dart`, which needs none. "Cannot reach the server" means the backend is not running at that address; start it as its README describes.

??? question "The agent changed files it should not have"
    Restore a file with `git restore <file>`. `AGENTS.md` forbids changing `test/lab_self_check_test.dart`, and any change to `pubspec.yaml`, the retry policy or the time limit needs your approval; tell the agent which files it may change.

---

!!! question "End-of-Lab Reflection"
    Take two minutes:

    1. Which of your predictions in Exercise 1.1 or Part 4 was wrong, and what did it teach you?
    2. Where in your team's product could a user mistake "could not load" for "there is nothing"?
    3. What would you change in your refresh if the list were saved on the device (Lecture 7)?

---

## Reference Solution

After the lab, the reference solution is published as Checkpoint 04 in the `checkpoints/` folder of the course materials repository, as Lab 5's reference solution is published as Checkpoint 03. It is one possible solution, with its tests; compare it with yours, including which states show the list.

## Further Reading

- [Lecture 6: Asynchronous Programming, HTTP and APIs](../../lectures/lecture-06-async-http-apis/README.md), including the team-project section for sprint 3
- [Course backend: Mood Tracker API](../../mood-tracker-api/README.md): setup, the API contract, and connecting from Flutter
- [Agentic SDLC: From Idea to Merge](../../guides/agentic-sdlc/README.md) (Guide 3): section 5.8 on updating the documentation, sections 5.9 and 5.10 on the pull request and its review, section 7 for the templates
- [AI tools policy](../../resources/ai-tools-policy.md)
- [`AsyncValue` in the flutter_riverpod API reference](https://pub.dev/documentation/flutter_riverpod/latest/flutter_riverpod/AsyncValue-class.html): `isLoading`, `hasValue`, `isRefreshing`, `isReloading`
- [Riverpod: Automatic retry](https://riverpod.dev/docs/concepts2/retry) and [What's new in Riverpod 3.0](https://riverpod.dev/docs/whats_new)
- [Flutter cookbook: Fetch data from the internet](https://docs.flutter.dev/cookbook/networking/fetch-data)
- [The `http` package on pub.dev](https://pub.dev/packages/http), including its testing utilities
