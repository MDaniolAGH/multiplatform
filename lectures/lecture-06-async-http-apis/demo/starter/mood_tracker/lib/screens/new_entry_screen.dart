import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../state/mood_entries_notifier.dart';
import '../widgets/mood_entry_form.dart';

/// The form for a new entry, on its own screen.
///
/// The form keeps what the user is typing to itself. Only a saved entry
/// reaches the shared list, and then the app returns to the history.
class NewEntryScreen extends ConsumerWidget {
  const NewEntryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('New entry')),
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
                    context.go('/');
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
