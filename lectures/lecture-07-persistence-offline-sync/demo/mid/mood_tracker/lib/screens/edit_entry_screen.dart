import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exceptions.dart';
import '../models/local_entry.dart';
import '../state/mood_entries_notifier.dart';
import '../state/session_notifier.dart';
import '../widgets/load_error_view.dart';
import '../widgets/mood_entry_form.dart';
import 'not_found_screen.dart';

/// PREPARED for Lecture 7: changes the score and the note of an existing
/// entry (address `/entries/<id>/edit`, from the Edit button of the detail
/// screen).
///
/// The same form as for a new entry, filled with the entry's current values.
/// Saving keeps the entry's ID and creation time and gives its content a new
/// generation.
class EditEntryScreen extends ConsumerWidget {
  const EditEntryScreen({super.key, required this.entryId});

  final String entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entryState = ref.watch(moodEntryProvider(entryId));

    return switch (entryState) {
      AsyncData(value: null) => const NotFoundScreen(),
      AsyncData(value: final local?)
          when !canEdit(local, ref.watch(signedInUserIdProvider)) =>
        Scaffold(
          appBar: AppBar(title: const Text('Edit entry')),
          body: const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'This entry belongs to an account. Sign in to change it.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      AsyncData(value: final local?) => Scaffold(
        appBar: AppBar(title: const Text('Edit entry')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  MoodEntryForm(
                    initialScore: local.entry.score,
                    initialNote: local.entry.note,
                    submitLabel: 'Save changes',
                    onSubmit: (score, note) async {
                      try {
                        final userId = ref.read(signedInUserIdProvider);
                        await ref
                            .read(moodEntriesProvider(userId).notifier)
                            .edit(entryId, score, note);
                      } on Exception catch (error) {
                        // Not saved: say why and keep the input.
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(describeFailure(error))),
                          );
                        }
                        return false;
                      }
                      if (context.mounted) context.go('/entries/$entryId');
                      return true;
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(title: const Text('Edit entry')),
        body: Center(
          child: LoadErrorView(
            error: error,
            onRetry: () => ref.invalidate(
              moodEntriesProvider(ref.read(signedInUserIdProvider)),
              asReload: true,
            ),
          ),
        ),
      ),
      AsyncLoading() => Scaffold(
        appBar: AppBar(title: const Text('Edit entry')),
        body: const LoadingView(),
      ),
    };
  }
}
