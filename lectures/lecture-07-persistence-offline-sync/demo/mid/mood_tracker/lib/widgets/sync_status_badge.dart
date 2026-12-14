import 'package:material_ui/material_ui.dart';

import '../models/sync_status.dart';

/// The words the app uses for each [SyncStatus].
String syncStatusLabel(SyncStatus status) => switch (status) {
  SyncStatus.localOnly => 'On this device only',
  SyncStatus.pending => 'Waiting to sync',
  SyncStatus.syncing => 'Syncing…',
  SyncStatus.synced => 'Synced',
  SyncStatus.failed => 'Sync failed',
  SyncStatus.conflict => 'Needs review',
};

/// Shows where an entry stands between this device and the server: an icon
/// and a short label, read from the entry's sync metadata.
///
/// "Saved on this device" and "synced" are different facts: a saved entry
/// is safe on the phone, but only an acknowledgement from the server makes
/// it synced.
class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge({super.key, required this.status});

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final needsAttention =
        status == SyncStatus.failed || status == SyncStatus.conflict;
    final color = needsAttention
        ? theme.colorScheme.error
        : theme.colorScheme.onSurfaceVariant;
    final icon = switch (status) {
      SyncStatus.localOnly => Icons.smartphone,
      SyncStatus.pending => Icons.schedule,
      SyncStatus.syncing => Icons.sync,
      SyncStatus.synced => Icons.cloud_done_outlined,
      SyncStatus.failed => Icons.error_outline,
      SyncStatus.conflict => Icons.warning_amber,
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The label says it; the icon is decoration for screen readers.
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        // Flexible: on a narrow phone the label wraps instead of overflowing.
        Flexible(
          child: Text(
            syncStatusLabel(status),
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
