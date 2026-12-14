import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/mood_entries_notifier.dart';
import '../widgets/mood_card.dart';
import '../widgets/mood_entry_form.dart';
import '../widgets/mood_summary.dart';

/// The home screen: a form for a new entry, a summary and the history.
///
/// The screen no longer owns the list of entries. It watches the shared list
/// in [moodEntriesProvider] and asks its notifier to add new entries; the
/// summary and the history both rebuild from that one list.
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
