# Pending-work indicator: acceptance criteria (Lab 7)

The history gets an **indicator of pending work**: how many changes still wait for the server, why the latest attempt failed, and a **Retry** action that sends them again. Everything it shows comes from the durable queue (the `outbox` table), read with the supplied `Outbox.summary()` (`lib/data/outbox.dart`).

This copy of the Lecture 7 `end` app also contains **one supplied defect**, in the code that applies an acknowledgement of the server. Criterion 5 cannot pass until it is fixed. Finding and fixing it is part of the task (you may give it to a coding agent; see "The defect" below).

## Run it

The in-process mock is the default: no Python, no server. In a working copy (outside any synced folder), once: `flutter create --platforms=android,ios .`, then:

```bash
flutter test                                                       # see "Tests" below
flutter run -t lib/main_mock.dart --dart-define=MOCK_SCENARIO=lab --dart-define=MOCK_SIGNED_IN=true
```

The Android emulator is the default target. The `lab` scenario: every sync answer of the demo server takes 3 seconds; the very first sync request is applied by the server but never answered, so the app gives up after 10 seconds. The strip at the bottom shows how many entries the demo user has on the demo server. The demo data survive a restart; add `--dart-define=MOCK_RESET=true` once to start again from the fixtures. The 401 variant: `--dart-define=MOCK_SCENARIO=expired-on-sync` (the first sync request gets 401; sign in again with any email and password). The real backend is an optional route (`config/dev-android.json`, `dart run tool/configure_host.dart`, see `ARCHITECTURE.md`).

## Criteria

1. **Derived from the durable queue (LAB-AC-1).** The indicator on the history shows `1 change waiting to sync` or `N changes waiting to sync`, where N is `OutboxSummary.waiting`, read from the database, never a counter kept in a widget or a provider. With nothing waiting, no text containing `waiting to sync` is shown. Example: save two entries while signed in: `2 changes waiting to sync`. Give the indicator's outermost widget the key `Key('pending-work-indicator')`: the self-check looks for the indicator's texts inside that widget only (a SnackBar with the same words does not count).
2. **Visible after a restart (LAB-AC-2).** Stop the app with work waiting (on the Android emulator: stop it in the IDE, or swipe it away) and start it again: the same number is shown before anything is sent.
3. **Failure and retry (LAB-AC-3).** When an operation has failed, the indicator also shows `Last failure: ` followed by `OutboxSummary.latestFailure`, for example `Last failure: The server did not answer within 10 seconds.` A button labelled **Retry** (a `TextButton`, `FilledButton` or `OutlinedButton`) is shown while signed in and something waits; it starts the existing worker (`syncProvider.notifier.syncNow()`), so the operations keep their IDs and no duplicate work is queued. **A 401 is not a failure:** the work stays pending, and the indicator says `Sign in to sync` (while signed out with work waiting).
4. **No overlapping runs (LAB-AC-4).** Tapping Retry again while a sync runs starts no second run: every operation is sent once per run.
5. **An acknowledgement never clears a newer edit (LAB-AC-5).** Edit an entry while its previous change is being sent. By hand, start the app with `--dart-define=MOCK_SCENARIO=slow-sync --dart-define=MOCK_SIGNED_IN=true`: each sync answer arrives 8 seconds after the server applied the change, time enough to tap Retry, open the entry, Edit and Save. When the server acknowledges the first change, the indicator still shows `1 change waiting to sync` and the entry is not "Synced" (it waits, or is being sent); the same run then sends the edit, and the demo server ends with the edited note. The success of a run updates the indicator by itself.

## The defect

Something in the acknowledgement path is wrong: after an edit made during a send, the queue and the server disagree. The task text for a coding agent, if you use one: *Fix only the supplied acknowledgement-generation defect: an edit at generation B occurs while generation A is being sent; acknowledging A must leave B pending. Preserve the atomic queue, stable operation IDs, and server replay contract. Check durable state and remote backend state. Do not merely hide or reset the pending badge.* Review what it changes before you accept it.

## Tests

`flutter test` fails on this starter, on purpose, in exactly these tests:

- `test/lab_self_check_test.dart`: 6 of its 7 tests (the indicator does not exist yet; the two tests of criterion 5 also need the defect fixed); "LAB-AC-1: nothing waiting, no indicator text" already passes. Each failure ends with a sentence that says what is missing. Do not change this file.
- `test/acknowledgement_guard_test.dart`: "acknowledging A leaves a newer edit B pending" and "an edit during a send reaches the server with the next operation".
- `test/sync_worker_test.dart`: "an edit queued before its create was acknowledged is based on the create's revision".

When the task is done, every test passes. Add at least one test of your own for criterion 1 or 4.

**Out of scope:** background sync or timers, automatic retries, a second worker, deleting entries, changing the server or the mock's contract, a general merge of conflicts.

## Optional extension

Explore the prepared conflict scenario (`--dart-define=MOCK_SCENARIO=conflict`: edit the newest synced entry, Sync now) and explain the review policy in your pull request: what the app keeps, what the server holds, what Keep mine sends (which operation ID, which base revision), and why no change is merged automatically. You may also show `1 change needs review` or `N changes need review` (from `OutboxSummary.conflicts`) in the indicator.
