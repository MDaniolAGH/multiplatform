import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exceptions.dart';
import '../state/mood_entries_notifier.dart';
import '../widgets/mood_entry_form.dart';

/// The form for a new entry, on its own screen.
///
/// The form keeps what the user is typing to itself. Only a saved entry
/// reaches the shared list, and then the app returns to the history. If
/// saving fails, the user stays here with the input unchanged.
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
                      // read: a callback needs the notifier once, at the
                      // moment of the tap; it must not subscribe to changes.
                      await ref
                          .read(moodEntriesProvider.notifier)
                          .add(score, note);
                    } on UnauthorizedException {
                      // The session has ended; the router is already
                      // showing the login screen with its own message.
                      return false;
                    } on Exception catch (error) {
                      // Not saved. Say why and keep the input; the user
                      // decides whether to save again. The app never sends
                      // a failed write again by itself.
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
