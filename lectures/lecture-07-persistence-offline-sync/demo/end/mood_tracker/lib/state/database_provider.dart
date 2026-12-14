import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';

/// The database on this device.
///
/// It must be open before the first screen asks for entries, and opening is
/// asynchronous, so `main` opens it and puts it into the ProviderScope:
/// `localDatabaseProvider.overrideWithValue(database)`. Tests do the same
/// with a test database.
final localDatabaseProvider = Provider<LocalDatabase>(
  (ref) => throw UnimplementedError(
    'Open the database in main() and override localDatabaseProvider',
  ),
);
