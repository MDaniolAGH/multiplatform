import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/local_database.dart';
import 'package:mood_tracker/state/api_client_provider.dart';
import 'package:mood_tracker/state/database_provider.dart';
import 'package:mood_tracker/state/mood_entries_notifier.dart';

import 'test_database.dart';

void main() {
  late LocalDatabase database;
  late FakeMoodServer server;
  late ProviderContainer container;
  const demoUser = FakeMoodServer.demoUserId;

  setUp(() async {
    database = await openTestDatabase(fixtures: true);
    server = FakeMoodServer();
    // ProviderContainer.test disposes the container when the test ends.
    container = ProviderContainer.test(
      overrides: [
        localDatabaseProvider.overrideWithValue(database),
        httpClientProvider.overrideWithValue(server.client),
      ],
    );
    // A listener keeps the auto-disposed list alive, as a screen would.
    container.listen(moodEntriesProvider(demoUser), (previous, next) {});
  });

  Future<List<String?>> notesInState() async {
    final entries = await container.read(moodEntriesProvider(demoUser).future);
    return [for (final local in entries) local.entry.note];
  }

  test('build reads the entries from the database, not the server', () async {
    expect(
      container.read(moodEntriesProvider(demoUser)),
      isA<AsyncLoading<Object?>>(),
    );

    expect(await notesInState(), hasLength(6));
    expect(server.requests, isEmpty);
  });

  test('add saves on the device and puts the new entry first', () async {
    await notesInState();

    await container
        .read(moodEntriesProvider(demoUser).notifier)
        .add(3, 'Rainy walk home');

    final entries = container.read(moodEntriesProvider(demoUser)).value!;
    expect(entries, hasLength(7));
    expect(entries.first.entry.note, 'Rainy walk home');
    expect(entries.first.ownerUserId, demoUser);
    expect(server.requests, isEmpty);
  });

  test('add replaces the list instead of changing it in place', () async {
    final before = await container.read(moodEntriesProvider(demoUser).future);

    await container.read(moodEntriesProvider(demoUser).notifier).add(3, null);

    expect(
      container.read(moodEntriesProvider(demoUser)).value,
      isNot(same(before)),
    );
    expect(before, hasLength(6)); // the old list is untouched
  });

  test('add notifies listeners exactly once', () async {
    await notesInState();
    var notifications = 0;
    container.listen(
      moodEntriesProvider(demoUser),
      (previous, next) => notifications++,
    );

    await container.read(moodEntriesProvider(demoUser).notifier).add(3, null);

    expect(notifications, 1);
  });

  test('signed out, a new entry belongs to no account', () async {
    container.listen(moodEntriesProvider(null), (previous, next) {});
    await container.read(moodEntriesProvider(null).future);

    await container
        .read(moodEntriesProvider(null).notifier)
        .add(5, 'Nobody signed in');

    final first = container.read(moodEntriesProvider(null)).value!.first;
    expect((first.entry.note, first.ownerUserId), ('Nobody signed in', null));
  });

  test('a failed save throws and changes nothing on screen', () async {
    final before = await notesInState();
    await database.close(); // the database is gone

    await expectLater(
      container.read(moodEntriesProvider(demoUser).notifier).add(3, 'Lost?'),
      throwsA(anything),
    );

    expect([
      for (final local in container.read(moodEntriesProvider(demoUser)).value!)
        local.entry.note,
    ], before);
  });
}
