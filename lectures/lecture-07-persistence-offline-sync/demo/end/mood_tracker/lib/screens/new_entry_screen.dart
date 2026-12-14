import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exceptions.dart';
import '../state/mood_entries_notifier.dart';
import '../state/session_notifier.dart';
import '../widgets/mood_entry_form.dart';

/// The form for a new entry, on its own screen.
///
/// Saving stores the entry on this device: it works offline and signed out.
/// Only a saved entry reaches the list, and then the app returns to the
/// history. If saving fails, the user stays here with the input unchanged.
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
                  onSubmit: (score, note) async {
                    try {
                      // read: a callback needs the values once, at the
                      // moment of the tap; it must not subscribe to changes.
                      final userId = ref.read(signedInUserIdProvider);
                      await ref
                          .read(moodEntriesProvider(userId).notifier)
                          .add(score, note);
                    } on Exception catch (error) {
                      // Not saved. Say why and keep the input.
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(describeFailure(error))),
                        );
                      }
                      return false;
                    }
                    if (context.mounted) context.go('/');
                    return true;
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
