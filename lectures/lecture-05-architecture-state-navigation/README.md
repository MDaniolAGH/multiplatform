# Lecture 5: Architecture, Shared State and Navigation

<!-- glossary-skip: Provider -->

<div class="lab-meta" markdown>
<div class="lab-meta__row"><span class="lab-meta__label">Course</span> Multiplatform Mobile Software Engineering in Practice</div>
<div class="lab-meta__row"><span class="lab-meta__label">Duration</span> 90 min</div>
<div class="lab-meta__row"><span class="lab-meta__label">Prerequisites</span> Lecture 4 and Lab 4: the Lab 4 result (Checkpoint 02) is today's starting point. Lab 5 follows this lecture in the same meeting</div>
</div>

<div class="grid cards" markdown>

- :material-target:{ .lg .middle } **Learning Outcomes**

    ---

    By the end of this lecture, you will be able to:

    - [ ] Decide whether a piece of state stays in one widget, goes into a shared notifier, or belongs behind a repository, and justify the choice
    - [ ] Explain a hand-declared Riverpod notifier: why `add` assigns a new list, and why `build` watches while callbacks read
    - [ ] Navigate between list, detail and create screens by a stable ID, and give a defined result for an unknown ID or address
    - [ ] Show with a test or a run that one update reaches every screen and that no screen keeps its own copy of the list

- :material-clock-outline:{ .lg .middle } **Programme (90 min)**

    ---

    | Section | Duration |
    |---------|----------|
    | 1. Today's target | 5 min |
    | 2. The starting model: who owns the list? | 10 min |
    | 3. One shared list (starter → mid) | 20 min |
    | 4. Draw the architecture | 10 min |
    | 5. Three screens, one list (mid → end), with an agent review | 20 min |
    | 6. Unknown IDs, new IDs and stale copies | 15 min |
    | 7. Recap and comprehension check | 10 min |

</div>


---

## Get the Code

Today's example lives in the course repository, in three complete projects:

| Folder | What it is |
|---|---|
| `lectures/lecture-05-architecture-state-navigation/demo/starter/mood_tracker` | **Start here.** The Lab 4 result (Checkpoint 02): one screen with the form, the summary and the history. flutter_riverpod and go_router are installed but not used yet |
| `lectures/lecture-05-architecture-state-navigation/demo/mid/mood_tracker` | After Section 3: the same screen, with stable IDs, a repository and one shared notifier, plus a first `ARCHITECTURE.md` |
| `lectures/lecture-05-architecture-state-navigation/demo/end/mood_tracker` | After Section 5: three screens (history, new entry, detail) connected by ID-based routes, and a not-found view |

The projects ship without platform folders. Copy one out of the repository first:

```bash
cp -r lectures/lecture-05-architecture-state-navigation/demo/starter/mood_tracker ~/flutter-work/l05
cd ~/flutter-work/l05
flutter create --platforms=android,ios,web .
flutter pub get
flutter test
flutter run
```

!!! warning "Flutter 3.50.2 or later is required"
    The projects need Dart 3.14.2 or later (`sdk: ^3.14.2` in `pubspec.yaml`), which comes with Flutter 3.50.2 and later; with an older Flutter, `flutter pub get` fails. Run `flutter upgrade` first (see [Getting Ready](../../resources/GETTING_READY.md), Step 3).

Copy `demo/mid` and `demo/end` out the same way, each into its own folder (for example `~/flutter-work/l05-mid` and `~/flutter-work/l05-end`), and complete them with the same four commands.

To type the addresses used in this lecture, run in Chrome: `flutter run -d chrome`. To try the variation in Section 3 safely, also run `git init && git add -A && git commit -m "Checkpoint"` in your copy of `mid`, so that `git restore` can undo it.

---

## 1. Today's Target (5 min)

After Lab 4 the Mood Tracker has one screen: the form, the summary and the history, with the list of entries inside `HomeScreen`. Today the app grows to three screens that show the same entries:

| Address | Screen | What it shows |
|---|---|---|
| `/` | `HomeScreen` | The summary and the history, and a New entry button |
| `/new` | `NewEntryScreen` | The form |
| `/entries/:id` | `EntryDetailScreen` | One entry, found by its ID |

<div class="grid" markdown>
<figure markdown>
![The Mood Tracker history: a summary of 5 entries with an average score of 6.8, five cards newest first, the third one saying "No note", and a New entry button in the corner](images/end-history.png){ width="260" }
<figcaption>The history at <code>/</code>.</figcaption>
</figure>
<figure markdown>
![The detail screen titled Entry, with a back arrow, the score 9, the time Mon, 19 Oct 2026 · 17:05 and the note "Weekend hike with friends."](images/end-detail-sample-4.png){ width="260" }
<figcaption>One entry at <code>/#/entries/sample-4</code>.</figcaption>
</figure>
</div>

Add an entry with score 3 and the note "Rainy walk home": it appears first in the history, and the summary changes from 5 entries with an average of 6.8 to 6 entries with an average of 6.2. Open "Weekend hike with friends.": the address becomes `/#/entries/sample-4`. Then type `/#/entries/nope` into the address bar: the app shows a not-found view instead of an error.

??? question "Three screens show the same entries. What could make them disagree?"
    A screen that keeps its own copy of the list: when another screen adds an entry, that copy is out of date. Or a screen that is not told about a change. A common answer is "the router passes the data along", but in today's app the router passes only an address, and the address holds only an ID.

Today answers two questions: **who owns the entries**, so that every screen shows the same data, and **how a screen finds "its" entry**.

---

## 2. The Starting Model: Who Owns the List? (10 min)

The starter is the Lab 4 result. The list lives in `HomeScreen`'s `State`, and a new entry is inserted inside `setState`:

```dart
// lib/screens/home_screen.dart (lines 23–37), starter checkpoint
class _HomeScreenState extends State<HomeScreen> {
  late final List<MoodEntry> _entries;

  @override
  void initState() {
    super.initState();
    // Copy the list so that adding entries never changes the caller's list.
    _entries = List.of(widget.initialEntries);
  }

  void _addEntry(MoodEntry entry) {
    setState(() {
      _entries.insert(0, entry); // newest first
    });
  }
```

On one screen this is right: `HomeScreen` is the closest widget that contains both the summary and the history, so the list lives there (Lecture 4). `insert` changes the list in place, and `setState` rebuilds the screen whatever changed.

??? question "Move the history to a second screen. Where must the list live, and how does the second screen get it? (1 minute alone, then in pairs)"
    In one place that both screens can reach, above both of them, and each screen reads it from there. A copy for each screen, passed in through its constructor, stops being right as soon as one screen adds an entry: the other copy does not change.

Four ideas carry the rest of the lecture:

- **Local state** is needed by one widget only: the note being typed, the chosen score. It stays in that widget's `State`, as in Lecture 4.
- **Shared state** is needed by several screens: the list of entries. It moves out of the screens into one owner that every screen can reach.
- A **repository** is the class that stores entries and creates new ones, with their IDs and creation times. Today it keeps them in memory; in Lecture 6 it talks to the course backend instead, and the screens do not notice.
- A **stable ID** names one entry for its whole life. Screens and links need one as soon as they refer to entries. A position in the list does not work: a new entry at the top moves every other entry down by one.

---

## 3. One Shared List: From Starter to Mid (20 min)

### Step 1: stable IDs and a repository

Every entry gets an `id` that never changes:

```dart
// lib/models/mood_entry.dart (lines 13–15), mid checkpoint
  /// A stable identifier. It never changes, even when the note does, so a
  /// screen or a link can always find the same entry again.
  final String id;
```

The five sample entries in `lib/data/sample_entries.dart` get fixed IDs, from `sample-1` (the newest) to `sample-5`, so every run, every test and every link finds the same entry. `MoodEntry` also gets a `copyWith` that changes only the note; you use it in Lab 5.

The **repository** is the data boundary. The rest of the app talks to this interface, never to a particular storage:

```dart
// lib/data/mood_repository.dart (lines 3–18), mid checkpoint
/// Where mood entries are stored and how new ones are created.
///
/// The rest of the app talks to this interface, never to a particular
/// storage. Today [InMemoryMoodRepository] keeps entries in memory; in
/// Lecture 6 another class will talk to the course backend instead, and its
/// methods will return Futures.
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

`InMemoryMoodRepository` implements it with a private list:

```dart
// lib/data/in_memory_mood_repository.dart (lines 18–38), mid checkpoint
  @override
  List<MoodEntry> getAll() {
    // A fresh copy on every call, like a fresh response from a server.
    return List.of(_entries);
  }

  @override
  MoodEntry add({required int score, String? note}) {
    // Deterministic IDs (entry-1, entry-2, ...) keep tests and demos
    // predictable. They start again at entry-1 after every launch, so they
    // are for teaching only (see the note in sample_entries.dart).
    _createdCount++;
    final entry = MoodEntry(
      id: 'entry-$_createdCount',
      score: score,
      note: note,
      createdAt: DateTime.now(),
    );
    _entries.insert(0, entry); // newest first
    return entry;
  }
```

Changing `_entries` in place is fine here: the list is private, like a table inside a database, and nobody else holds it. `getAll` hands out copies.

Because the repository now creates the entry, the form no longer does. It reports the values it collected:

```dart
// lib/widgets/mood_entry_form.dart (lines 30–33), mid checkpoint
  /// Called with the chosen score and the note, which is `null` when the user
  /// wrote nothing. The form does not create the [MoodEntry]: the ID and the
  /// creation time are not the form's business.
  final void Function(int score, String? note) onSubmit;
```

```dart
// lib/widgets/mood_entry_form.dart (lines 51–59), mid checkpoint
  void _save() {
    final form = _formKey.currentState!;
    if (!form.validate()) return;
    form.save(); // runs each field's onSaved, which sets _score

    final note = _noteController.text.trim();
    widget.onSubmit(_score!, note.isEmpty ? null : note);
    form.reset(); // clears the score, the note and any error messages
  }
```

After this step the app looks and behaves exactly as before, and the tests still pass. That is the point: a boundary is not a feature. Nothing visible changes, but storing entries and creating IDs now happen in one place.

### Step 2: one notifier owns the list

A **provider** creates and holds one piece of state for the whole app. Riverpod providers are declared as top-level `final` variables:

```dart
// lib/state/mood_entries_notifier.dart (lines 8–32), mid checkpoint
/// The repository the app uses.
///
/// Tests replace it with their own repository through an override, so they
/// never depend on the sample data.
final moodRepositoryProvider = Provider<MoodRepository>(
  (ref) => InMemoryMoodRepository(sampleEntries),
);

/// The one list of entries that every screen shows, newest first.
///
/// Declared by hand, without code generation, so it is not disposed
/// automatically: the list lives as long as the app, even while no screen
/// shows it.
final moodEntriesProvider =
    NotifierProvider<MoodEntriesNotifier, List<MoodEntry>>(
      MoodEntriesNotifier.new,
    );

/// Owns the shared list of entries and the operations that change it.
class MoodEntriesNotifier extends Notifier<List<MoodEntry>> {
  @override
  List<MoodEntry> build() {
    // The first state comes from the repository.
    return ref.watch(moodRepositoryProvider).getAll();
  }
```

- `moodRepositoryProvider` is a plain `Provider`: it creates the repository once and gives the same one to everyone who asks. Tests replace it with a small repository of their own.
- `moodEntriesProvider` is a `NotifierProvider`. Its state is the list, and only its **notifier**, an instance of `MoodEntriesNotifier`, changes it, through methods such as `add`.
- `build()` returns the first state: the entries from the repository. After that, the notifier's `state` is the current list.

Both providers are declared by hand. Riverpod can also generate providers from annotations; this course does not use code generation.

### `ProviderScope` holds the state of every provider

```dart
// lib/main.dart (lines 6–10), mid checkpoint
void main() {
  // ProviderScope stores the state of every provider. It wraps the whole app
  // so that every screen reads the same providers.
  runApp(const ProviderScope(child: MoodTrackerApp()));
}
```

The providers are declared globally, but their state lives in the `ProviderScope`. A test that pumps a new `ProviderScope` therefore starts from fresh state, which is how every widget test starts from the sample entries.

### `ConsumerWidget`: `ref.watch` in `build`, `ref.read` in callbacks

`HomeScreen` owns no list any more, so it is no longer a `StatefulWidget`. A `ConsumerWidget` gets a `WidgetRef ref` in `build`, for talking to providers:

```dart
// lib/screens/home_screen.dart (lines 14–43), mid checkpoint
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // watch: rebuild this screen whenever the list changes.
    final entries = ref.watch(moodEntriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Mood Tracker')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                MoodEntryForm(
                  onSubmit: (score, note) {
                    // read: a callback needs the notifier once, at the moment
                    // of the tap; it must not subscribe to changes.
                    ref.read(moodEntriesProvider.notifier).add(score, note);
                  },
                ),
                const SizedBox(height: 16),
                MoodSummary(entries: entries),
                const SizedBox(height: 24),
                Text('History', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final entry in entries) MoodCard(entry: entry),
```

| | `ref.watch(...)` | `ref.read(...)` |
|---|---|---|
| **Where** | In `build` | In callbacks such as `onSubmit` or `onPressed` |
| **What it does** | Returns the value and **subscribes**: the widget rebuilds whenever the value changes | Returns the value **once**, without subscribing |
| **If misplaced** | In a callback there is no error, but the tap subscribes the widget outside `build`: an extra subscription that can trigger rebuilds nobody asked for, when the callback only needed the value once | In `build`, the screen is never told about changes and keeps showing the old list |

`moodEntriesProvider` gives you the state (the list); `moodEntriesProvider.notifier` gives you the notifier object, whose `add` you call.

### How `add` changes the list

??? question "Predict: suppose `add` ended with `state.insert(0, entry);` instead of assigning a new list. After Save, what does the history show? (1 minute, alone)"
    The old list. The form clears, but the history and the summary stay at 5 entries and 6.8. `state.insert` changes the existing list object and never calls the `state` setter, so Riverpod tells nobody. The entry is in that list (and in the repository), so a rebuild for any other reason suddenly shows it, which makes the bug confusing to track down.

The real `add` assigns a new list:

```dart
// lib/state/mood_entries_notifier.dart (lines 34–42), mid checkpoint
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

Why not `state.insert(0, entry); state = state;`? That does call the setter, but Riverpod 3 compares the old and the new state with `==` before it notifies anyone. Two Dart lists are `==` only when they are the same object, and a list changed in place is still the same object, so the notification is dropped. `[entry, ...state]` builds a **new** list, which is not `==` to the old one, so every watcher rebuilds.

The rule is **replace, don't mutate**. The starter got away with `_entries.insert(0, entry)` because `setState` rebuilds whatever you changed. A notifier needs a new value. Two tests in `mid` check both halves of the rule:

```dart
// test/mood_entries_notifier_test.dart (lines 38–54), mid checkpoint
  test('add replaces the list instead of changing it in place', () {
    final before = container.read(moodEntriesProvider);

    container.read(moodEntriesProvider.notifier).add(3, null);

    expect(container.read(moodEntriesProvider), isNot(same(before)));
    expect(before, hasLength(2)); // the old list is untouched
  });

  test('add notifies listeners exactly once', () {
    var notifications = 0;
    container.listen(moodEntriesProvider, (previous, next) => notifications++);

    container.read(moodEntriesProvider.notifier).add(3, null);

    expect(notifications, 1);
  });
```

!!! warning "Common mistake"
    "Riverpod watches what is inside the list." It does not: it compares the old state with the new state. If both are the same object, nothing happens. Flutter's own architecture recommendations make the same point from the other side: use immutable data, and create a new instance to reflect a change.

!!! tip "Try it in your copy of `mid`"
    Replace `state = [entry, ...state];` with `state.insert(0, entry);` and run `flutter analyze` and `flutter test`. The analyzer reports no issues, but four tests fail, including "add notifies listeners exactly once" and "a valid entry goes to the top and the form clears". Undo it with `git restore lib/state/mood_entries_notifier.dart`.


---

## 4. Draw the Architecture (10 min)

!!! question "Sketch: 4 minutes alone, then compare in pairs"
    Draw a box for each of `MoodEntryForm`, `HomeScreen`, `MoodEntriesNotifier`, `InMemoryMoodRepository` and `MoodEntry`, as they are in `mid`. Draw an arrow from A to B when A **depends on** B (imports or uses it). Then circle the state that stays inside the form.

Compare your sketch with this one:

```mermaid
flowchart TD
  H["HomeScreen<br/><i>lib/screens/</i>"] --> F["MoodEntryForm<br/><i>lib/widgets/</i><br/>local state: the score,<br/>the note text, the form key"]
  H -->|"watch in build,<br/>read in the callback"| N["MoodEntriesNotifier<br/><i>lib/state/</i><br/>shared state: the one list"]
  N --> R["InMemoryMoodRepository<br/>behind MoodRepository<br/><i>lib/data/</i><br/>stores entries, gives IDs"]
  N --> M["MoodEntry<br/><i>lib/models/</i>"]
  R --> M
  F --> M
  style F fill:#0E749026,stroke:#0E7490
```

Arrows point from a part to what it depends on, and they all point down. Data travels up them (the repository's entries become the notifier's list, which `HomeScreen` shows); calls travel down (Save becomes `add`, which becomes `repository.add`). Two things to check in your sketch:

- **No arrow from the repository to the notifier.** The repository knows nothing about state or screens. That is what lets Lecture 6 replace it without touching them.
- **The form is not a provider.** Its state stays in its own `State`, as below.

### What stays local to the form

```dart
// lib/widgets/mood_entry_form.dart (lines 39–42), mid checkpoint
class _MoodEntryFormState extends State<MoodEntryForm> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  int? _score;
```

Only the form needs the form key, the note being typed and the chosen score, and only until the user saves. In a provider they would become app-wide: any screen could see half-finished input, and a hand-declared provider would keep it after the user left the form. Only the saved values leave the form, through `onSubmit`.

`mid` records these decisions in its first `ARCHITECTURE.md`. Its "Where state lives" table:

| State | Owner | Why there |
|---|---|---|
| The list of entries the app shows | `MoodEntriesNotifier`, through `moodEntriesProvider` | Several widgets show it; soon several screens will |
| Stored entries, new IDs and creation times | `InMemoryMoodRepository`, through `moodRepositoryProvider` | The data boundary; the course backend takes its place in Lecture 6 |
| The chosen score, the note being typed, the form key | `MoodEntryForm`'s `State` | Only the form needs them until the user saves |

### `ARCHITECTURE.md` and `AGENTS.md`

`ARCHITECTURE.md` follows the template in [Section 7 ("Templates") of the Agentic SDLC guide](../../guides/agentic-sdlc/README.md#7-templates): purpose, layers and what each may depend on, data flow, rules, and what is not built yet. It adds what the template does not have: an App layer for `main.dart` and a "Where state lives" table (and, in `end`, a routes table). [Section 3 of the guide](../../guides/agentic-sdlc/README.md#knowledge) ("Project Knowledge") explains what the document is for. The folder names (`lib/state/`, `lib/data/` and so on) are this course's convention. Flutter and Riverpod do not require them.

`AGENTS.md` changes in the same step. The Lab 4 rules "The list of entries lives in `HomeScreen`" and "Do not add packages or edit `pubspec.yaml`" are replaced. Among the new conventions in `mid`:

- Shared and asynchronous state lives in Riverpod providers in `lib/state/`.
- State that only one widget needs (controllers, form key, selected score) stays in that widget's `State`.
- Provider state is replaced, never mutated in place: assign a new list, as in `state = [entry, ...state]`; never call `add`, `insert` or `remove` on `state`.
- `ref.watch` in `build`, `ref.read` in callbacks.

The allowed packages are now those already in `pubspec.yaml` (`material_ui`, `flutter_riverpod`, `go_router` and `intl`); any other package still needs your approval. A coding agent reads these rules on every task, so they protect the architecture even when you are not watching each line.

---

## 5. Three Screens, One List: From Mid to End (20 min)

### Routes: which screen belongs to which address

go_router maps addresses to screens. The whole map is one function:

```dart
// lib/router.dart (lines 12–38), end checkpoint
GoRouter createRouter({String initialLocation = '/'}) {
  return GoRouter(
    initialLocation: initialLocation,
    // Any address that matches no route, such as /entrys/sample-1.
    errorBuilder: (context, state) => const NotFoundScreen(),
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
        // Routes nested here open on top of the history. The back button
        // returns to the history even when the app starts at /entries/<id>.
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => const NewEntryScreen(),
          ),
          GoRoute(
            // :id is a path parameter: /entries/sample-4 gives 'sample-4'.
            path: 'entries/:id',
            builder: (context, state) =>
                EntryDetailScreen(entryId: state.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );
}
```

- Each `GoRoute` pairs a `path` with a `builder` that creates the screen.
- `new` and `entries/:id` are **nested** under `/`, so they open on top of the history. That also holds when the app starts straight at `/entries/sample-3`, through a **deep link** (an address that leads to one piece of content): the history is underneath, and the back arrow returns to it.
- `:id` is a **path parameter**. For `/entries/sample-4`, `state.pathParameters['id']` is `'sample-4'`. The address carries the ID and nothing else.
- `errorBuilder` handles every address that matches no route.

`ARCHITECTURE.md` in `end` records the routes:

| Path | Screen | What it shows |
|---|---|---|
| `/` | `HomeScreen` | The summary and the history; tapping an entry goes to `/entries/<id>`, the button goes to `/new` |
| `/new` | `NewEntryScreen` | The form; saving adds the entry and goes back to `/` |
| `/entries/:id` | `EntryDetailScreen` | The entry whose `id` is in the path, looked up in `moodEntriesProvider`; `NotFoundScreen` when no entry has that ID |
| any other path | `NotFoundScreen` | Through `errorBuilder` in `createRouter` |

The app switches to `MaterialApp.router` and receives its router from `main`:

```dart
// lib/main.dart (lines 7–28), end checkpoint
void main() {
  // ProviderScope stores the state of every provider. It wraps the whole app
  // so that every screen reads the same providers. The router is created
  // once here, not in build, so that a rebuild never resets navigation.
  runApp(ProviderScope(child: MoodTrackerApp(router: createRouter())));
}

class MoodTrackerApp extends StatelessWidget {
  const MoodTrackerApp({super.key, required this.router});

  /// Decides which screen to show for each address.
  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Mood Tracker',
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      routerConfig: router,
    );
  }
}
```

Because the router is a parameter, a test can create its own with `createRouter(initialLocation: '/entries/sample-3')` and start the app at any address, the way a deep link would.

!!! warning "Hot restart, not hot reload"
    A hot reload does not run `main` again, and `main` creates the router. After changing `main.dart` or `router.dart`, use a hot restart.

### Navigating by ID

```dart
// lib/screens/home_screen.dart (lines 23–27), end checkpoint
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/new'),
        icon: const Icon(Icons.add),
        label: const Text('New entry'),
      ),
```

```dart
// lib/screens/home_screen.dart (lines 41–47), end checkpoint
                for (final entry in entries)
                  MoodCard(
                    entry: entry,
                    // The address carries only the ID. The detail screen
                    // looks the entry up, so it always shows current data.
                    onTap: () => context.go('/entries/${entry.id}'),
                  ),
```

`MoodCard` does not know where a tap leads. It has an `onTap` callback, and the screen decides: widgets report events up, as in Lecture 4. `context.go` replaces the current stack of screens with the screens configured for the new address; for `/entries/sample-4` that is the history with the detail on top.

The form moves to its own screen, which reads the notifier in its callback and returns to the history:

```dart
// lib/screens/new_entry_screen.dart (lines 26–33), end checkpoint
                MoodEntryForm(
                  onSubmit: (score, note) {
                    // read: a callback needs the notifier once, at the moment
                    // of the tap; it must not subscribe to changes.
                    ref.read(moodEntriesProvider.notifier).add(score, note);
                    context.go('/');
                  },
                ),
```

### The detail looks the entry up

```dart
// lib/screens/entry_detail_screen.dart (lines 11–22), end checkpoint
class EntryDetailScreen extends ConsumerWidget {
  const EntryDetailScreen({super.key, required this.entryId});

  /// The ID from the address. It may belong to no entry at all.
  final String entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Look the entry up in the shared list on every build. A copy of the
    // entry handed over by the history would go stale after a change.
    final entry = findEntry(ref.watch(moodEntriesProvider), entryId);
    if (entry == null) return const NotFoundScreen();
```

```dart
// lib/models/mood_entry.dart (lines 35–42), end checkpoint
/// The entry in [entries] whose ID is [id], or `null` when there is none:
/// the link is wrong, or the entry was deleted.
MoodEntry? findEntry(List<MoodEntry> entries, String id) {
  for (final entry in entries) {
    if (entry.id == id) return entry;
  }
  return null;
}
```

The detail watches the same shared list as the history. If the entry changes while the detail is open (in Lab 5, its note will), the detail rebuilds with the new version.

### A defined answer for an unknown ID

There are two ways to reach a missing entry, and one view serves both:

- **An unknown ID on a known route**, such as `/entries/no-such-entry`: the route matches, `findEntry` returns `null`, and the detail shows `NotFoundScreen`. The history is underneath, so the back arrow works.
- **An unknown address**, such as `/no/such/page`: no route matches, and `errorBuilder` shows `NotFoundScreen`. This replaces the whole stack, so nothing is underneath. That is why the view has its own Back to history button.

<div class="grid" markdown>
<figure markdown>
![The New entry screen with a back arrow: "How are you feeling?", score chips from 1 to 10, a Note (optional) field with a 0/2000 counter, and a Save entry button](images/end-new-entry.png){ width="260" }
<figcaption>The form at <code>/#/new</code>.</figcaption>
</figure>
<figure markdown>
![The not-found screen with a back arrow: "There is no entry at this address.", "The link may be wrong, or the entry was deleted." and a Back to history button](images/end-not-found.png){ width="260" }
<figcaption><code>/#/entries/no-such-entry</code>: a defined answer, not an error.</figcaption>
</figure>
</div>

### Review an agent's fix (about 6 min)

Here the agent reviews code, and you review the agent. The project is a copy of `mid` in which one statement was changed: `add` inserts in place, the version you predicted in Section 3.

```dart
// lib/state/mood_entries_notifier.dart (a version to review)
  /// Stores a new entry and puts it at the top of the list.
  void add(int score, String? note) {
    final repository = ref.read(moodRepositoryProvider);
    final entry = repository.add(score: score, note: note);
    state.insert(0, entry); // newest first
  }
```

**Before the agent runs** (1 minute, no AI), write down the intended behaviour and one check that would show it. Then compare with the example.

??? note "An example answer"
    After Save, the new entry is the first card and the summary counts it. Check: adding a score of 3 changes the summary from 5 / 6.8 to 6 / 6.2, or the widget test "a valid entry goes to the top and the form clears" passes.

**The task**, given to GitHub Copilot (agent mode) or Mistral Vibe with the project open, so that the agent reads `AGENTS.md`:

```text
Read AGENTS.md and ARCHITECTURE.md first. Review the shared-state refactor
for duplicated entry collections, in-place mutation of provider state, and
incorrect provider lifetime. Preserve current form behavior and route
identity. Suggest only the smallest corrections and check add behavior. Do
not introduce async code, a use-case layer, or another state-management
library.
```

If there is no live model or no time, the instructor shows a review written in advance and says so. Review it exactly as you would review a live one: every proposal is a claim to check. Answer these questions about it:

1. Which files did it change, or propose to change?
2. Did the scope grow?
3. Does its explanation match the code?
4. What does it say about duplicated entry collections?
5. What does it say about provider lifetime?
6. What evidence would make you accept the change?

??? question "What a good review concludes"
    1. One file, one statement: `add` must assign a new list. Changes to the form, `HomeScreen`, the repository, the tests or `pubspec.yaml` widen the scope.
    2. Reject an `AsyncNotifier` (a notifier whose state is loaded asynchronously, from Lecture 6), a use-case or service layer, a new package, `StateNotifier` (Riverpod's older notifier class, now in its legacy API) or code generation. None of them is needed, and the task or `AGENTS.md` rules most of them out.
    3. The explanation must name the cause: `state.insert` changes the list in place and never calls the setter, and even `state = state` would be filtered out by Riverpod 3's `==` check. A "fix" written as `state.insert(0, entry); state = state;` keeps the bug.
    4. There is no duplicate in the UI: `HomeScreen` watches the provider. The repository's private list is the store behind the boundary (the backend from Lecture 6), not a second copy of UI state. A review that calls it a duplicate should explain why.
    5. Both providers are declared by hand without `isAutoDispose: true`, so they live as long as the app. Nothing to fix. "Route identity" has nothing to act on either: `mid` has no routes yet. A good review says so instead of inventing some.
    6. The agent's own `flutter test` run: before the fix 20 passed and 4 failed, after it all 24 pass; `flutter analyze` stays clean. Then run the app and add an entry. A claim that tests pass, without the output, is not evidence.


### Evidence: what the tests in `end` check

`end` adds `test/navigation_test.dart`, eight tests that read like the behaviour you saw in Section 1: "tapping an entry opens its detail by ID", "back from a detail returns to the unchanged history", "an unknown entry ID shows the not-found view", "an unknown address shows the not-found view", "a link straight to a detail has the history underneath", "a new entry gets an ID that opens its detail", and two about Riverpod's behaviour.

**A covered screen pauses, then catches up.** Riverpod 3 pauses the listeners of widgets that are not visible. It uses Flutter's `TickerMode` to decide: a flag that is off for a route covered by another route, so that the covered route's animations stop. While the detail covers the history, the history is not visible, so it stops rebuilding. When it is visible again, it must show the latest list:

```dart
// test/navigation_test.dart (lines 98–118), end checkpoint
  testWidgets('the history shows the latest list when it is visible again', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(cardWithText('Weekend hike with friends.'));
    await tester.pumpAndSettle();

    // While the detail route covers the history, Riverpod pauses the
    // history's listener. Change the shared list now, from outside any
    // screen.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(EntryDetailScreen)),
    );
    container.read(moodEntriesProvider.notifier).add(2, 'Added while away');
    await tester.pumpAndSettle();

    await tapBack(tester);

    expect(find.byType(MoodCard), findsNWidgets(sampleEntries.length + 1));
    expect(cardWithText('Added while away'), findsOneWidget);
  });
```

**The entries outlive the screens.** Without code generation, automatic disposal is opt-in: a provider is disposed when nobody uses it any more only if it is declared with `isAutoDispose: true` (or with `NotifierProvider.autoDispose`). Neither of today's providers is, so both live as long as the `ProviderScope`, even while no screen shows the list. This test checks the outcome the user cares about: an entry added while no screen shows the list is still there afterwards.

```dart
// test/navigation_test.dart (lines 120–138), end checkpoint
  testWidgets('entries survive while no screen shows them', (tester) async {
    final router = await pumpApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    container.read(moodEntriesProvider.notifier).add(2, 'Still here');
    await tester.pumpAndSettle();

    // The not-found page replaces the whole stack, so nothing on screen
    // watches the entries now. The provider is not disposed automatically,
    // so the list must still be there afterwards.
    router.go('/no/such/page');
    await tester.pumpAndSettle();
    expect(find.byType(MoodCard), findsNothing);

    await tester.tap(find.text('Back to history'));
    await tester.pumpAndSettle();
    expect(cardWithText('Still here'), findsOneWidget);
  });
```

The test does not prove that the notifier itself stayed alive. If only `moodEntriesProvider` were auto-disposed, it would be created again when the history returns, its `build` would reload the list from the repository, which still holds the entry, and the test would still pass. What it guards is that the entries survive, wherever they are kept.

!!! note "One more Riverpod 3 behaviour, for Lecture 6"
    A provider whose creation fails with an exception is retried automatically: by default up to 10 times, with a delay that starts at 200 ms and doubles up to 6.4 s. The default does not retry an `Error` (a programming mistake, such as a failed `assert`) or a `ProviderException` (an error passed on from another provider, which is not the source of the problem). Today's providers read from memory and do not fail, so this never happens here. It matters as soon as the entries come over the network.

---

## 6. Unknown IDs, New IDs and Stale Copies (15 min)

You have seen some of these results already. Here the question is *why*: for each one, find the lines of code that decide it, alone first, without scrolling back, then compare in pairs. In Chrome, the address continues after a `#`, as in `http://localhost:<port>/#/entries/sample-4`: Flutter web apps use this hash style of address by default.

??? question "1. `/#/entries/no-such-entry` shows the not-found view with a back arrow. Which lines decide that? Would `/#/no-such-page` look the same?"
    The route `entries/:id` matches, so `EntryDetailScreen` is built with `entryId` `'no-such-entry'`. `findEntry` finds no entry with that ID and returns `null`, and `if (entry == null) return const NotFoundScreen();` decides the view. The back arrow is there because `entries/:id` is nested under `/` in `createRouter`, so the history is underneath.

    `/#/no-such-page` matches no route at all, so `errorBuilder` in `createRouter` shows `NotFoundScreen`. The view is the same, but nothing is underneath it: only its Back to history button leads home.

??? question "2. Add an entry and tap it: the address is `/#/entries/entry-1`. Which lines decide the ID, and which line puts it into the address? What address will a second new entry get?"
    In `InMemoryMoodRepository.add`, `_createdCount++` and `id: 'entry-$_createdCount'` decide the ID; the form and the notifier never choose one. In `HomeScreen`, `onTap: () => context.go('/entries/${entry.id}')` puts it into the address. A second new entry gets `entry-2`.

??? question "3. Reason from the code before you try it: after a hot restart, what would `/#/entries/entry-1` show, and which lines decide it?"
    A hot restart runs `main` again, so `moodRepositoryProvider` creates a new `InMemoryMoodRepository(sampleEntries)`, with only the five samples and with `_createdCount` back at 0. No entry has the ID `entry-1`, so `findEntry` returns `null` and the detail should show the not-found view. Worse: the next entry you add would get `entry-1` again, so an old link would open a different entry. That is why IDs come from the server in Lecture 6 and from a generator that cannot repeat in Lecture 7.

    This answer is reasoned from the code; the course authors have not run a hot restart in a browser. Try it and check.

??? question "4. Suppose the history passed the whole `MoodEntry` to the detail screen instead of its ID. Which later change would make the detail show stale data?"
    Any change to that entry, such as editing its note (today's lab) or deleting it. The detail would keep showing the object it was handed. `MoodEntry` is immutable: a change does not update the old object, it puts a new one into the shared list, and the detail would never look there. With only the ID, the detail looks the entry up in the shared list on every build and always shows the current version.

    The ID also makes deep links possible: a link from outside the app can carry text, not an object.

A common misconception is that "the object updates itself". It cannot: every field of `MoodEntry` is `final`.

---

## 7. Recap and Comprehension Check (10 min)

Answer on paper first, without AI; the documentation and the code are allowed. Then open the suggested answer.

??? question "1. Which object owns the list of entries that the screens show, and which object stores entries and gives them IDs? Name the class and the folder."
    `MoodEntriesNotifier`, through `moodEntriesProvider`, in `lib/state/`, owns the list. `InMemoryMoodRepository`, behind the `MoodRepository` interface, in `lib/data/`, stores the entries and gives them their IDs and creation times.

??? question "2. `HomeScreen.build` uses `ref.watch(moodEntriesProvider)`, and the save callback in `NewEntryScreen` uses `ref.read(moodEntriesProvider.notifier)`. Why each, and what goes wrong if you swap them?"
    `watch` subscribes, so the history rebuilds whenever the list changes. The callback needs the notifier once, at the moment of the tap, to call `add`. With `read` in `build`, the screen is never told about changes and shows a stale list. `watch` belongs in `build`, not in a callback.

??? question "3. The detail route receives only the entry's ID. Give one situation in which receiving the whole `MoodEntry` would show wrong data."
    After the entry's note is edited, or after the entry is deleted: the detail would still show the old object it was given, while the shared list holds the new version or no entry at all.

### Next

- **Lab 5 (straight after this lecture):** add an **Edit note** action to the detail screen. The notifier gets a method that replaces one entry with an edited copy (`copyWith`) through the repository, the edited note must reuse the Lab 4 validation, and the history and the detail must show the same note. You start from a prepared copy of `end`. Details: [Lab 5](../../labs/lab-05-shared-state-navigation/README.md).
- **Lecture 6: asynchronous programming, HTTP and APIs.** The repository's methods return Futures, the notifier becomes an `AsyncNotifier`, and the entries come from the course backend. The layers you drew today stay the same.

---

## Other Architectures You Will Meet

Today's structure is one step on a scale. From simple to advanced:

| Architecture | In one line | In this course |
|---|---|---|
| Local state lifted up | The closest common parent widget owns the data, passes it down and receives events through callbacks | Lab 4 (today's starter) |
| Shared state, repository and router | One notifier owns the shared data, a repository hides the storage, routes carry IDs | Today |
| UI layer and data layer | Views and view models above, repositories and services below: the split that Flutter's architecture guide recommends | Lecture 6 moves towards it, with an API client behind the repository |
| Offline-first | The app reads and writes a local database first, and sends queued changes to the server when it can | Lecture 7 |
| Clean Architecture | Adds a domain layer of use-cases between the UI and the data | Orientation only; Flutter's guide calls the domain layer optional |
| Feature-first modules | Folders by feature instead of by layer; Flutter's case study combines both (the UI by feature, the data by type) | Orientation only |

`MoodEntriesNotifier` plays the role that other sources give to a view model, a Bloc or Cubit (classes from the flutter_bloc package), or a `ChangeNotifier` (Flutter's own simple class for this): it holds state for the UI, offers the operations that change it, and tells listeners when it changes.

---

## Team Project: Sprint 2

Sprint 2 builds your team's first slice of **your own product** (not the Mood Tracker): its core screens, navigation and basic state management. Build it the way the Mood Tracker is built today:

- Keep the slice's shared data in Riverpod providers in `lib/state/`, behind a repository in `lib/data/`. Later, the same repository can hide the course backend, Firebase or Supabase.
- Route between the slice's screens with go_router, with stable IDs in the paths and a not-found view.
- Keep form input local to its screen.
- Update your repository's `AGENTS.md` (allowed packages, state rules) and `ARCHITECTURE.md` (layers, routes) in the same pull request as the code, using the templates in Section 7 of the [Agentic SDLC guide](../../guides/agentic-sdlc/README.md).

---

## Quick Quiz

<quiz>
A notifier's `add` method ends with `state.insert(0, entry);` and never assigns `state`. After Save, what does a screen that watches the provider show?

- [ ] The new entry, because Riverpod compares the contents of the lists
- [ ] Nothing, because changing `state` in place throws an error
- [x] The old list, because the `state` setter is never called
- [ ] The new entry, as soon as the callback has finished running
</quiz>

<quiz>
A to-do app declares `tasksProvider` with a `NotifierProvider`, and its notifier has a method `complete(String id)`. Which line belongs in the Done button's `onPressed`?

- [x] `ref.read(tasksProvider.notifier).complete(task.id);`
- [ ] `ref.watch(tasksProvider.notifier).complete(task.id);`
- [ ] `ref.read(tasksProvider).remove(task);`
- [ ] `ref.watch(tasksProvider).remove(task);`
</quiz>

<quiz>
A recipe app passes the whole `Recipe` object to its detail screen instead of the recipe's ID. `Recipe` is immutable, like `MoodEntry`. The user edits the recipe's title on another screen, then returns to the detail. What does the detail show?

- [ ] The new title, because the object updates itself after the edit
- [x] The old title, because the detail still holds the object it was handed
- [ ] The not-found view, because the old object no longer exists
- [ ] The new title, because go_router rebuilds the detail with fresh data
</quiz>

<quiz>
`moodEntriesProvider` is declared by hand with `NotifierProvider`, without `isAutoDispose: true`. The user opens an unknown address, so for a while no screen watches the list. What happens to the list?

- [ ] It is disposed at once, because nothing watches it any more
- [ ] It is kept only while the history is still underneath
- [ ] It is reset to the sample entries when the history returns
- [x] It is kept: hand-declared providers are not disposed automatically
</quiz>

<quiz>
Which of these belongs in the form's own `State` rather than in a provider?

- [x] The note the user is typing, before Save
- [ ] The list of entries that the history shows
- [ ] The repository that stores the entries
- [ ] The ID of the entry that the detail shows
</quiz>

<quiz>
Your team's app has a route `/recipes/:id`. A user opens a saved link to a recipe that has since been deleted. What should the app do?

- [ ] Show the recipe screen with empty fields
- [ ] Open the first recipe in the list instead
- [x] Show a not-found view with a way back to the list
- [ ] Throw an exception, so that the crash reaches the team
</quiz>

---

## Further Reading

- [Agentic SDLC: From Idea to Merge](../../guides/agentic-sdlc/README.md): Section 3 explains what `ARCHITECTURE.md` is for; Section 7 has the templates for your team's `AGENTS.md`, `ARCHITECTURE.md` and pull requests.
- [Flutter: Guide to app architecture](https://docs.flutter.dev/app-architecture/guide): the layered architecture that the next lectures move towards.

## Code and Verification

The code on this page is quoted from the `demo/starter`, `demo/mid` and `demo/end` projects; each excerpt names its file and lines. The version of `add` that inserts in place (Sections 3 and 5) is not in any of them.

Checked with **Flutter 3.50.3 / Dart 3.14.3**, with flutter_riverpod 3.5.0 and go_router 18.2.0. In all three projects `dart format` changes nothing and `flutter analyze` reports no issues. The tests pass: 14 in `starter`, 24 in `mid` and 35 in `end`. A copy of `mid` whose `add` inserts in place also passes `flutter analyze`, but 4 of its 24 tests fail; adding `state = state;` after the insert gives the same result. A throwaway test confirmed that the covered history really pauses: an entry added while the detail was open did not appear in the covered history (5 cards), and it appeared one frame after going back (6 cards). In the in-place copy, a test that triggers the rebuild a hot reload uses made the hidden entry appear; this was not checked with a real hot reload.

`end` was built for the web with `flutter build web`. The four screenshots are static captures of that build in headless Chrome at 800 × 900, without taps or typing; those behaviours are checked by the widget tests. **Not run:** `flutter run` on any device; an Android emulator, an iOS simulator or a physical phone; a hot reload or hot restart in a browser, so the restart prediction in Section 6 is reasoned, not observed; a live coding-agent run of the review in Section 5.

## Sources

Official documentation. Flutter and Riverpod change often, so re-check before relying on details.

- Flutter: [Guide to app architecture](https://docs.flutter.dev/app-architecture/guide), [Architecture recommendations and resources](https://docs.flutter.dev/app-architecture/recommendations), [Common architecture concepts](https://docs.flutter.dev/app-architecture/concepts), [Architecture case study: package structure](https://docs.flutter.dev/app-architecture/case-study#package-structure), [Offline-first support](https://docs.flutter.dev/app-architecture/design-patterns/offline-first)
- Flutter: [Navigation and routing](https://docs.flutter.dev/ui/navigation), [Configuring the URL strategy on the web](https://docs.flutter.dev/ui/navigation/url-strategies)
- Riverpod: [Getting started](https://riverpod.dev/docs/introduction/getting_started), [Providers](https://riverpod.dev/docs/concepts2/providers), [Refs](https://riverpod.dev/docs/concepts2/refs), [What's new in Riverpod 3.0](https://riverpod.dev/docs/whats_new) (equality filtering, pausing, automatic retry), [Automatic disposal](https://riverpod.dev/docs/concepts2/auto_dispose), [Automatic retry](https://riverpod.dev/docs/concepts2/retry), [Testing your providers](https://riverpod.dev/docs/how_to/testing)
- Packages: [flutter_riverpod](https://pub.dev/packages/flutter_riverpod) and [go_router](https://pub.dev/packages/go_router) on pub.dev; go_router topics [Configuration](https://pub.dev/documentation/go_router/latest/topics/Configuration-topic.html), [Navigation](https://pub.dev/documentation/go_router/latest/topics/Navigation-topic.html) and [Error handling](https://pub.dev/documentation/go_router/latest/topics/Error%20handling-topic.html)
