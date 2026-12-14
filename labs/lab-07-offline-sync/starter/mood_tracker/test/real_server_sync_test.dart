// This file runs the app's outbox and sync worker against the REAL
// mood-tracker-api, unlike the other sync tests, which use FakeMoodServer.
// It is skipped unless a server address is given:
//
//   flutter test test/real_server_sync_test.dart --dart-define-from-file=config/dev.json
//
// Start the server first (mood-tracker-api/README.md, "Setup"). Each test
// registers a new synthetic account (an invented address ending in
// @example.com, a password made up on the spot). The device side is a
// SQLite file in a temporary folder, as in the other tests.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mood_tracker/data/api_client.dart';
import 'package:mood_tracker/data/api_config.dart';
import 'package:mood_tracker/data/local_database.dart';
import 'package:mood_tracker/data/outbox.dart';
import 'package:mood_tracker/data/sqlite_mood_repository.dart';
import 'package:mood_tracker/data/sync_api.dart';
import 'package:mood_tracker/data/sync_worker.dart';
import 'package:mood_tracker/models/api_exceptions.dart';
import 'package:mood_tracker/models/sync_status.dart';

import 'test_database.dart';

/// A real client that loses the answer to the first sync request: the
/// request reaches the server, which applies it, but the app never sees the
/// answer and times out. The same as a connection that drops on the way
/// back.
class LoseFirstAnswerClient extends http.BaseClient {
  LoseFirstAnswerClient(this._inner);

  final http.Client _inner;
  var _lost = false;

  /// Completes when the lost request has been answered by the server.
  final applied = Completer<void>();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    if (!_lost && request.url.path.startsWith('/moods/by-client-id/')) {
      _lost = true;
      await response.stream.drain<void>();
      applied.complete();
      return Completer<http.StreamedResponse>().future; // never arrives
    }
    return response;
  }
}

/// A real client that holds the first sync request until [release].
class HoldFirstSyncClient extends http.BaseClient {
  HoldFirstSyncClient(this._inner);

  final http.Client _inner;
  final _gate = Completer<void>();
  final arrived = Completer<void>();

  void release() => _gate.complete();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!arrived.isCompleted &&
        request.url.path.startsWith('/moods/by-client-id/')) {
      arrived.complete();
      await _gate.future;
    }
    return _inner.send(request);
  }
}

void main() {
  group('against the real server at $apiBaseUrl', () {
    late http.Client plain;
    late String token;
    late int userId;
    var accounts = 0;

    setUp(() async {
      plain = http.Client();
      addTearDown(plain.close);
      final api = ApiClient(plain, baseUrl: apiBaseUrl);
      final stamp = '${DateTime.now().microsecondsSinceEpoch}-${accounts++}';
      final email = 'l07-sync-$stamp@example.com';
      final password = 'synthetic-$stamp';
      await api.register(
        email: email,
        username: 'l07s${stamp.replaceAll('-', '')}',
        password: password,
      );
      token = await api.logIn(email: email, password: password);
      userId = await api.fetchUserId(accessToken: token);
    });

    SyncWorker workerWith(
      LocalDatabase database,
      http.Client client, {
      Duration timeout = const Duration(seconds: 2),
    }) => SyncWorker(
      Outbox(database),
      SyncApi(ApiClient(client, baseUrl: apiBaseUrl, timeout: timeout)),
    );

    Future<SyncReport> sync(
      SyncWorker worker, {
      String? withToken,
      List<String>? expired,
    }) => worker.run(
      accessToken: withToken ?? token,
      userId: userId,
      onUnauthorized: (refused) => expired?.add(refused),
    );

    /// The account's entries on the server.
    Future<List<Map<String, Object?>>> onServer() async {
      final json = await ApiClient(
        plain,
        baseUrl: apiBaseUrl,
      ).getJson('/moods', accessToken: token);
      return [
        for (final entry in (json! as Map)['entries'] as List)
          entry as Map<String, Object?>,
      ];
    }

    Future<SyncStatus> statusOf(LocalDatabase database, String id) async {
      final all = await SqliteMoodRepository(database)
          .getAll(signedInUserId: userId);
      return all.firstWhere((local) => local.entry.id == id).sync.status;
    }

    test('created offline, the answer lost: the resend gets the stored '
        'acknowledgement, and the server has one row', () async {
      final database = await openTestDatabase();
      final local = await SqliteMoodRepository(database).add(
        score: 7,
        note: 'Recorded offline (L07 check)',
        ownerUserId: userId,
      );
      final lossy = LoseFirstAnswerClient(plain);

      final first = await sync(workerWith(database, lossy));

      expect(first.stoppedBy, isA<ApiTimeoutException>());
      expect(lossy.applied.isCompleted, isTrue); // the server did apply it
      expect(await statusOf(database, local.entry.id), SyncStatus.failed);
      expect(await onServer(), hasLength(1));

      final second = await sync(workerWith(database, plain));

      expect(second.sent, 1);
      expect(await statusOf(database, local.entry.id), SyncStatus.synced);
      final rows = await onServer();
      expect(rows, hasLength(1)); // one row, not two
      expect(rows.single['client_id'], local.entry.id);
      expect(rows.single['revision'], 1);
      expect(
        DateTime.parse(rows.single['created_at']! as String),
        local.entry.createdAt,
      );
    });

    test(
      'an edit during a send: the server ends with the newer edit',
      () async {
        final database = await openTestDatabase();
        final repository = SqliteMoodRepository(database);
        final local = await repository.add(
          score: 4,
          note: 'A',
          ownerUserId: userId,
        );
        final holding = HoldFirstSyncClient(plain);

        final run = sync(workerWith(database, holding));
        await holding.arrived.future;
        await repository.update(local.entry.id, score: 6, note: 'B');
        holding.release();
        final report = await run;

        expect(report.sent, 2);
        final row = (await onServer()).single;
        expect((row['note'], row['revision']), ('B', 2));
        expect(await statusOf(database, local.entry.id), SyncStatus.synced);
      },
    );

    test('a stale revision gets 409; Keep mine resolves it', () async {
      final database = await openTestDatabase();
      final repository = SqliteMoodRepository(database);
      final local = await repository.add(
        score: 6,
        note: 'Before',
        ownerUserId: userId,
      );
      await sync(workerWith(database, plain)); // revision 1
      // Another device replaces the entry through the Lecture 6 route.
      final serverId = (await onServer()).single['id'];
      final api = ApiClient(plain, baseUrl: apiBaseUrl);
      await api.putJson('/moods/$serverId', {
        'score': 9,
        'note': 'From another device',
      }, accessToken: token);
      await repository.update(local.entry.id, score: 2, note: 'Mine');

      final report = await sync(workerWith(database, plain));

      expect(report.conflicts, 1);
      final conflicted = (await repository.getAll(signedInUserId: userId))
          .single;
      expect(conflicted.sync.status, SyncStatus.conflict);
      expect(conflicted.entry.note, 'Mine'); // kept on the device
      expect(conflicted.sync.serverVersion?.revision, 2);
      expect(conflicted.sync.serverVersion?.note, 'From another device');
      expect(conflicted.sync.serverVersion?.operationId, isNull);
      expect((await onServer()).single['note'], 'From another device');

      await Outbox(database).keepMine(local.entry.id);
      expect((await sync(workerWith(database, plain))).sent, 1);

      final row = (await onServer()).single;
      expect((row['note'], row['revision']), ('Mine', 3));
      expect(await statusOf(database, local.entry.id), SyncStatus.synced);
    });

    test('a refused token (401) leaves the operation pending', () async {
      final database = await openTestDatabase();
      final local = await SqliteMoodRepository(database)
          .add(score: 5, ownerUserId: userId);
      final expired = <String>[];

      final report = await sync(
        workerWith(database, plain),
        withToken: 'not-a-token-the-server-issued',
        expired: expired,
      );

      expect(report.stoppedBy, isA<UnauthorizedException>());
      expect(expired, ['not-a-token-the-server-issued']);
      expect(await statusOf(database, local.entry.id), SyncStatus.pending);
      expect(await onServer(), isEmpty);
    });

    test('a restart in the middle of a send: the operation is recovered and '
        'applied once', () async {
      final path = newTestDatabasePath();
      final before = await LocalDatabase.open(testDatabaseFactory, path);
      await SqliteMoodRepository(before).add(score: 7, ownerUserId: userId);
      final queued = (await Outbox(before).operations()).single;
      final lossy = LoseFirstAnswerClient(plain);
      final run = sync(
        workerWith(before, lossy, timeout: const Duration(seconds: 30)),
      );
      await lossy.applied.future; // the server has applied it
      await before.close(); // the app is stopped before the answer arrives
      unawaited(run.catchError((Object _) => const SyncReport()));

      final after = await LocalDatabase.open(testDatabaseFactory, path);
      addTearDown(after.close);
      expect(await Outbox(after).recoverInterrupted(), 1);
      final recovered = (await Outbox(after).operations()).single;
      expect(recovered.operationId, queued.operationId);

      expect((await sync(workerWith(after, plain))).sent, 1);
      expect(await onServer(), hasLength(1));
    });
  }, skip: apiBaseUrl.isEmpty ? 'needs --dart-define-from-file' : false);
}
