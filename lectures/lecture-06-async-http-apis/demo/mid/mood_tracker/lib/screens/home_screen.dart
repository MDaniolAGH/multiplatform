import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exceptions.dart';
import '../state/mood_entries_notifier.dart';
import '../widgets/mood_card.dart';
import '../widgets/mood_summary.dart';

/// The history: a summary and every entry, newest first.
///
/// Tapping an entry opens its detail screen; the button opens the form for a
/// new entry. The entries come from the server, so the history first shows
/// that it is loading.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // watch: rebuild this screen whenever the state changes. The state is an
    // AsyncValue: loading, data or an error. Watching does not start a new
    // request; the provider fetched once, in its own build.
    final entries = ref.watch(moodEntriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Mood Tracker')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/new'),
        icon: const Icon(Icons.add),
        label: const Text('New entry'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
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
          ),
        ),
      ),
    );
  }
}
