import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Shown for an entry ID that does not exist and for an unknown address.
///
/// A link can be mistyped or point to an entry that was deleted, so the app
/// needs a defined answer instead of an error or an empty screen.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Not found')),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'There is no entry at this address.',
                  style: textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'The link may be wrong, or the entry was deleted.',
                  style: textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => context.go('/'),
                  child: const Text('Back to history'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
