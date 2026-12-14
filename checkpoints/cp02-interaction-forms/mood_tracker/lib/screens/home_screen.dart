import 'package:material_ui/material_ui.dart';

import '../models/mood_entry.dart';
import '../widgets/mood_card.dart';
import '../widgets/mood_entry_form.dart';
import '../widgets/mood_summary.dart';

/// The home screen: a form for a new entry, a summary and the history.
///
/// The screen owns the list of entries. The form reports each new entry
/// through a callback, the screen adds it with setState, and the summary and
/// the history both rebuild from the same list.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.initialEntries});

  /// The entries shown when the screen first opens.
  final List<MoodEntry> initialEntries;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mood Tracker')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                MoodEntryForm(onSubmit: _addEntry),
                const SizedBox(height: 16),
                MoodSummary(entries: _entries),
                const SizedBox(height: 24),
                Text('History', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final entry in _entries) MoodCard(entry: entry),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
