# Lab 5: Shared State and Navigation

<div class="lab-meta" markdown>
<div class="lab-meta__row"><span class="lab-meta__label">Course</span> Multiplatform Mobile Software Engineering in Practice</div>
<div class="lab-meta__row"><span class="lab-meta__label">Duration</span> 90 min in class</div>
<div class="lab-meta__row"><span class="lab-meta__label">Assessment</span> Not graded: from Lab 4 onwards, labs prepare you for the team project</div>
<div class="lab-meta__row"><span class="lab-meta__label">Prerequisites</span> Lecture 5, earlier in this meeting; Lab 4 (the agent workflow and the pull request)</div>
</div>

In [Lecture 5](../../lectures/lecture-05-architecture-state-navigation/README.md), the Mood Tracker grew from one screen to three: the history, a new-entry form and an entry's detail screen. All three show one shared list of entries, and the detail screen finds its entry by ID. Until now, an entry could only be created. In this lab you change an existing one: the user edits the note of an entry on its detail screen, and every screen must agree on the new note.

<div class="grid cards" markdown>

- :material-target:{ .lg .middle } **Learning Objectives**

    ---

    By the end of this lab, you will be able to:

    - [ ] Plan a change by naming which state is shared, which stays local, and the path the data takes
    - [ ] Change one entry in a Riverpod `Notifier` by assigning a new list, never by changing the old one
    - [ ] Use `ref.watch` in `build` and `ref.read` in a callback, and explain why
    - [ ] Keep a screen up to date by looking its entry up by ID, and handle an ID that matches no entry
    - [ ] Check the data path with a test that injects a repository, and record the evidence in a pull request

- :material-clock-outline:{ .lg .middle } **Time Estimate**

    ---

    | Section | Duration | Priority |
    |---------|----------|----------|
    | Setup and the task | ~10 min | Core |
    | Part 1: Plan the change | ~10 min | Core |
    | Part 2: Edit note | ~35 min | Core |
    | Part 3: Verify and review | ~15 min | Core |
    | Part 4: Away and back, unknown IDs | ~12 min | Core |
    | Part 5: Individual check and pull request | ~8 min | Core |
    | Optional extension: delete an entry | if time allows | Optional |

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
    Both course agents, **GitHub Copilot** (agent mode in VS Code) and **Mistral Vibe**, read `AGENTS.md` if you start them in the `mood_tracker` folder, as in [Lab 4, Part 3.3](../lab-04-interaction-state/README.md). This project's `AGENTS.md` is new since Lab 4: read it once yourself. It now says where shared state lives, that provider state is replaced and never changed in place, and that the agent may not change the self-check test.

---

## Setup and the Task (~10 min)

The starter is the Lecture 5 app (three screens, one shared list, routes by ID) plus three things prepared for this lab: a repository method `update`, an `ACCEPTANCE.md` with the criteria, and a self-check test. It does not depend on your Lab 4 work.

!!! warning "Flutter 3.50.2 or later required"
    Run `flutter --version` first. The starter needs Dart 3.14.2 or later (`sdk: ^3.14.2` in `pubspec.yaml`), which comes with Flutter 3.50.2 and later. With an older Flutter, `flutter pub get` stops with *version solving failed*; run `flutter upgrade` (see [Getting Ready](../../resources/GETTING_READY.md), Step 3).

```bash
cd course-materials
git pull
mkdir -p ~/flutter-work/lab5
cp -r labs/lab-05-shared-state-navigation/starter/mood_tracker ~/flutter-work/lab5/
cd ~/flutter-work/lab5/mood_tracker
flutter create --platforms=android,ios,web .
flutter pub get
git init
git add .
git commit -m "Start from the Lab 5 starter"
git branch -M main
```

Keep the working copy outside a synced folder (OneDrive, iCloud Drive, Dropbox): Flutter writes thousands of build files, and sync tools handle them badly. `flutter create` adds the platform folders and a `.gitignore`; it does not change `lib/`, `test/` or `pubspec.yaml`.

Put the starting point on GitHub now, so that Part 5 needs only a push and a pull request. Create an empty repository named `mood-tracker-lab5` (no README, no `.gitignore`), then:

```bash
git remote add origin git@github.com:<your-username>/mood-tracker-lab5.git
git push -u origin main
```

Run the tests:

```bash
flutter test
```

Two tests fail, on purpose. The last line reads `+37 -2: Some tests failed.`, and both failures are in `test/lab_self_check_test.dart`:

```text
The finder "Found 0 widgets with text "Edit note": []" (used in a call to "tap()") could not find
any matching widgets.
```

There is no **Edit note** button yet. Both tests pass once the task is done.

Start the app:

```bash
flutter run -d chrome
```

Chrome is the best target today, because its address bar lets you open any entry by its address. Tap **Weekend hike with friends.**: the address ends in `/#/entries/sample-4`. An Android emulator or a phone works too, but has no address bar; Part 4 shows what to do instead.

### The task

> On the detail screen of an entry, the user can change the entry's note. The history and the detail must always show the same note.

Open `ACCEPTANCE.md` in the project folder. It is the full text of the criteria; in short:

| Criterion | What must be true |
|---|---|
| **LAB-AC-1** Only the note changes | The detail screen has an **Edit note** button. It opens an editor that starts with the current note (empty when there is none). **Save note** stores the new note and closes the editor. The ID (and the address), the score and the time stay the same. |
| **LAB-AC-2** One source of truth | Back in the history, the same card shows the new note, and opening the entry again shows it too. The change goes through the notifier of `moodEntriesProvider`; no screen or widget keeps a second collection of entries. |
| **LAB-AC-3** No duplicates, the Lab 4 note rule | Saving again never adds an entry or changes another one: still 5 entries, average 6.8. Surrounding spaces are not saved; an empty note removes the note ("No note"); a note longer than `maxNoteLength` after trimming is rejected with "Keep the note to 2000 characters or fewer", and nothing changes. |
| **LAB-AC-4** Unknown IDs stay safe | `/entries/no-such-entry` still shows the not-found view, with no **Edit note** button. Asking the notifier to change the note of an unknown ID changes nothing and throws no error. |
| **LAB-AC-5** The data path is checked | Your own test injects a repository, changes a note through the notifier, and shows that the notifier's state and the repository both hold the new note, that ID, score and time are unchanged, and that the state is a new list. In the pull request you explain the data path in your own words. |

The two labels **Edit note** and **Save note** matter: the self-check test finds the buttons by their text.

### Exercise 0: State the expected behaviour

Before you open any code, write three short lines, for example in a text file you will later paste into your pull request:

1. On `/entries/sample-4`, after changing the note to "Weekend hike, then pizza." and tapping **Save note**, the screen shows …
2. After tapping the back arrow, the history shows …
3. Something that must **not** change: …

??? success "Compare with the criteria"
    1. The new note, score 9 and Mon, 19 Oct 2026 · 17:05; the address is still `/entries/sample-4`.
    2. Five cards; the card that said "Weekend hike with friends." now says "Weekend hike, then pizza."; the summary still shows 5 entries and an average score of 6.8.
    3. Any of: the ID, the score, the time, the order of the entries, the other entries, the number of entries.

---

## Part 1: Plan the Change (~10 min)

!!! abstract "TL;DR"
    Name the data path before you write code: which screen starts the change, which object replaces the list, who stores the change, and which screens rebuild. Decide which new state is shared and which stays in one widget.

This is how the app is wired today:

```mermaid
graph TD
    H["HomeScreen<br/><i>the history</i>"] -->|"ref.watch(moodEntriesProvider)"| N
    D["EntryDetailScreen<br/><i>finds its entry by ID</i>"] -->|"ref.watch(moodEntriesProvider)"| N
    NE["NewEntryScreen"] -.->|"ref.read(...notifier).add(score, note)"| N
    N["MoodEntriesNotifier<br/><b>owns the one list</b>"] ==>|"moodRepositoryProvider"| R["InMemoryMoodRepository<br/><i>stores entries, gives IDs</i>"]
    style N fill:#e0f2f1,stroke:#00796b,stroke-width:2px
    style R fill:#e3f2fd,stroke:#2196f3
```

The dotted arrow is an event: a callback reads the notifier once. The two arrows from the screens are subscriptions: a screen rebuilds when the list changes. The thick arrow shows where the notifier stores and loads entries. `ARCHITECTURE.md` describes the same path for saving a new entry:

```text title="ARCHITECTURE.md (excerpt)"
save:   MoodEntryForm.onSubmit(score, note)         (on /new)
          -> NewEntryScreen: ref.read(moodEntriesProvider.notifier).add(score, note)
          -> repository.add(...)                    (gives the ID and createdAt)
          -> state = [entry, ...state]              (a new list)
          -> context.go('/'): the history shows the new list
```

### 1.1 Exercise 1.1: Where does each piece of state live?

Copy this table into your notes and fill in the second and third columns:

| State | Lives in | Why there |
|---|---|---|
| The list of entries every screen shows | | |
| The stored entries | | |
| Whether the note editor is open | | |
| The note text while the user types | | |
| Which entry the detail screen shows | | |

### 1.2 Exercise 1.2: Write the edit path

Write the path for **edit** in the same style as **save** above: from the tap on **Save note** to the history showing the new note. Name the files you will change, and the ones you will not.

### 1.3 Exercise 1.3: Choose your checks

For each criterion, write how you will show it: a test (the self-check, or your own) or a step in the running app.

### 1.4 Explain your plan to a partner (~2 min)

Take turns. The listener asks one question: *"Where could a second copy of the entries, or of one entry, sneak into your plan?"*

??? tip "Hint 1: Where to look"
    The "Where state lives" table in `ARCHITECTURE.md` already has rows for the list, the stored entries and the form. Which rows does your change touch, and which rows are new? Lab 4's rule still applies: state belongs to the nearest widget that needs it, and only state that several screens share goes into a provider.

??? tip "Hint 2: Which files"
    The core needs three places: a new method in `lib/state/mood_entries_notifier.dart`, the button and the editor in `lib/screens/entry_detail_screen.dart` (or a new widget in `lib/widgets/` for the editor), and a test file in `test/`. The repository already has `update`, and the route already carries the ID. `ARCHITECTURE.md` changes in the same pull request.

??? tip "Hint 3: The shape of the path"
    The edit path mirrors the save path: a callback on the detail screen reads the notifier once and calls your method with the ID and the new note; the method stores the changed entry with `repository.update(...)` and assigns a new list in which only that entry is replaced; every screen that watches `moodEntriesProvider` rebuilds.

### Self-Check: Part 1

- [ ] Your plan names the files you will change and the ones you will not.
- [ ] You can say which new state is local and which is shared.
- [ ] Every criterion has a planned check.
- [ ] You explained the plan to a partner.

---

## Part 2: Edit Note (~35 min)

!!! abstract "TL;DR"
    One notifier method changes one entry with `copyWith`, stores it through the repository, and assigns a new list. The detail screen gets an **Edit note** button and an editor that reuses the Lab 4 note rule. Your own test injects a repository and checks the data path.

Start a branch for the change:

```bash
git switch -c edit-note
```

You can implement this part by hand (2.1 to 2.3) or delegate it to an agent (read 2.4 first). Either way, the requirements in 2.1 to 2.3 apply, and you must be able to explain every line.

### 2.1 Exercise 2.1: The notifier method

Add a method to `MoodEntriesNotifier` that takes an entry's ID and its new note (`null` removes the note). It must:

1. do nothing for an ID that matches no entry (LAB-AC-4);
2. create the changed entry with `copyWith`;
3. store it with the repository's `update`;
4. assign a new list, with the same order and length, in which only that entry is replaced.

Your model is the method that already exists:

```dart title="lib/state/mood_entries_notifier.dart (excerpt)"
  /// Stores a new entry and puts it at the top of the list.
  void add(int score, String? note) {
    final repository = ref.read(moodRepositoryProvider);
    final entry = repository.add(score: score, note: note);
    // Assign a new list instead of inserting into the old one. Riverpod
    // compares the old and the new state with ==, and a list changed in
    // place is still the same object, so nobody would be told.
    state = [entry, ...state];
  }
```

And these two pieces are ready for you:

```dart title="lib/models/mood_entry.dart (excerpt)"
  /// A copy of this entry with a different [note]; pass `null` to remove it.
  ///
  /// Only the note can change. The ID, the score and the creation time are
  /// copied unchanged, so the copy still describes the same moment.
  MoodEntry copyWith({required String? note}) {
    return MoodEntry(id: id, score: score, createdAt: createdAt, note: note);
  }
```

```dart title="lib/data/mood_repository.dart (excerpt)"
  /// Replaces the stored entry that has the same ID as [entry], and returns
  /// the stored entry.
  ///
  /// Throws an [ArgumentError] when no stored entry has that ID: changing an
  /// entry that does not exist is a mistake in the calling code.
  MoodEntry update(MoodEntry entry);
```

Two details are deliberate. `copyWith` takes a **required** `note`, so every call says what the note becomes, and `null` can mean "remove the note". And `update` throws for an unknown ID, so your method must check the ID before it calls `update`.

??? tip "Hint 1"
    `add` does three things: it reads the repository, asks it to store something, and assigns a new list. Your method does the same three things for an entry that already exists, after one extra step: finding that entry.

??? tip "Hint 2"
    `findEntry(state, id)` from `lib/models/mood_entry.dart` returns the entry or `null`. Return early when it is `null`. Then `entry.copyWith(note: note)` is the changed entry, and `update` stores it and returns it.

??? tip "Hint 3"
    Build the new list with a collection `for`, like the `for (final entry in entries)` inside the history's list: go through `state` and put each entry into the new list, except that the entry with your ID is replaced by the updated one. A conditional expression `condition ? a : b` works inside a list literal. Never call `insert`, `remove`, `add` or `[]=` on `state`.

??? question "Experiment: what if you change the list in place? (predict first, ~2 min)"
    When your method works, change it for a moment so that it puts the updated entry into the **existing** list (for example `state[index] = ...`) instead of assigning a new list. Predict what the detail screen and the history show after **Save note**, then try it. Undo the change afterwards.

    ??? success "What happens, and why"
        The detail screen shows the new note, but after **Back** the history still shows the old one, and the first self-check test fails. Changing the existing list never calls the `state` setter, so Riverpod tells nobody. The detail screen looked right only because closing the editor rebuilt it with its own `setState`. Adding `state = state;` afterwards does call the setter, but Riverpod 3 compares the old and the new state with `==` before it notifies anyone, and a list changed in place is still the same object, so the notification is dropped.

### 2.2 Exercise 2.2: The button and the editor

On the detail screen of an existing entry:

- a button labelled exactly **Edit note** opens an editor that starts with the current note (an empty field when there is none);
- **Save note** checks the note with the Lab 4 rule, stores it through your notifier method, and closes the editor;
- while the editor is open, it is the only text field on the screen (the self-check types into "the" text field);
- a **Cancel** button is welcome but not required.

The note rule already exists. Reuse it; do not write a second one:

```dart title="lib/widgets/mood_entry_form.dart (excerpt: validateNote)"
/// Returns an error message, or `null` when [note] is valid.
///
/// The note is optional. Only its trimmed text is saved, so only that counts
/// towards [maxNoteLength].
String? validateNote(String? note) {
  if (note != null && note.trim().length > maxNoteLength) {
    return 'Keep the note to $maxNoteLength characters or fewer';
  }
  return null;
}
```

The new-entry form shows how a note field uses it, and how the note is trimmed before it is passed on:

```dart title="lib/widgets/mood_entry_form.dart (excerpt: the note field)"
TextFormField(
  controller: _noteController,
  decoration: const InputDecoration(
    labelText: 'Note (optional)',
    border: OutlineInputBorder(),
  ),
  minLines: 1,
  maxLines: 3,
  // Show a character counter, but let the user type past the
  // limit so the validator can explain the problem instead of
  // silently cutting the text off.
  maxLength: maxNoteLength,
  maxLengthEnforcement: MaxLengthEnforcement.none,
  validator: validateNote,
),
```

```dart title="lib/widgets/mood_entry_form.dart (excerpt: the end of _save)"
    final note = _noteController.text.trim();
    widget.onSubmit(_score!, note.isEmpty ? null : note);
```

`MaxLengthEnforcement` is not part of `material_ui`: it comes from `package:flutter/services.dart`. If you copy the note field into another file, add `import 'package:flutter/services.dart';` at its top, as `mood_entry_form.dart` does; otherwise the analyzer reports *Undefined name 'MaxLengthEnforcement'*. That import is allowed: `AGENTS.md` replaces only `package:flutter/material.dart`.

**Your design decision:** where does "the editor is open" live? Only the detail screen needs it, so it is local state, and the detail screen becomes stateful. A screen that is stateful **and** uses `ref` is a [`ConsumerStatefulWidget`](https://pub.dev/documentation/flutter_riverpod/latest/flutter_riverpod/ConsumerStatefulWidget-class.html). Turning the existing detail screen into one is boilerplate, so here it is. It contains nothing of the task yet:

```dart title="Boilerplate: EntryDetailScreen as a ConsumerStatefulWidget (no task logic)"
class EntryDetailScreen extends ConsumerStatefulWidget {
  const EntryDetailScreen({super.key, required this.entryId});

  /// The ID from the address. It may belong to no entry at all.
  final String entryId;

  @override
  ConsumerState<EntryDetailScreen> createState() => _EntryDetailScreenState();
}

class _EntryDetailScreenState extends ConsumerState<EntryDetailScreen> {
  @override
  Widget build(BuildContext context) {
    // ref is a field of ConsumerState; the ID is now widget.entryId.
    final entry = findEntry(ref.watch(moodEntriesProvider), widget.entryId);
    if (entry == null) return const NotFoundScreen();
    // ... the rest of the existing build method, unchanged
  }
}
```

The widget class keeps the constructor and the field; `createState` creates the `State`; in a `ConsumerState`, `ref` is a field, so `build` takes only the `BuildContext`, and the ID is `widget.entryId`. Replace the last comment with the rest of the existing `build` method. Your flag, your callback and the editor then go into `_EntryDetailScreenState`.

Other designs are fine if they meet the criteria and you can explain them:

- **An inline editor** on the detail screen, as a small widget of its own (like `MoodEntryForm`) or directly in the screen. This needs nothing you have not seen.
- **A separate route** such as `/entries/:id/edit`. Nest it under `entries/:id` in `lib/router.dart` and add it to the routes table in `ARCHITECTURE.md` in the same change (an `AGENTS.md` rule).
- **A dialog.** It works, but `showDialog` returns a `Future` that you `await`; Futures arrive in Lecture 6. Use it only if you can explain what happens while the dialog is open.

??? tip "Hint 1"
    "Is the editor open?" is a yes/no value that only one screen needs. Where did Lab 4 keep the selected score, which only the form needed?

??? tip "Hint 2"
    A `bool` field in the detail screen's `State`, changed with `setState`, decides what the note area shows: the note and the **Edit note** button, or the editor. A collection `if` with `else` inside the `children` list does exactly this.

??? tip "Hint 3"
    The editor is a small form, like `MoodEntryForm`: its own `GlobalKey<FormState>`, and its own `TextEditingController`, created once in `initState` with the current note (`TextEditingController(text: ...)`) and released in `dispose`. On **Save note** it validates, trims, turns an empty note into `null`, and calls a callback. The screen's callback reads the notifier, calls your method, and closes the editor with `setState`.

### 2.3 Exercise 2.3: Your test of the data path (LAB-AC-5)

The self-check tests use the app from the outside, through its buttons. They cannot see the repository: **they still pass if your method never calls `update`**, because the screens show the notifier's list. Only a test that injects a repository and reads it back can show that the change was stored. That matters from Lecture 6 on, when the repository is the course server.

Start from the setup in `test/mood_entries_notifier_test.dart`:

```dart title="test/mood_entries_notifier_test.dart (excerpt)"
void main() {
  late InMemoryMoodRepository repository;
  late ProviderContainer container;

  setUp(() {
    // Inject a small, known repository instead of the sample data.
    repository = InMemoryMoodRepository([
      MoodEntry(id: 'b', score: 7, createdAt: DateTime(2026, 11, 2, 9)),
      MoodEntry(id: 'a', score: 5, createdAt: DateTime(2026, 11, 1, 9)),
    ]);
    // ProviderContainer.test disposes the container when the test ends.
    container = ProviderContainer.test(
      overrides: [moodRepositoryProvider.overrideWithValue(repository)],
    );
  });
```

Write a test (in a new file such as `test/edit_note_test.dart`, or in that file) that changes a note through your method and checks that:

- the entry in the notifier's state **and** the entry in `repository.getAll()` have the new note;
- the ID, the score and `createdAt` are unchanged;
- the state is a new list.

The last point has a model in the same file:

```dart title="test/mood_entries_notifier_test.dart (excerpt)"
  test('add replaces the list instead of changing it in place', () {
    final before = container.read(moodEntriesProvider);

    container.read(moodEntriesProvider.notifier).add(3, null);

    expect(container.read(moodEntriesProvider), isNot(same(before)));
    expect(before, hasLength(2)); // the old list is untouched
  });
```

Worth adding if you have time: an unknown ID changes nothing; repeating the change does not duplicate the entry; `null` removes the note.

??? tip "Hint"
    In the fixture above, entry `b` has no note, so any note you give it is visibly new; you can also add `note: '...'` to it. Call your method through `container.read(moodEntriesProvider.notifier)`, then look the entry up with `findEntry` in `container.read(moodEntriesProvider)` and in `repository.getAll()`.

### 2.4 If you delegate to an agent

Ask for a plan first and compare it with your own plan from Part 1:

```text
Read AGENTS.md, ARCHITECTURE.md and ACCEPTANCE.md. Plan how to meet
LAB-AC-1 to LAB-AC-5. You may change lib/state/mood_entries_notifier.dart,
lib/screens/entry_detail_screen.dart, new files in lib/widgets/ and test/,
and ARCHITECTURE.md. Do not change test/lab_self_check_test.dart.
Show me the plan before you edit anything.
```

When it has finished, review the diff (`git status`, `git diff`) and look for:

- `insert`, `remove`, `add` or `[]=` called on `state`, or `state = state`;
- a screen or widget that keeps its own list of entries, or a copy of an entry in a field;
- `ref.watch` inside a callback, or `ref.read` inside `build`;
- the number 2000, or a second validation rule, instead of `validateNote` and `maxNoteLength`;
- a change to `test/lab_self_check_test.dart` or `pubspec.yaml`;
- the whole list loaded again from the repository after `update`, instead of one entry replaced. One way an agent does this is `ref.invalidateSelf()`, which throws the notifier's state away so that its `build` runs again and reads the repository. It works here, but once the repository is the server (Lecture 6), every such reload is a request;
- `ARCHITECTURE.md` still saying that nothing calls `update`.

!!! note "No access to a coding agent?"
    Do 2.1 to 2.3 yourself with the hints, review your own diff with the same list, and write "No AI used" in the pull request.

### Self-Check: Part 2

- [ ] **Edit note** and **Save note** work on `/entries/sample-4`.
- [ ] Your notifier method assigns a new list; nothing changes `state` in place.
- [ ] `ref.watch` appears only in `build`, `ref.read` only in callbacks.
- [ ] Your own injected test exists and passes.
- [ ] `flutter test` passes, including both self-check tests.

Commit your work:

```bash
git add lib test ARCHITECTURE.md
git commit -m "Edit the note of an entry on its detail screen"
```

---

## Part 3: Verify and Review (~15 min)

!!! abstract "TL;DR"
    Run the checks and every criterion yourself, then let a partner review your change against your plan. An agent can help you find a cause; the evidence is what you saw.

### 3.1 The gate

```bash
flutter analyze
flutter test
```

Expect "No issues found!" and a last line that ends in `All tests passed!`. Copy both real results into your notes for the pull request.

### 3.2 Each criterion by hand

Run the app and try every criterion. Write down what you saw, criterion by criterion, as you go: the pull request needs it.

| Criterion | Do this | You should see |
|---|---|---|
| LAB-AC-1 | Open **Weekend hike with friends.**, tap **Edit note**, change the note to "Weekend hike, then pizza.", tap **Save note** | The new note; score 9; Mon, 19 Oct 2026 · 17:05; the address still ends in `/entries/sample-4` |
| LAB-AC-2 | Tap the back arrow, then open the same entry again | The same card shows the new note; the detail shows it again |
| LAB-AC-3 | Save again with the same note, then with another one; then save a note of only spaces | Still 5 entries, average score 6.8; spaces-only gives "No note" in the detail and in the history |
| LAB-AC-3 | A note longer than 2000 characters | "Keep the note to 2000 characters or fewer"; nothing changes. Hard to type by hand: the second self-check test covers it |
| LAB-AC-4 | In the address bar, change the part after `#` to `/entries/no-such-entry` | The not-found view, **Back to history**, no **Edit note** |
| LAB-AC-5 | Your test, and your explanation in the pull request | Your test's name in the `flutter test` output |

### 3.3 Peer review (~7 min)

Swap with your partner from Part 1. The reviewer reads the diff (`git diff main`) with the author's plan next to it, and checks:

- [ ] The diff matches the plan; nothing unrelated changed; `test/lab_self_check_test.dart` is unchanged.
- [ ] No screen or widget keeps its own list of entries or a copy of an entry.
- [ ] `state` is always assigned a new list.
- [ ] `ref.watch` only in `build`, `ref.read` only in callbacks.
- [ ] The editor uses `validateNote` and `maxNoteLength`.
- [ ] `ARCHITECTURE.md` describes the code as it now is.

Then the reviewer asks: *"Which of your tests would fail if your method changed the list in place?"* The author answers from the code, not from memory. The full checklist is in [Guide 3, section 5.10, Review and Merge](../../guides/agentic-sdlc/README.md#stage-review).

### Self-Check: Part 3

- [ ] You have the real `flutter analyze` and `flutter test` results.
- [ ] You tried every criterion in the running app and wrote down what you saw.
- [ ] A partner reviewed your diff, and you answered their question.

---

## Part 4: Away and Back, Unknown IDs (~12 min)

!!! abstract "TL;DR"
    The same mechanisms, under new conditions. For each step, write a one-line prediction **before** you run it. After that, help is allowed.

### 4.1 Away and back

Change the note of **Productive morning in the library.**, go back to the history, open another entry, go back, and open the edited entry again. What does each screen show?

??? success "What happens, and why"
    The new note, every time. There is one list, in `MoodEntriesNotifier`, and it is not disposed while no screen shows it (providers declared by hand are not disposed automatically). The detail screen looks its entry up by ID in that list on every build, so it cannot show an old copy. While a detail screen covers the history, Riverpod 3 pauses the history's listener; the history catches up as soon as it is visible again.

### 4.2 An unknown ID

Open `/#/entries/no-such-entry`. What appears, and is there an **Edit note** button?

??? success "What happens, and why"
    The not-found view ("There is no entry at this address.") with **Back to history**, and no **Edit note**. The route `/entries/:id` accepts any ID; the detail screen asks `findEntry` for it, gets `null`, and returns `NotFoundScreen` before it builds any button:

    ```dart title="lib/screens/entry_detail_screen.dart (starter excerpt)"
        // Look the entry up in the shared list on every build. A copy of the
        // entry handed over by the history would go stale after a change.
        final entry = findEntry(ref.watch(moodEntriesProvider), entryId);
        if (entry == null) return const NotFoundScreen();
    ```

    Your notifier method is the second line of defence: it ignores an unknown ID instead of letting `update` throw.

### 4.3 A new entry

Create an entry with **New entry**, then open it. Predict its address first. Then edit its note.

??? success "What happens, and why"
    `/#/entries/entry-1` for the first entry created since the app started (then `entry-2`, and so on): the repository's `add` gives the ID, not the form. Editing works exactly as for a sample entry, because your method only needs the ID.

### 4.4 After a hot restart

Press ++shift+r++ in the terminal that runs the app (hot restart). Then open `/#/entries/entry-1` and `/#/entries/sample-4` again; type the address if the app went back to the history. Predict both.

??? success "What happens, and why"
    `entry-1` shows the not-found view, and `sample-4` has its original note "Weekend hike with friends." again. A hot restart starts the program from the beginning: the repository is created again from the sample entries, and its ID counter starts again at 1. Nothing is saved yet. IDs from the server arrive in Lecture 6, and saving on the device in Lecture 7.

!!! note "No address bar (emulator or phone)?"
    Use a widget test instead. `test/pump_app.dart` starts the app at any address, as the second self-check test does:

    ```dart title="test/lab_self_check_test.dart (excerpt)"
        await pumpApp(tester, location: '/entries/sample-4');
    ```

    `test/navigation_test.dart` already has the test *"an unknown entry ID shows the not-found view"*; read it and add an `expect` that there is no **Edit note**.

### Self-Check: Part 4

- [ ] You wrote a prediction before each step, and you can explain any prediction that was wrong.
- [ ] You can say why an unknown ID can never reach your editor.

---

## Part 5: Individual Check and Pull Request (~8 min)

!!! abstract "TL;DR"
    Answer three questions on your own, without generative AI (documentation and the code are allowed). Then open the pull request with your evidence.

### 5.1 Individual check

These questions build on the comprehension check at the end of the lecture, but they ask about **your own code**. Write short answers in your own words; they go into the pull request.

1. Quote the line in your code that gives the shared list its new value, and the line that stores the changed entry. For each line, name the class and the folder it is in, and say why it belongs there and not in the detail screen.
2. Your **Save note** callback reaches the notifier with `ref.read`, and your detail screen's `build` uses `ref.watch`. Why each? If you swapped the two in your detail screen, what exactly would the user see, and when? Be precise: some things would still look right.
3. Suppose the editor were a separate screen at `/entries/:id/edit`, and the detail screen handed it the current `MoodEntry` object instead of letting it look the entry up by the ID in the address. Give one situation in which that edit screen would start with the wrong note, or with no entry at all. What would the user see, and what would an edit screen that looks the entry up by ID do instead?

Also write the **data path** of your change in your own words: from the tap on **Save note** to the history showing the new note (LAB-AC-5).

### 5.2 Open the pull request

Your repository on GitHub has `main` since Setup. Push your branch:

```bash
git push -u origin edit-note
```

Open a pull request from `edit-note` to `main` in `mood-tracker-lab5`. The description follows the pull-request template of [Guide 3, section 5.9, Pull Request](../../guides/agentic-sdlc/README.md#stage-pr) (and section 7, Templates), adapted for this lab:

```markdown
## What and why
<!-- One or two sentences: the Edit note action. Link ACCEPTANCE.md. -->

## Design
<!-- Three to five lines: the new notifier method, where "the editor is open"
     lives and why, and how the history learns about the change. -->

## How to review
- <!-- Where to start reading -->
- <!-- The risky part, and the test that covers it -->

## Evidence
- [ ] `flutter analyze`: <!-- real result -->
- [ ] `flutter test`: <!-- real last line -->
- [ ] Ran on: <!-- Chrome, emulator or phone -->

| Criterion | How I checked it | Result |
|---|---|---|
| LAB-AC-1 Only the note changes | | |
| LAB-AC-2 One source of truth | | |
| LAB-AC-3 No duplicates, the note rule | | |
| LAB-AC-4 Unknown IDs stay safe | | |
| LAB-AC-5 The data path is checked | <!-- the name of your test --> | |

## The data path, in my own words
<!-- From the tap on Save note to the history showing the new note. -->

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

Every line under *Evidence* must come from output you saw. No conversation transcript is needed, and never put passwords, access tokens or personal data in a prompt or a pull request. Ask your partner from Part 3 to leave their review as a comment. If you run out of time, finish the pull request before Lab 6; the individual answers are written now, in class.

### Self-Check: Part 5

- [ ] Your individual answers are your own, written without generative AI.
- [ ] Your pull request has real results for every criterion, the data path, and the AI note (or "No AI used").

!!! success "Checkpoint: Lab 5 complete"
    You changed shared data through one owner, kept the screens consistent by ID, and showed with a test where the data goes. This is the pattern your team's first slice needs.

---

## Optional Extension: Delete an Entry

From `ACCEPTANCE.md`: add a delete action with a confirmation on the detail screen. After the entry is deleted, its address (`/entries/<id>`) shows the not-found view, and the history no longer lists it.

- The repository has no `delete` yet: you add it to `MoodRepository` and to `InMemoryMoodRepository`. The notifier method assigns a new list without the entry; it never calls `remove` on `state`.
- **The confirmation can stay on the screen**, for example a small card with **Cancel** and **Delete** that appears above the entry. That needs only local state, like your editor. A dialog also works, but `showDialog` returns a `Future` (Lecture 6).
- You do not have to navigate after the delete. The detail screen watches the list; when its entry is gone, it finds nothing for its ID and shows the not-found view, exactly as for any unknown ID. If the deleted entry stays on the screen, check how the detail screen gets the list in `build`.
- Test it: delete an entry, then check that its address shows the not-found view and that the history has one card fewer.

---

## Team Project: Sprint 2

Sprint 2 builds your team's first slice of your own product: core screens, navigation and basic state management. Near the end of the [Lecture 5 page](../../lectures/lecture-05-architecture-state-navigation/README.md), the section *Team Project: Sprint 2* lists what the slice needs: shared data in providers behind a repository, routes with stable IDs and a not-found view, form input kept local, and `AGENTS.md` and `ARCHITECTURE.md` updated in the same pull request as the code. Read it with your team before you plan the sprint.

---

## Quick Quiz

<quiz>
Your note-changing method does `state[index] = updated;` and nothing else. After **Save note**, the detail screen shows the new note. What does the history show after **Back**?

- [ ] The new note, because the history watches `moodEntriesProvider`
- [x] The old note, because the `state` setter was never called
- [ ] The new note, because the paused history catches up when visible
- [ ] An error, because Riverpod forbids changing `state` in place

---

**The old note.** `state[index] = updated` changes the existing list and never calls the `state` setter, so Riverpod tells nobody. Riverpod does not forbid the change; it is never told about it. Adding `state = state;` would not help either: it calls the setter, but Riverpod 3 compares the old and the new state with `==`, and the list is still the same object. The detail screen looked right only because closing the editor rebuilt it.
</quiz>

<quiz>
Only the detail screen needs to know whether the note editor is open. Where should that flag live?

- [ ] In `MoodEntriesNotifier`, next to the list of entries
- [ ] In `MoodEntry`, as a new `isEditing` field
- [ ] In a new provider in `lib/state/`, so tests can read it
- [x] In the detail screen's `State`, changed with `setState`

---

**In the screen's `State`.** State that only one widget needs stays in that widget; providers are for state that several screens share. `MoodEntry` describes a mood, not what the screen is doing.
</quiz>

<quiz>
The **Save note** callback must reach the notifier. Which call belongs there?

- [x] `ref.read(moodEntriesProvider.notifier)`, then call your method
- [ ] `ref.watch(moodEntriesProvider.notifier)`, then call your method
- [ ] `ref.read(moodEntriesProvider)`, then replace the entry in that list
- [ ] `ref.watch(moodEntriesProvider)`, then replace the entry in that list

---

**`read`, then the notifier's method.** A callback needs the notifier once, at the moment of the tap; `watch` subscribes the widget to changes and belongs in `build`. Replacing an entry in the list you got back changes `state` in place. Riverpod does not stop you from calling `watch` in a callback, which is why the rule is in `AGENTS.md` and in code review.
</quiz>

<quiz>
You open `/#/entries/no-such-entry`. What should the app show?

- [ ] The history, because the router falls back to `/`
- [ ] A red error screen, because `findEntry` returns `null`
- [x] The not-found view, with no **Edit note** button
- [ ] The detail layout, with empty fields and **Edit note** disabled

---

**The not-found view.** The route `/entries/:id` matches any ID, so the router does not fall back. The detail screen gets `null` from `findEntry` and returns `NotFoundScreen` before it builds any button.
</quiz>

<quiz>
Both self-check tests pass, but your method assigns the new list without calling `repository.update`. Which check shows the problem?

- [ ] `flutter analyze`, which reports the unused repository
- [x] A test that injects a repository and reads it back
- [ ] Opening the entry again in the running app
- [ ] Running the two self-check tests a second time

---

**An injected repository.** The screens show the notifier's list, so the app and the self-check look right. Only a test that reads the repository sees that the change was never stored. From Lecture 6, the repository is the server, and the note would be lost on the next load.
</quiz>

---

## Summary

| Concept | Key takeaway |
|---------|--------------|
| Shared and local state | The list of entries lives in the notifier; whether the editor is open, and the text being typed, stay in one widget's `State` |
| Replace, don't mutate | Assign a new list; changing the list in place never calls the `state` setter, so no one is told |
| `watch` and `read` | `watch` in `build` subscribes the screen; `read` in a callback gets the notifier once |
| Stable IDs | The address carries only the ID; the screen looks the entry up on every build, so it never shows a stale copy |
| Unknown IDs | `findEntry` returns `null`, the screen shows the not-found view, and the notifier ignores the ID |
| Evidence | The self-check tests the app from the outside; an injected test checks the data path |

---

## Troubleshooting

??? question "`flutter pub get` fails with *version solving failed*"
    Your Flutter is older than 3.50.2. Check with `flutter --version` and upgrade; the starter needs Dart 3.14.2 or later (`sdk: ^3.14.2` in `pubspec.yaml`), which an older SDK does not have.

??? question "`Bad state: No ProviderScope found`"
    A widget that uses `ref` was built without a `ProviderScope` above it. In the app, `main` already wraps `MoodTrackerApp` in one; check that it is still there. In your own widget test, start the app with `pumpApp` from `test/pump_app.dart`, which creates a new `ProviderScope` for each test, or wrap what you pump in `ProviderScope(child: ...)`.

??? question "The detail shows the new note, but the history still shows the old one"
    Two causes produce exactly this:

    - Your method changes `state` in place (`[]=`, `insert`, `remove`, perhaps followed by `state = state`). Assign a new list. Your injected test catches this with `isNot(same(before))`.
    - `HomeScreen.build` uses `ref.read` instead of `ref.watch`, so the history never subscribed.

??? question "I used `ref.watch` in a callback, or `ref.read` in `build`, and nothing broke"
    Riverpod 3.5 does not stop you, and the tests may still pass. Both still break the `AGENTS.md` rule: `ref.watch` in `build`, `ref.read` in callbacks. `watch` subscribes the widget so that it rebuilds when the value changes, and subscribing is the job of `build`; a callback needs the value once, at the moment of the tap. Change the code so that it follows the rule.

??? question "Every entry opens the not-found view, or *Null check operator used on a null value*"
    A route ID typo. Three places must agree: the path in `context.go('/entries/${entry.id}')`, the route `path: 'entries/:id'` in `lib/router.dart`, and `state.pathParameters['id']!`. A wrong path matches no route and shows the not-found view; a wrong parameter name gives `null`, and `!` fails. If you added a route, nest it, list it in `ARCHITECTURE.md`, and use hot restart (++shift+r++): the router is created once in `main`, so hot reload does not pick it up.

??? question "The self-check cannot find *Edit note*, or finds more than one text field"
    The tests find the buttons by their exact text, **Edit note** and **Save note**, and type into the only `TextField` on the screen. Check the labels, check that the button appears on the detail screen of an existing entry, and hide any other text field while the editor is open.

??? question "The over-limit self-check fails, although I use `validateNote`"
    If the field has `maxLength` without `maxLengthEnforcement: MaxLengthEnforcement.none`, Flutter cuts the text at 2000 characters, so there is nothing left to reject and the note changes. Copy both lines from `MoodEntryForm`, with its `package:flutter/services.dart` import, so the validator can explain the problem.

??? question "The saved note keeps its spaces, or the editor forgets what I typed"
    Trim the note before you pass it on, and turn an empty note into `null`, as `MoodEntryForm` does. If the text resets while you type, the `TextEditingController` is probably created in `build`: create it once in `initState` and release it in `dispose`, as in Lab 4.

??? question "The agent changed files it should not have"
    Restore a file with `git restore <file>`. `AGENTS.md` forbids changing `test/lab_self_check_test.dart`, and any change to `pubspec.yaml` needs your approval; tell the agent which files it may change.

---

!!! question "End-of-Lab Reflection"
    Take two minutes:

    1. Which of your predictions in Part 4 was wrong, and what did it teach you?
    2. What did you change in your plan from Part 1 while you implemented it, and why?
    3. Which data in your team's product will several screens share, and what will its ID be?

---

## Reference Solution

After the lab, the reference solution is published as Checkpoint 03 in the `checkpoints/` folder of the course materials repository, just as Lab 4's was published as Checkpoint 02. It is one possible solution, with its tests; compare it with yours, including where you put the editor's state.

## Further Reading

- [Lecture 5: Architecture, Shared State and Navigation](../../lectures/lecture-05-architecture-state-navigation/README.md), including the team-project section for sprint 2
- [Agentic SDLC: From Idea to Merge](../../guides/agentic-sdlc/README.md) (Guide 3): section 5.8 on updating the documentation, sections 5.9 and 5.10 on the pull request and its review, section 7 for the templates
- [AI tools policy](../../resources/ai-tools-policy.md)
- [Riverpod: Getting started](https://riverpod.dev/docs/introduction/getting_started) and [What's new in Riverpod 3.0](https://riverpod.dev/docs/whats_new) (`==` filtering, pausing of hidden listeners)
- [Riverpod: Automatic disposal](https://riverpod.dev/docs/concepts2/auto_dispose)
- [`ConsumerStatefulWidget` in the flutter_riverpod API reference](https://pub.dev/documentation/flutter_riverpod/latest/flutter_riverpod/ConsumerStatefulWidget-class.html)
- [go_router on pub.dev](https://pub.dev/packages/go_router) and [Flutter: Navigation and routing](https://docs.flutter.dev/ui/navigation)
- [Flutter cookbook: Build a form with validation](https://docs.flutter.dev/cookbook/forms/validation)
