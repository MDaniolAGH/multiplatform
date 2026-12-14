import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mood_tracker/data/api_client.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/outbox.dart';
import 'package:mood_tracker/data/sync_api.dart';
import 'package:mood_tracker/models/api_exceptions.dart';
import 'package:mood_tracker/models/sync_status.dart';

/// The prepared client of the sync route, against FakeMoodServer.
void main() {
  late FakeMoodServer server;
  late SyncApi api;
  const entryId = '0e7a1d2c-8b1f-4c1e-9f00-5d6b3a2e4f10';

  OutboxOperation operation(String operationId, {int score = 7}) =>
      OutboxOperation(
        seq: 1,
        operationId: operationId,
        entryId: entryId,
        ownerUserId: FakeMoodServer.demoUserId,
        generation: 1,
        score: score,
        note: 'Recorded on the train, offline',
        createdAt: DateTime.utc(2026, 12, 10, 7, 45),
        status: SyncStatus.pending,
        attempts: 0,
      );

  setUp(() {
    server = FakeMoodServer(entries: const []);
    api = SyncApi(ApiClient(server.client, baseUrl: 'http://fake'));
  });

  test('a create is acknowledged with the server ID and revision 1', () async {
    final ack = await api.send(
      operation('6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b'),
      baseRevision: null,
      accessToken: FakeMoodServer.accessToken,
    );

    expect(ack.clientId, entryId);
    expect(ack.revision, 1);
    expect(ack.operationId, '6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b');
    // The time the user recorded the entry, not the time of the upload.
    expect(ack.createdAt, DateTime.utc(2026, 12, 10, 7, 45));
    expect(server.requests, ['PUT /moods/by-client-id/$entryId']);
  });

  test('sending the same operation again gets the same answer', () async {
    final first = await api.send(
      operation('6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b'),
      baseRevision: null,
      accessToken: FakeMoodServer.accessToken,
    );
    final again = await api.send(
      operation('6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b'),
      baseRevision: null,
      accessToken: FakeMoodServer.accessToken,
    );

    expect((again.id, again.revision), (first.id, first.revision));
    expect(server.entriesOf(FakeMoodServer.demoUserId), hasLength(1));
  });

  test('a stale base revision is a conflict with the server version', () async {
    await api.send(
      operation('6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b'),
      baseRevision: null,
      accessToken: FakeMoodServer.accessToken,
    );
    await server.changeOnAnotherDevice(
      FakeMoodServer.demoUserId,
      entryId,
      score: 9,
      note: 'Edited on another device',
    );

    await expectLater(
      api.send(
        operation('9b8a7c6d-5e4f-4a3b-8c2d-1e0f9a8b7c6d', score: 2),
        baseRevision: 1,
        accessToken: FakeMoodServer.accessToken,
      ),
      throwsA(
        isA<RevisionConflictException>()
            .having((c) => c.serverEntry.revision, 'revision', 2)
            .having(
              (c) => c.serverEntry.note,
              'note',
              'Edited on another device',
            )
            // That revision did not come from the sync route.
            .having((c) => c.serverEntry.operationId, 'operationId', isNull),
      ),
    );
  });

  test('a token the server does not accept is a 401', () async {
    await expectLater(
      api.send(
        operation('6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b'),
        baseRevision: null,
        accessToken: 'expired-token',
      ),
      throwsA(isA<UnauthorizedException>()),
    );
    expect(server.entriesOf(FakeMoodServer.demoUserId), isEmpty);
  });

  test('an update for an entry the server does not have is a 404', () async {
    await expectLater(
      api.send(
        operation('6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b'),
        baseRevision: 1,
        accessToken: FakeMoodServer.accessToken,
      ),
      throwsA(isA<NotFoundException>()),
    );
  });

  test('a server time without Z is malformed', () {
    expect(
      () => decodeServerEntry({
        'id': 1,
        'client_id': entryId,
        'revision': 1,
        'operation_id': null,
        'score': 7,
        'note': null,
        'created_at': '2026-12-10T07:45:00', // no Z
      }),
      throwsA(isA<MalformedResponseException>()),
    );
  });

  test('an acknowledgement for another operation is malformed', () async {
    // A server that answers with someone else's operation ID.
    final wrong = SyncApi(
      ApiClient(
        MockClient(
          (request) async => http.Response(
            '{"id": 1, "client_id": "$entryId", "revision": 1, '
            '"operation_id": "11111111-2222-4333-8444-555555555555", '
            '"score": 7, "note": null, "created_at": "2026-12-10T07:45:00Z"}',
            201,
            headers: {'content-type': 'application/json'},
          ),
        ),
        baseUrl: 'http://fake',
      ),
    );

    await expectLater(
      wrong.send(
        operation('6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b'),
        baseRevision: null,
        accessToken: FakeMoodServer.accessToken,
      ),
      throwsA(isA<MalformedResponseException>()),
    );
  });
}
