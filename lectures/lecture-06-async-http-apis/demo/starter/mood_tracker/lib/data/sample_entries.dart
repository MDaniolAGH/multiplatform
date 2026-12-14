import '../models/mood_entry.dart';

/// Hardcoded synthetic entries, newest first.
///
/// This is invented data, not real user data. The second entry has a long
/// note on purpose: it shows what happens to a layout on a narrow screen.
///
/// Each entry has a fixed ID written here, so every run, every test and every
/// link such as /entries/sample-4 finds the same entry. Fixed IDs are fine
/// for teaching fixtures only: real entries get their IDs from the server
/// (Lecture 6) or from a generator that cannot repeat (Lecture 7).
final List<MoodEntry> sampleEntries = [
  MoodEntry(
    id: 'sample-1',
    score: 8,
    note: 'Finished the Dart lab early and went for a run.',
    createdAt: DateTime(2026, 10, 23, 19, 45),
  ),
  MoodEntry(
    id: 'sample-2',
    score: 4,
    note:
        'Tired after a long day: two lectures, a group project meeting, '
        'a lab that ran late and a tram that never seemed to arrive.',
    createdAt: DateTime(2026, 10, 22, 21, 10),
  ),
  MoodEntry(
    id: 'sample-3',
    score: 6,
    createdAt: DateTime(2026, 10, 21, 18, 30),
  ),
  MoodEntry(
    id: 'sample-4',
    score: 9,
    note: 'Weekend hike with friends.',
    createdAt: DateTime(2026, 10, 19, 17, 5),
  ),
  MoodEntry(
    id: 'sample-5',
    score: 7,
    note: 'Productive morning in the library.',
    createdAt: DateTime(2026, 10, 18, 11, 20),
  ),
];
