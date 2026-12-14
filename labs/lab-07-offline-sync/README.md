# Lab 7: Offline Sync Without Losing Edits

<!-- glossary-skip: branch -->

<div class="lab-meta" markdown>
<div class="lab-meta__row"><span class="lab-meta__label">Course</span> Multiplatform Mobile Software Engineering in Practice</div>
<div class="lab-meta__row"><span class="lab-meta__label">Duration</span> 90 min in class</div>
<div class="lab-meta__row"><span class="lab-meta__label">Assessment</span> Not graded: from Lab 4 onwards, labs prepare you for the team project</div>
<div class="lab-meta__row"><span class="lab-meta__label">Prerequisites</span> Lecture 7, earlier in this meeting; Lab 6 (the refresh, the agent workflow and the pull request)</div>
</div>

In [Lecture 7](../../lectures/lecture-07-persistence-offline-sync/README.md), the Mood Tracker started keeping its entries in a SQLite database on the phone and sending changes later, through a durable queue (the `outbox` table) and one sync worker. Each card shows its own status, but nothing tells the user how much work still waits, or why the last attempt failed. In this lab you add that: a **pending-work indicator** with a Retry action. The starter also contains one deliberate defect in the code that applies the server's acknowledgement, and fixing it is part of the task.

<div class="grid cards" markdown>

- :material-target:{ .lg .middle } **Learning Objectives**

    ---

    By the end of this lab, you will be able to:

    - [ ] Show state that comes from the database (the queue), not from a counter kept in the UI
    - [ ] Retry through the existing worker, so that operations keep their IDs and runs never overlap
    - [ ] Tell a failure that will be retried apart from a 401 that needs a new sign-in
    - [ ] Find and fix an acknowledgement that clears more than it covers, and check the fix in the queue and on the server
    - [ ] Show that queued work survives a stopped app, and record which checks used the mock and which a device

- :material-clock-outline:{ .lg .middle } **Time Estimate**

    ---

    | Section | Duration | Priority |
    |---------|----------|----------|
    | Setup and the task | ~10 min | Core |
    | Part 1: Plan the change | ~10 min | Core |
    | Part 2: The indicator and the fix | ~35 min | Core |
    | Part 3: Verify and review | ~15 min | Core |
    | Part 4: Stopped while sending | ~12 min | Core |
    | Part 5: Individual check and pull request | ~8 min | Core |
    | Optional extension: a conflict | if time allows | Optional |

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
    Both course agents, **GitHub Copilot** (agent mode in VS Code) and **Mistral Vibe**, read `AGENTS.md` if you start them in the `mood_tracker` folder, as in [Lab 4, Part 3.3](../lab-04-interaction-state/README.md). This project's `AGENTS.md` changed a lot in Lecture 7: read it once yourself, including its short "Lab 7" section.

---

## Setup and the Task (~10 min)

The starter is the Lecture 7 app plus what this lab needs: a supplied summary query of the queue (`Outbox.summary()`), a `lab` scenario of the in-process mock server, `ACCEPTANCE.md`, self-check tests, and **one supplied defect**. It does not depend on your Lab 6 work.

!!! warning "Flutter 3.50.2 or later, and where the app runs"
    Run `flutter --version` first. The starter needs Dart 3.14.2 or later (`sdk: ^3.14.2` in `pubspec.yaml`), which comes with Flutter 3.50.2 and later; with an older Flutter, `flutter pub get` stops with *version solving failed* (see [Getting Ready](../../resources/GETTING_READY.md), Step 3).

    The entries live in SQLite through the `sqflite` package, which **does not run in Chrome**: on the web the app only shows a message. Use one of these targets:

    | Target | Status |
    |---|---|
    | **Android emulator** | The default for this lab, and the target the course checked |
    | iOS Simulator (a Mac) | Supported by `sqflite`; not checked in this course |
    | macOS, Windows, Linux desktop | macOS through `sqflite`, Windows and Linux through `sqflite_common_ffi`; add the platform to `flutter create --platforms=…`; not checked in this course |

!!! warning "The first runs need the network and some patience"
    The first `flutter test` downloads a prebuilt SQLite for your computer, and the first Android build downloads one for Android and may install the Android NDK. On the machine used to check the course, the first Android build took almost three minutes; later builds took seconds. If you can, run `flutter test` and one Android build before the lab.

```bash
cd course-materials
git pull
mkdir -p ~/flutter-work/lab7
cp -r labs/lab-07-offline-sync/starter/mood_tracker ~/flutter-work/lab7/
cd ~/flutter-work/lab7/mood_tracker
flutter create --platforms=android,ios .
flutter pub get
git init
git add .
git commit -m "Start from the Lab 7 starter"
git branch -M main
```

Keep the working copy outside a synced folder (OneDrive, iCloud Drive, Dropbox): Flutter writes thousands of build files, and sync tools handle them badly. `flutter create` adds the platform folders and a `.gitignore`; it does not change `lib/`, `test/`, `config/`, `tool/` or `pubspec.yaml`.

Put the starting point on GitHub now, so that Part 5 needs only a push and a pull request. Create an empty repository named `mood-tracker-lab7` (no README, no `.gitignore`), then:

```bash
git remote add origin git@github.com:<your-username>/mood-tracker-lab7.git
git push -u origin main
```

Run the tests:

```bash
flutter test
```

Nine tests fail, on purpose. The last line reads `+135 ~5 -9: Some tests failed.`: 135 passed, 5 skipped (the tests against the real server, which need a server address), and 9 failed. Six are in `test/lab_self_check_test.dart` (there is no indicator yet), for example:

```text
Expected: exactly one matching candidate
  Actual: _KeyWidgetFinder:<Found 0 widgets with key [<'pending-work-indicator'>]: []>
   Which: means none were found but one was expected
No indicator found: give the outermost widget of your pending-work indicator the key
Key('pending-work-indicator') (ACCEPTANCE.md).
```

The other three fail because of the supplied defect: two in `test/acknowledgement_guard_test.dart` and one in `test/sync_worker_test.dart`. `ACCEPTANCE.md` lists them all by name.

Start an Android emulator (Android Studio's Device Manager, or `flutter emulators --launch <name>`), then run the app on the mock:

```bash
flutter run -t lib/main_mock.dart --dart-define=MOCK_SCENARIO=lab --dart-define=MOCK_SIGNED_IN=true
```

No Python and no server are needed. A "DEMO DATA" banner marks the mock, and a dark strip at the bottom shows how many entries the demo user has on the demo **server**. You are signed in as the demo user; the history shows six entries (5 synced, 1 "On this device only"), average 6.7. In the `lab` scenario, every sync answer takes 3 seconds, and the very first sync request is applied by the server but never answered, so the app gives up after 10 seconds. The data on the device and on the demo server survive a restart; add `--dart-define=MOCK_RESET=true` once to start again from the fixtures.

To stop and start the app, quit `flutter run` with `q` and run the same command again. A hot restart (++shift+r++) restarts only the Dart code, not the app's process.

??? note "Optional: the real backend instead of the mock"
    The criteria are checked on the mock. To try your indicator against the course backend, start it with the commands in its [README](../../mood-tracker-api/README.md) ("Setup"; Python 3.11 or newer). In your working copy, run `dart run tool/configure_host.dart` once (it writes the debug-only settings the emulator needs to reach your computer; `--check` reports what is missing), then:

    ```bash
    flutter run --dart-define-from-file=config/dev-android.json
    ```

    Log in with an account you create on the login screen. Never paste a password or a token into a prompt, a commit or the pull request. Results from the real server go into their own line of the evidence table.

### The task

> The history gets an **indicator of pending work**: how many changes still wait for the server, why the latest attempt failed, and a **Retry** action that sends them again. And an acknowledgement of the server must never clear an edit it did not cover.

Open `ACCEPTANCE.md` in the project folder. It is the full text of the criteria; in short:

| Criterion | What must be true |
|---|---|
| **LAB-AC-1** Derived from the durable queue | `1 change waiting to sync` or `N changes waiting to sync`, where N is `OutboxSummary.waiting`, read from the database; never a counter in a widget or a provider. Nothing waiting: no such text. |
| **LAB-AC-2** Visible after a restart | Stop the app with work waiting and start it again: the same number, before anything is sent. |
| **LAB-AC-3** Failure and retry | After a failed attempt, also `Last failure: ` and the reason. A **Retry** button (while signed in and something waits) starts the existing worker, so the operations keep their IDs. A 401 is not a failure: the work stays pending, and the indicator says `Sign in to sync`. |
| **LAB-AC-4** No overlapping runs | Tapping Retry again while a sync runs starts no second run. |
| **LAB-AC-5** An acknowledgement never clears a newer edit | An edit saved while the previous change is being sent stays queued when that change is acknowledged, and the next sync sends it. |

**Out of scope:** background sync or timers, automatic retries, a second worker, deleting entries, changing the server or the mock, a general merge of conflicts.

### Exercise 0: State the expected behaviour

Before you open any code, write three short lines, for example in a text file you will later paste into your pull request:

1. You record two entries while signed in. The indicator shows …, and the strip shows …
2. You edit an entry while its previous change is being sent. When the server acknowledges that change, the indicator shows …
3. Something the indicator must **never** do: …

??? success "Compare with the criteria"
    1. `2 changes waiting to sync`; the strip still shows the server's count from before (5): nothing has been sent.
    2. `1 change waiting to sync`: the edit is still queued, and the next request sends it (LAB-AC-5).
    3. Any of: count by itself instead of reading the queue; show a 401 as a failure; let Retry queue new operations or start a second run; hide waiting work.

---

## Part 1: Plan the Change (~10 min)

!!! abstract "TL;DR"
    The numbers already exist in the database; your job is to show them and to keep them fresh. Retry already exists too, as Sync now. The defect is in one method of `Outbox`. Plan where the indicator gets its data, when it reads it again, what Retry calls, and how you will check the fix in the queue and on the server.

### The supplied query

```dart title="lib/data/outbox.dart (excerpt)"
/// LAB 7, SUPPLIED: what `Outbox.summary` reads from the queue.
class OutboxSummary {
  const OutboxSummary({
    required this.waiting,
    required this.failed,
    required this.conflicts,
    this.latestFailure,
    this.latestFailureAt,
  });

  /// Operations not yet acknowledged by the server, in any state
  /// (`pending`, `syncing`, `failed` or `conflict`), of every account.
  final int waiting;

  /// Operations whose last attempt failed; they are sent again by the next
  /// sync, with the same operation IDs.
  final int failed;

  /// Operations the server refused with 409; they wait for a review.
  final int conflicts;

  /// Why the most recently attempted failed operation failed, or `null`.
  final String? latestFailure;

  /// When that attempt was made (UTC), or `null`.
  final DateTime? latestFailureAt;
}
```

`Outbox.summary()` returns a `Future<OutboxSummary>`. It counts **operations**, not entries: one entry edited twice before it was sent has two operations in the queue.

### What already sends the queue

```dart title="lib/screens/home_screen.dart (excerpt)"
          else
            IconButton(
              // Disabled while a sync runs; the worker would not start a
              // second run anyway.
              onPressed: syncing ? null : () => _syncNow(context, ref),
              icon: syncing
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
              tooltip: 'Sync now',
            ),
```

### 1.1 Exercise 1.1: Where does each part come from?

Copy this table into your notes and fill in the second column:

| The indicator shows | Read from |
|---|---|
| The number of waiting changes | |
| The latest failure | |
| Whether to show Retry or "Sign in to sync" | |
| Whether Retry is enabled | |
| A new number after a save, an edit or a sync step | (the moment it is read again) |

### 1.2 Exercise 1.2: Plan the change

Name the files you will change and the ones you will not. Write what Retry calls. For the defect: write which test names fail because of it and what they expect to remain in the queue after an acknowledgement.

### 1.3 Exercise 1.3: Choose your checks

For each criterion, write how you will show it: a test (the self-check, the three defect tests, or your own) or a step in the running app. For LAB-AC-5, say how you would see the result **in the queue** and **on the server**.

### 1.4 Explain your plan to a partner (~2 min)

Take turns. The listener asks one question: *"Your indicator shows a number. Which code runs again when that number should change?"*

??? tip "Hint 1: Which files"
    A provider in `lib/state/` that reads the summary, a widget in `lib/widgets/` for the indicator, a few lines in `lib/screens/home_screen.dart`, the fix in `lib/data/outbox.dart`, and a test of your own. The worker, the server and the mock do not change. `ARCHITECTURE.md` changes in the same pull request.

??? tip "Hint 2: Where the numbers come from"
    Everything the indicator says about the queue comes from one `OutboxSummary`. Whether someone is signed in comes from `signedInUserIdProvider`, and whether a sync runs from `syncProvider`.

??? tip "Hint 3: The defect"
    Read the names of the three failing tests outside the self-check. They describe what must survive an acknowledgement.

### Self-Check: Part 1

- [ ] Your plan names the files you will change and the ones you will not.
- [ ] You can say when your indicator reads the queue again.
- [ ] Every criterion has a planned check, and LAB-AC-5 a check in the queue and on the server.
- [ ] You explained the plan to a partner.

---

## Part 2: The Indicator and the Fix (~35 min)

!!! abstract "TL;DR"
    A provider reads `Outbox.summary()` and is read again whenever the queue may have changed. A widget shows the count, the latest failure, and Retry or "Sign in to sync". Retry goes through the existing worker. The fix makes an acknowledgement clear only what it covers.

Start a branch for the change:

```bash
git switch -c pending-work
```

You can implement this part by hand (2.1 to 2.4) or delegate it to an agent (read 2.5 first). Either way, the requirements in 2.1 to 2.4 apply, and you must be able to explain every line.

### 2.1 Exercise 2.1: The summary as a provider (LAB-AC-1)

Add a provider in `lib/state/` that gives the screens the current `OutboxSummary`. It must:

1. read the database through `Outbox.summary()`, never count by itself;
2. be read again whenever the queue may have changed: after a save, an edit, and every step of a sync;
3. hold no entry content (the summary has none).

The imports you need are not part of `material_ui`: `Outbox` and `OutboxSummary` come from `lib/data/outbox.dart`, and the database from `localDatabaseProvider` in `lib/state/database_provider.dart`.

??? tip "Hint 1"
    An `Outbox` needs a `LocalDatabase`. Which provider gives you the one the app opened?

??? tip "Hint 2"
    A `FutureProvider`, as in Lecture 6, can return the summary, and `HomeScreen` can watch it. Its first value arrives a moment after the screen appears, so the screen needs a way to show nothing until then.

??? tip "Hint 3"
    Something in the app is already read again after every save, edit and sync step. Look at what `SyncNotifier` and the notifier of the entries invalidate at those moments, and let your provider depend on that.

### 2.2 Exercise 2.2: The indicator and Retry (LAB-AC-1, 3, 4)

Add a widget in `lib/widgets/` and show it at the top of the history (above the summary). Give its outermost widget the key `Key('pending-work-indicator')`: the self-check looks for the indicator's texts inside that widget only, so a SnackBar with the same words does not count. With the summary it gets:

- `1 change waiting to sync` or `N changes waiting to sync`; nothing at all when nothing waits;
- `Last failure: ` and the reason, when an operation has failed;
- while signed in and something waits: a button labelled exactly **Retry** (`TextButton`, `FilledButton` or `OutlinedButton`; the self-check finds it by its text), disabled while a sync runs;
- while signed out and something waits: `Sign in to sync`, and no Retry.

Retry must start the **existing** worker, exactly as Sync now does, so that the queued operations keep their IDs and two taps cannot start two runs. `syncProvider` comes from `lib/state/sync_notifier.dart` and `signedInUserIdProvider` from `lib/state/session_notifier.dart`; `Card`, `TextButton` and `Icons` come from `material_ui`.

??? tip "Hint 1"
    Read the Sync now excerpt in Part 1 again. What does its `onPressed` call?

??? tip "Hint 2"
    Creating a new `SyncWorker` would bypass the guard that keeps runs from overlapping: that guard lives in the one worker of `syncWorkerProvider`, which `SyncNotifier.syncNow()` uses.

??? tip "Hint 3"
    The widget can be a `StatelessWidget` that takes the summary, whether someone is signed in, whether a sync runs, and a callback for Retry. Then it decides nothing about the database, and a widget test can give it any summary.

### 2.3 Exercise 2.3: The defect (LAB-AC-5)

Find and fix the supplied defect. Fix **only** that: keep the atomic queue (every write in one transaction), the operation IDs, and the server's replay contract. Hiding or resetting a badge is not a fix.

Check the fix in two places: **the queue** (the three defect tests) and **the server** (the self-check's LAB-AC-5 test, which reads the demo server's copy of the entry).

??? tip "Hint 1"
    Run the three failing tests on their own, for example `flutter test test/acknowledgement_guard_test.dart`, and read what each expects to remain after an acknowledgement.

??? tip "Hint 2"
    The defect is in `Outbox.acknowledge`. Two of its statements decide the result: which rows of `outbox` are deleted, and which generation is recorded as synced.

??? tip "Hint 3"
    An acknowledgement is the server's answer to **one** operation, which carried **one** generation. Compare what the method deletes and records with what was sent: `sent` holds both.

### 2.4 Exercise 2.4: A test of your own (LAB-AC-1 or LAB-AC-4)

Add at least one test, for example: the indicator follows the queue after a save, or two taps on Retry send each operation once. The self-check shows how to start the app on a queue of your choice:

```dart title="test/lab_self_check_test.dart (excerpt)"
/// The fixtures plus [notes.length] changes waiting in the queue.
Future<LocalDatabase> databaseWithQueue(List<String> notes) async {
  final database = await openTestDatabase(fixtures: true, inMemory: true);
  for (final note in notes) {
    await SqliteMoodRepository(database)
        .add(score: 5, note: note, ownerUserId: demoUser);
  }
  return database;
}
```

If you copy it, copy the constant it uses too: `const demoUser = FakeMoodServer.demoUserId;`. `pumpApp(tester, database: database, server: server)` (in `test/pump_app.dart`) starts the app signed in on that database and a `FakeMoodServer` you configure, for example with `syncAnswerDelay`. `syncRequestsTo(server)` (in `test/sync_test_helpers.dart`) counts the sync requests the server received.

Then check your test itself: break the behaviour it checks (for example, show a fixed number), run it, and watch it fail; undo the change. A test that still passes proves nothing.

### 2.5 If you delegate to an agent

`ACCEPTANCE.md` contains a task text for the defect. Ask for a plan first and compare it with your own plan from Part 1:

```text
Read AGENTS.md, ARCHITECTURE.md and ACCEPTANCE.md. Plan how to meet
LAB-AC-1 to LAB-AC-5: the pending-work indicator, and the fix of the
supplied acknowledgement defect only. You may change lib/state/,
lib/widgets/, lib/screens/home_screen.dart, lib/data/outbox.dart
(Outbox.acknowledge only), new files in test/, and ARCHITECTURE.md.
Do not change test/lab_self_check_test.dart or the mock.
Show me the plan before you edit anything.
```

When it has finished, review the diff (`git status`, `git diff`) and look for:

- a counter of its own (a variable, a provider state or a widget field incremented on save) instead of `OutboxSummary`;
- a new `SyncWorker`, a timer, or an automatic retry;
- Retry that queues new operations instead of sending the existing ones;
- a "fix" that resets statuses or hides badges, or changes more than `Outbox.acknowledge` in `lib/data/`;
- changes to a test that failed on purpose, or to the mock;
- `ARCHITECTURE.md` without the indicator and the fixed acknowledgement.

!!! note "No access to a coding agent?"
    Do 2.1 to 2.4 yourself with the hints, review your own diff with the same list, and write "No AI used" in the pull request.

### Self-Check: Part 2

- [ ] The indicator shows the count, the latest failure, and Retry or "Sign in to sync".
- [ ] Nothing in your code counts waiting work by itself.
- [ ] Retry goes through the existing worker.
- [ ] The fix changes only `Outbox.acknowledge`, and the three defect tests pass.
- [ ] Your own test passes, and fails when you break what it checks.

Commit your work:

```bash
git add lib test ARCHITECTURE.md
git commit -m "Show pending work and fix the acknowledgement guard"
```

---

## Part 3: Verify and Review (~15 min)

!!! abstract "TL;DR"
    Run the gate and the criteria yourself, on the mock, then let a partner review your change against your plan. LAB-AC-2 and LAB-AC-3 get their by-hand check in Part 4.

### 3.1 The gate

```bash
flutter analyze
flutter test
```

Expect "No issues found!" and a last line that ends in `All tests passed!`, still with `~5` skipped. Copy both real results into your notes for the pull request.

### 3.2 Criteria by hand

Each row starts the app with `flutter run -t lib/main_mock.dart` and the options given (quit the previous run with `q` first). `MOCK_RESET=true` starts that row from the fixtures. Write down what you saw, criterion by criterion: the pull request needs it.

| Criterion | Options, then do this | You should see |
|---|---|---|
| LAB-AC-1 | `--dart-define=MOCK_SCENARIO=lab --dart-define=MOCK_SIGNED_IN=true --dart-define=MOCK_RESET=true`. Record two entries with **New entry** | `2 changes waiting to sync`; the strip unchanged |
| LAB-AC-5 | `--dart-define=MOCK_SCENARIO=slow-sync --dart-define=MOCK_SIGNED_IN=true --dart-define=MOCK_RESET=true` (every answer arrives 8 seconds after the server has applied the change). Record one entry and tap **Retry**. Within 8 seconds, open that entry, tap **Edit**, change the note, **Save**, and go back to the history | While the first change is on its way: `2 changes waiting to sync`. When its answer arrives: `1 change waiting to sync`; about 8 seconds later, no text. If the text disappears at the first answer, the acknowledgement cleared your edit: the defect is still there |
| The 401 rule | `--dart-define=MOCK_SCENARIO=expired-on-sync --dart-define=MOCK_SIGNED_IN=true --dart-define=MOCK_RESET=true`. Record an entry, tap **Retry** | The work stays: `1 change waiting to sync` and, **in the indicator**, `Sign in to sync`; no Retry, no `Last failure`. The SnackBar also contains "Sign in to sync": make sure your indicator says it too |
| LAB-AC-4 | Covered by the self-check's request count and your own test | By hand you cannot see a second run: the server answers a repeated operation with its stored acknowledgement, so the strip would not change |

### 3.3 Peer review (~7 min)

Swap with your partner from Part 1. The reviewer reads the diff (`git diff main`) with the author's plan next to it, and checks:

- [ ] The diff matches the plan; nothing unrelated changed; the self-check and the three defect tests are unchanged.
- [ ] The indicator's numbers come from `OutboxSummary`; nothing counts by itself.
- [ ] Retry calls the existing worker; nothing queues new operations.
- [ ] The fix changes only `Outbox.acknowledge` and keeps it one transaction.
- [ ] Signed out, the indicator says "Sign in to sync" and shows no Retry.
- [ ] Your own test fails when the behaviour it checks is broken (ask the author to show it).
- [ ] `ARCHITECTURE.md` describes the code as it now is.

Then the reviewer asks: *"Which line of your fix keeps an edit queued when an older change is acknowledged, and which test would fail without it?"* The author answers from the code, not from memory. The full checklist is in [Guide 3, section 5.10, Review and Merge](../../guides/agentic-sdlc/README.md#stage-review).

### Self-Check: Part 3

- [ ] You have the real `flutter analyze` and `flutter test` results.
- [ ] You tried LAB-AC-1, LAB-AC-5 and the 401 rule on the mock and wrote down what you saw.
- [ ] A partner reviewed your diff, and you answered their question.

---

## Part 4: Stopped While Sending (~12 min)

!!! abstract "TL;DR"
    The app is stopped while a change is on its way, then started again: what does the queue remember, and what does the server already have? For each step, write a one-line prediction **before** you run it. After that, help is allowed.

Start the `lab` scenario on fresh data:

```bash
flutter run -t lib/main_mock.dart --dart-define=MOCK_SCENARIO=lab --dart-define=MOCK_SIGNED_IN=true --dart-define=MOCK_RESET=true
```

Record **one** entry and tap **Retry**. Within 10 seconds, while the indicator still shows no failure, stop the app: quit `flutter run` with `q`.

### 4.1 After the restart

Lecture 7 (Section 6) followed the operation and the server through a stop like this one. Now predict what **your indicator** will show after the restart: the count, and is there a `Last failure` line? Then start the app **without** `MOCK_RESET`, which would delete the very data you want to see:

```bash
flutter run -t lib/main_mock.dart --dart-define=MOCK_SCENARIO=lab --dart-define=MOCK_SIGNED_IN=true
```

??? success "What happens, and why"
    `1 change waiting to sync`, **without** a `Last failure` line, and the strip already shows one entry more than before (6 instead of 5). The server applied the change the moment the request arrived; only the answer was missing. On the device, the operation was still `syncing` when the app stopped: no failure was ever recorded. At start, `Outbox.recoverInterrupted()` returns every `syncing` operation to `pending`, with the same operation ID. The queue was on disk all along, which is LAB-AC-2.

### 4.2 Retry, twice

Predict, before each tap: what will the indicator show after the **first** Retry, and after the **second**, and will the strip change at either tap?

??? success "What happens, and why"
    The first Retry waits 10 seconds again and then shows `1 change waiting to sync` with `Last failure: The server did not answer within 10 seconds.`: every **start** of the `lab` scenario loses the answer to its first sync request, and this is a new start. The strip does not change: the server recognised the operation ID and applied nothing. The second Retry ends after about 3 seconds with no indicator text: the server answered with the acknowledgement it had stored for that operation ID. The strip still shows **one** entry more than at the beginning: the change was sent three times and applied once. That is LAB-AC-3: the retry reused the queued operation and its ID.

!!! note "No emulator?"
    Part 4 needs a target with a real database file and a process you can stop. On a desktop target, do the same steps there. The host tests cover the same path: `test/sync_worker_test.dart`, "a restart in the middle of a send: the operation waits again with the same ID, and the resend is applied once", and `test/outbox_test.dart`, "queued work is still there after a restart, with the same IDs".

### Self-Check: Part 4

- [ ] You wrote a prediction before each step, and you can explain any prediction that was wrong.
- [ ] You can say why the server has the entry once although the app sent it three times.

---

## Part 5: Individual Check and Pull Request (~8 min)

!!! abstract "TL;DR"
    Answer three questions on your own, without generative AI (documentation and the code are allowed). Then push your branch and open the pull request with your evidence.

### 5.1 Individual check

These questions ask about **your own code**. Write short answers in your own words; they go into the pull request.

1. Quote the line or lines that make your indicator show a new number after a sync step. Then suppose a later version of the app changes the queue somewhere else, for example by marking an operation failed, without saving, editing or syncing an entry. Would your indicator show the change at once? Why, or why not?
2. Quote the lines your fix changed. The user edits one entry **twice** while its first change A is being sent (generations 2 and 3). With your code, after A's acknowledgement: which operations stay in the queue, what is the entry's `synced_generation`, and what does its badge say? What changes after the next acknowledgement?
3. Account 1 queued two changes on this phone; then the app was restarted (after a restart nobody is signed in), and account 2 signs in. With your code, what do the indicator and the history show, and what does a tap on Retry send? Is that what the indicator should say?

### 5.2 Open the pull request

Your repository on GitHub has `main` since Setup. Push your branch:

```bash
git push -u origin pending-work
```

Open a pull request from `pending-work` to `main` in `mood-tracker-lab7`. The description follows the pull-request template of [Guide 3, section 5.9, Pull Request](../../guides/agentic-sdlc/README.md#stage-pr) (and section 7, Templates), adapted for this lab:

```markdown
## What and why
<!-- One or two sentences: the pending-work indicator and the fixed
     acknowledgement. Link ACCEPTANCE.md. -->

## Design
<!-- Three to five lines: where the indicator's numbers come from and when
     they are read again, what Retry calls, and which rows the fix
     changes. -->

## How to review
- <!-- Where to start reading -->
- <!-- The risky part, and the test that covers it -->

## Evidence
- [ ] `flutter analyze`: <!-- real result -->
- [ ] `flutter test`: <!-- real last line -->
- [ ] Ran on: <!-- emulator, simulator or desktop -->

| Criterion | How I checked it | Mock, device or real server | Result |
|---|---|---|---|
| LAB-AC-1 Derived from the durable queue | | | |
| LAB-AC-2 Visible after a restart | | | |
| LAB-AC-3 Failure and retry; a 401 is not a failure | | | |
| LAB-AC-4 No overlapping runs | <!-- the name of your test, if it checks this --> | | |
| LAB-AC-5 An acknowledgement never clears a newer edit | | | |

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

Every line under *Evidence* must come from output you saw; say for each check whether it ran on the mock, on a device, or on the real server. No conversation transcript is needed, and never put passwords, access tokens or personal data in a prompt or a pull request. Ask your partner from Part 3 to leave their review as a comment. If you run out of time, finish the pull request before Lab 8; the individual answers are written now, in class.

### Self-Check: Part 5

- [ ] Your individual answers are your own, written without generative AI.
- [ ] Your pull request has real results for every criterion, each marked mock, device or real server, and the AI note (or "No AI used").

!!! success "Checkpoint: Lab 7 complete"
    The app now tells the user what still waits, why it waited, and what will happen on Retry, from the same durable queue the worker sends. And an older acknowledgement can no longer erase a newer edit. That is the honesty an offline-first app owes its users.

---

## Optional Extension: A Conflict

Explore the prepared conflict scenario and explain the review policy in your pull request:

```bash
flutter run -t lib/main_mock.dart --dart-define=MOCK_SCENARIO=conflict --dart-define=MOCK_SIGNED_IN=true
```

Another device has already changed the newest synced entry on the demo server. Edit that entry here, then tap Sync now, and open the entry. In your explanation, cover: what the app keeps, what the server holds, what **Keep mine** sends (which operation ID, which base revision), what **Use the server's** does, and why nothing is merged automatically. Do not build a merge engine. You may also show `1 change needs review` or `N changes need review` in your indicator, from `OutboxSummary.conflicts`.

---

## Team Project: Sprint 3

Sprint 3 brings API integration, authentication and persistence to your team's own product. Near the end of the [Lecture 7 page](../../lectures/lecture-07-persistence-offline-sync/README.md), the team-project section says what persistence and offline work mean for your slice and its data. Read it with your team before you plan the sprint, and record in `ARCHITECTURE.md` where your app keeps its data and what happens to a change made offline.

---

## Quick Quiz

<quiz>
Where should the number in "2 changes waiting to sync" come from?

- [ ] A counter in a provider, increased on every save and reset after a sync
- [x] `OutboxSummary.waiting`, read from the `outbox` table
- [ ] The number of cards in the history that say "Waiting to sync"
- [ ] The number in the SnackBar of the last sync run

---

**The queue itself.** A counter of its own drifts from the database (after a restart it starts at zero). Counting cards counts entries, but the queue holds operations: an entry edited twice before it was sent has two.
</quiz>

<quiz>
A Retry times out after 10 seconds, but the strip already shows one entry more on the server. What does the next Retry send?

- [ ] A new operation with a new ID, because the old one failed
- [ ] Nothing, because the server already has the entry
- [x] The same operation with the same ID; the server answers with its stored acknowledgement
- [ ] A request to delete the copy the server already stored

---

**The same operation.** A timeout proves nothing about the server: it may have applied the change. The failed operation stays queued with its ID, and the server recognises a repeated ID and applies nothing twice.
</quiz>

<quiz>
Retry calls `syncProvider.notifier.syncNow()`, and the user taps it twice in quick succession. How many sync runs start?

- [x] One: the second call joins the run already in progress
- [ ] Two, one after the other
- [ ] Two at the same time, so every operation is sent twice
- [ ] None, because two taps cancel each other

---

**One.** The one worker of `syncWorkerProvider` lets concurrent calls share the run in progress. That is why Retry must reach that worker instead of creating its own.
</quiz>

<quiz>
A Retry gets 401 from the server. What should the indicator show afterwards?

- [ ] The count, with `Last failure: 401` and Retry
- [ ] Nothing: the work was refused and has been removed
- [ ] The count, and Retry again after a few seconds by itself
- [x] The count and `Sign in to sync`; the work stays pending

---

**Sign in to sync.** A 401 says the session has ended, not that the change is wrong. The session ends, the work stays pending with its IDs, and it is sent after the next sign-in.
</quiz>

<quiz>
With the supplied defect, the server acknowledges change A after the user has saved edit B of the same entry. What goes wrong?

- [ ] The server stores A twice
- [x] B's operation is deleted, so the server keeps A while the app calls the entry synced
- [ ] A stays queued for ever, so the indicator never reaches zero
- [ ] The edit form loses the text the user typed

---

**B is lost.** The defective acknowledgement clears every operation of the entry and marks the newest generation synced, although the server only confirmed A. B's operation leaves the queue with A's, and the edit never reaches the server.
</quiz>

---

## Summary

| Concept | Key takeaway |
|---------|--------------|
| State from the database | The indicator shows `OutboxSummary`, read from the `outbox` table; it counts operations, not entries |
| Reading again | A provider shows new numbers only if something makes it read again after every change of the queue |
| Retry | Retry is Sync now: the same worker, the same operation IDs, never a second run |
| 401 | Not a failure: the session ends, the work stays pending, the indicator asks to sign in |
| The acknowledgement guard | An acknowledgement clears only the operation it answers and records only the generation that operation carried |
| A stopped app | An operation interrupted while `syncing` goes back to `pending` with its ID; the server may already have it, and its stored acknowledgement makes the resend safe |

---

## Troubleshooting

??? question "`flutter pub get` fails with *version solving failed*"
    Your Flutter is older than 3.50.2. Check with `flutter --version` and upgrade; the starter needs Dart 3.14.2 or later (`sdk: ^3.14.2` in `pubspec.yaml`).

??? question "The first `flutter test` or Android build hangs or fails while downloading"
    `sqflite_common_ffi` uses the `sqlite3` package, whose build step downloads a prebuilt SQLite the first time, for your computer (tests) and for Android (the first build). Check your network and run it again; later runs reuse the download.

??? question "In Chrome the app shows only a message"
    The web is not a target: `sqflite` does not run in a browser. Use the Android emulator (or another target from the table in Setup).

??? question "The indicator does not change after a save or a sync"
    Your provider read the summary once and is never read again. It must depend on something that is read again after every save, edit and sync step (hint 3 of Exercise 2.1).

??? question "The self-check cannot find *Retry*, or finds no *waiting to sync* text"
    The tests look for the exact texts `N changes waiting to sync`, `1 change waiting to sync` and `Retry`, on the history, while signed in. Check the spelling and that the indicator is above the summary in the list.

??? question "After a 401 my indicator shows nothing"
    After a 401 the session ends, so the history shows the signed-out view. The indicator must still show the waiting work there, with "Sign in to sync" (LAB-AC-3).

??? question "The defect tests still fail after my fix"
    Run `flutter test test/acknowledgement_guard_test.dart` and read the first failure. Fixing only one of the two decisions in `Outbox.acknowledge` is not enough: one decides which rows are deleted, the other which generation is recorded as synced (hint 2 of Exercise 2.3).

??? question "The demo data are in a strange state"
    Start once with `--dart-define=MOCK_RESET=true` added to the command: the device and the demo server start again from the fixtures.

??? question "The agent changed files it should not have"
    Restore a file with `git restore <file>`. `AGENTS.md` forbids changing `test/lab_self_check_test.dart`, and any change to `pubspec.yaml` needs your approval; tell the agent which files it may change.

---

!!! question "End-of-Lab Reflection"
    Take two minutes:

    1. Which of your predictions in Part 4 was wrong, and what did it teach you?
    2. Where in your team's product could a change be lost between "saved" and "sent"?
    3. What would you show the user of your product while work waits to be sent?

---

## Reference Solution

After the lab, the reference solution is published as Checkpoint 05 in the `checkpoints/` folder of the course materials repository, as Lab 6's reference solution is published as Checkpoint 04. It is one possible solution, with its tests; compare it with yours, including when your indicator reads the queue again.

## Further Reading

- [Lecture 7: Persistence and Offline Synchronization](../../lectures/lecture-07-persistence-offline-sync/README.md), including the team-project section for sprint 3
- [Course backend: Mood Tracker API](../../mood-tracker-api/README.md): setup, the offline-sync contract, and connecting from Flutter
- [Agentic SDLC: From Idea to Merge](../../guides/agentic-sdlc/README.md) (Guide 3): section 5.8 on updating the documentation, sections 5.9 and 5.10 on the pull request and its review, section 7 for the templates
- [AI tools policy](../../resources/ai-tools-policy.md)
- [The `sqflite` package on pub.dev](https://pub.dev/packages/sqflite), including its notes on transactions
- [The `sqflite_common_ffi` package on pub.dev](https://pub.dev/packages/sqflite_common_ffi): SQLite in tests and on desktop
