import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/models/api_exceptions.dart';
import 'package:mood_tracker/state/api_client_provider.dart';
import 'package:mood_tracker/state/mood_entries_notifier.dart';
import 'package:mood_tracker/state/session_notifier.dart';

void main() {
  late FakeMoodServer server;
  late ProviderContainer container;

  setUp(() {
    // A known server with two entries, and a session that is signed in.
    server = FakeMoodServer(
      entries: [
        for (final entry in fakeServerEntries)
          if (entry['id'] == 2 || entry['id'] == 1) entry,
      ],
    );
    // ProviderContainer.test disposes the container when the test ends.
    container = ProviderContainer.test(
      overrides: [
        httpClientProvider.overrideWithValue(server.client),
        sessionProvider.overrideWithBuild(
          (ref, notifier) => const Session.signedIn(FakeMoodServer.accessToken),
        ),
      ],
    );
    // The list is auto-dispose: something must listen, as a screen would.
    container.listen(moodEntriesProvider, (previous, next) {});
  });

  Future<List<String>> idsInState() async {
    final entries = await container.read(moodEntriesProvider.future);
    return entries.map((entry) => entry.id).toList();
  }

  test('build fetches the entries, once', () async {
    expect(container.read(moodEntriesProvider), isA<AsyncLoading<Object?>>());

    expect(await idsInState(), ['2', '1']);
    expect(await idsInState(), ['2', '1']); // read again: no new request
    expect(server.requests, ['GET /moods']);
  });

  test('add saves on the server and puts the new entry first', () async {
    await idsInState();

    await container
        .read(moodEntriesProvider.notifier)
        .add(3, 'Rainy walk home');

    expect(await idsInState(), ['3', '2', '1']);
    final first = container.read(moodEntriesProvider).value!.first;
    expect(first.note, 'Rainy walk home');
    expect(server.requests, ['GET /moods', 'POST /moods']);
  });

  test('add replaces the list instead of changing it in place', () async {
    final before = await container.read(moodEntriesProvider.future);

    await container.read(moodEntriesProvider.notifier).add(3, null);

    expect(container.read(moodEntriesProvider).value, isNot(same(before)));
    expect(before, hasLength(2)); // the old list is untouched
  });

  test('add notifies listeners exactly once', () async {
    await idsInState();
    var notifications = 0;
    container.listen(moodEntriesProvider, (previous, next) => notifications++);

    await container.read(moodEntriesProvider.notifier).add(3, null);

    expect(notifications, 1);
  });

  test('after a new login, add never builds on the old list', () async {
    // Riverpod retries nothing here, so the failure below stays.
    final noRetry = ProviderContainer.test(
      overrides: [httpClientProvider.overrideWithValue(server.client)],
      retry: (retryCount, error) => null,
    );
    noRetry.listen(moodEntriesProvider, (previous, next) {});
    final session = noRetry.read(sessionProvider.notifier);
    await session.logIn(email: 'first@example.com', password: 'secret123');
    expect(await noRetry.read(moodEntriesProvider.future), hasLength(2));

    // Someone else logs in on the same device; their first load fails, so
    // the state is an error that still carries the first user's list.
    server.listFailures.add(FakeFailure.serverError);
    await session.logIn(email: 'second@example.com', password: 'secret123');
    await expectLater(
      noRetry.read(moodEntriesProvider.future),
      throwsA(isA<ServerException>()),
    );

    server.entries.clear(); // the second user has no entries
    await noRetry.read(moodEntriesProvider.notifier).add(3, 'Second user');

    final entries = await noRetry.read(moodEntriesProvider.future);
    expect(entries.map((entry) => entry.note), ['Second user']);
  });

  test('a failed add throws, changes nothing and is not sent again', () async {
    await idsInState();
    server.createFailures.add(FakeFailure.unavailable);

    await expectLater(
      container.read(moodEntriesProvider.notifier).add(3, 'Lost?'),
      throwsA(isA<ServerException>()),
    );

    expect(await idsInState(), ['2', '1']);
    expect(server.requests, ['GET /moods', 'POST /moods']);
  });
}
