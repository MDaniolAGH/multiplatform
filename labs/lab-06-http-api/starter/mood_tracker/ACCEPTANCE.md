# Refresh the history: acceptance criteria (LAB-1)

The history gets a **Refresh** action that loads the list from the server again. While it loads, and if it fails, the list that was last loaded successfully stays on screen.

Run the app on the lab fixture, which is already signed in and needs no server:

```bash
flutter run -d chrome -t lib/main_lab.dart
```

Every answer of the fixture takes 2 seconds, and the answers to the list request follow a fixed script (`lib/data/lab_refresh_fixture.dart`): the first load gives the five sample entries; the first refresh gives six ("Added on another device." on top); the second refresh fails with 500 Internal Server Error; every later one gives an empty list (everything was deleted on another device). Restart the app to start the script again.

1. **One bounded request, with progress (LAB-AC-1).** The app bar of the history has an icon button with the tooltip **Refresh**. Tapping it sends one GET /moods request, with the lecture's time limit (10 seconds), and shows a progress indicator (any `ProgressIndicator`) until the answer arrives.
2. **No overlapping requests (LAB-AC-2).** Tapping Refresh again while a refresh is running sends no second request. Your own test shows it: with an injected server, start a refresh, start another one before the first has finished, and check that the server received one list request for both.
3. **The list stays visible (LAB-AC-3).** While a refresh runs, the entries that were on screen stay on screen, and the summary still counts them. Example: during the first refresh, the five sample entries and the summary 5 / 6.8 stay visible.
4. **A failed refresh keeps the list and offers a deliberate retry (LAB-AC-4).** When a refresh fails, the last successfully loaded list stays visible, with a message that starts with **Could not refresh** and says why, and a **Try again** button. Nothing is retried automatically after a 500. Example: after the second refresh, the six entries stay, and the message names the server problem (500).
5. **A successful refresh replaces the list (LAB-AC-5).** The new typed list replaces the old one, the summary counts it, and the failure message disappears. A genuinely empty answer is a result too: the history then shows "No entries yet. Tap New entry to add your first one.", not the old list and not an error. Example: Try again after the failed refresh gives the empty list.

**A 401 is not a failed refresh.** If the server answers a refresh with 401, the lecture's rule applies: the session ends and the login screen says "Your session has ended. Please log in again." Check it with `flutter run -d chrome -t lib/main_lab.dart --dart-define=LAB_FIXTURE=expired` (the first refresh gets 401; any email and password log in again). Never show the previous list of an ended session after logging in again.

`test/lab_self_check_test.dart` checks parts of criteria 1, 3, 4 and 5 and the 401 rule from the outside. It fails until the task is done; do not change it.

**Out of scope:** pull-to-refresh gestures, refreshing every few seconds or in the background (no polling and no timers), refreshing a single entry, saving the list on the device (Lecture 7), changing the retry policy or the time limit.

## Optional extensions

- Show when the list was last refreshed successfully, for example "Updated 14:05" under the summary. Take the time from an injected clock (a provider that tests can override), not from `DateTime.now()` inside a widget, and keep the old time when a refresh fails.
- For your team: write down how the same refresh behaviour maps onto your own backend (the course API, Firebase or Supabase) in your project's `ARCHITECTURE.md`.
