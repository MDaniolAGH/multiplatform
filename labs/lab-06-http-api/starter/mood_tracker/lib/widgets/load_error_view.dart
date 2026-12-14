import 'package:material_ui/material_ui.dart';

import '../models/api_exceptions.dart';

/// What a screen shows when loading failed: why, and a Try again button.
///
/// A failure is never shown as an empty list: "you have no entries" and
/// "the entries could not be loaded" are different answers.
class LoadErrorView extends StatelessWidget {
  const LoadErrorView({super.key, required this.error, required this.onRetry});

  final Object error;

  /// Starts loading again. Only the user decides to try again here.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_off,
            size: 48,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 16),
          Text(describeFailure(error), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

/// What a screen shows while loading. While Riverpod waits to retry after a
/// failure that may pass by itself, it says so.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.retrying = false});

  final bool retrying;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        if (retrying) ...[
          const SizedBox(height: 16),
          const Text('Loading failed. Trying again…'),
        ],
      ],
    );
  }
}
