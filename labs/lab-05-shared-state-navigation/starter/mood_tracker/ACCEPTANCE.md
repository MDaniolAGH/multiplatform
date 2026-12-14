# Edit a note on the detail screen: acceptance criteria (Lab 5)

The detail screen of an entry gets an action that changes the entry's note. The change goes through the shared `MoodEntriesNotifier`, so the history and the detail always show the same note.

1. **Only the note changes (LAB-AC-1).** The detail screen of an existing entry has a button labelled **Edit note**. It opens an editor that starts with the current note (an empty field when there is none). **Save note** stores the new note and closes the editor, and the detail screen shows the new note. The entry keeps its ID (the address stays `/entries/<id>`), its score and its time. Example: on `/entries/sample-4`, changing "Weekend hike with friends." to "Weekend hike, then pizza." keeps score 9 and Mon, 19 Oct 2026 · 17:05.
2. **One source of truth (LAB-AC-2).** After saving, going back to the history shows the new note on the same card, and opening the entry again shows it too. No screen or widget keeps a second collection of entries: the note is changed through `moodEntriesProvider`'s notifier, and the detail screen still looks the entry up by its ID.
3. **No duplicates, Lab 4's note rule (LAB-AC-3).** Saving again, with the same or another note, never adds an entry or changes another entry: the history still has 5 entries with an average of 6.8. The note follows the same rule as a new entry: surrounding spaces are not saved; an empty or spaces-only note removes the note ("No note"); a note longer than `maxNoteLength` (2000 characters) after trimming is rejected with "Keep the note to 2000 characters or fewer", and nothing changes.
4. **Unknown IDs stay safe (LAB-AC-4).** An address with an unknown ID, such as `/entries/no-such-entry`, still shows the not-found view and offers no Edit note button. Asking the notifier to change the note of an ID that does not exist changes nothing and throws no error.
5. **The data path is checked (LAB-AC-5).** A test injects a repository with known entries (`ProviderContainer.test` with `moodRepositoryProvider.overrideWithValue(...)`, as in `test/mood_entries_notifier_test.dart`), changes a note through the notifier, and shows that the notifier's state and the repository both hold the new note, that the ID, score and time are unchanged, and that the state is a new list. In the pull request, you also explain the data path in your own words.

`test/lab_self_check_test.dart` checks parts of criteria 1 to 3 from the outside. It fails until the task is done.

Out of scope: changing the score or the time; deleting entries (optional extension below); saving to disk or to a server.

## Optional extension

Add a delete action with a confirmation on the detail screen. After the entry is deleted, its address (`/entries/<id>`) shows the not-found view, and the history no longer lists it.
