import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/mood_entry.dart';
import 'mood_score_selector.dart';

/// Returns an error message, or `null` when [score] is valid.
String? validateScore(int? score) =>
    score == null ? 'Choose a score from 1 to 10' : null;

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

/// A form for recording a new mood entry.
///
/// The form owns what the user is typing (ephemeral state). When the user
/// saves a valid entry, the form passes the new [MoodEntry] to [onSubmit] and
/// clears itself. The parent decides what to do with the entry.
class MoodEntryForm extends StatefulWidget {
  const MoodEntryForm({super.key, required this.onSubmit});

  final ValueChanged<MoodEntry> onSubmit;

  @override
  State<MoodEntryForm> createState() => _MoodEntryFormState();
}

class _MoodEntryFormState extends State<MoodEntryForm> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  int? _score;

  @override
  void dispose() {
    // A controller holds resources; release them when the form goes away.
    _noteController.dispose();
    super.dispose();
  }

  void _save() {
    final form = _formKey.currentState!;
    if (!form.validate()) return;
    form.save(); // runs each field's onSaved, which sets _score

    final note = _noteController.text.trim();
    widget.onSubmit(
      MoodEntry(
        score: _score!,
        note: note.isEmpty ? null : note,
        createdAt: DateTime.now(),
      ),
    );
    form.reset(); // clears the score, the note and any error messages
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('How are you feeling?', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              // FormField lets a custom widget take part in the form's
              // validation, saving and reset, just like a TextFormField.
              FormField<int>(
                validator: validateScore,
                onSaved: (value) => _score = value,
                builder: (field) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MoodScoreSelector(
                      selectedScore: field.value,
                      onChanged: field.didChange,
                    ),
                    if (field.hasError)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          field.errorText!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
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
              const SizedBox(height: 8),
              FilledButton(onPressed: _save, child: const Text('Save entry')),
            ],
          ),
        ),
      ),
    );
  }
}
