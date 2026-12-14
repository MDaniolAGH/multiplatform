// The contract of the Lecture 7 backend extension, as a list of scenarios:
// the same list as the backend's pytest suite (tests/test_sync.py and
// tests/test_l06_compatibility.py in mood-tracker-api). It runs against the
// in-process FakeMoodServer always, and also against the REAL server when a
// server address is given:
//
//   flutter test test/fake_server_contract_test.dart --dart-define-from-file=config/dev.json
//
// Start the server first (mood-tracker-api/README.md, "Setup"). Each test
// registers new synthetic accounts with invented addresses ending in
// @example.com and passwords made up on the spot. Delete the server's
// database file to clean up (README, "Database schema changes").

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mood_tracker/data/api_config.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:uuid/uuid.dart';

/// A server to run the scenarios against.
class _Target {
  _Target(this.name, this.client, this.baseUrl);

  final String name;
  final http.Client client;
  final String baseUrl;
  var _accounts = 0;

  /// Registers a new synthetic account, logs in, and returns its token.
  Future<String> newAccount() async {
    final stamp = '${DateTime.now().microsecondsSinceEpoch}-${_accounts++}';
    final email = 'l07-contract-$stamp@example.com';
    final password = 'synthetic-$stamp';
    final registered = await client.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'username': 'l07c${stamp.replaceAll('-', '')}',
        'password': password,
      }),
    );
    expect(registered.statusCode, 201, reason: registered.body);
    final login = await client.post(
      Uri.parse('$baseUrl/auth/login'),
      body: {'username': email, 'password': password},
    );
    expect(login.statusCode, 200);
    return (jsonDecode(login.body) as Map)['access_token'] as String;
  }

  Map<String, String> auth(String token) => {
    'Authorization': 'Bearer $token',
    'Content-Type': 'application/json',
  };

  Future<http.Response> syncPut(
    String token,
    String clientId,
    String operationId,
    int? baseRevision, {
    int score = 7,
    String? note = 'Synthetic offline note',
    Object? createdAt = recordedAt,
    bool sendCreatedAt = true,
  }) {
    return client.put(
      Uri.parse('$baseUrl/moods/by-client-id/$clientId'),
      headers: auth(token),
      body: jsonEncode({
        'operation_id': operationId,
        'base_revision': baseRevision,
        'score': score,
        'note': note,
        if (sendCreatedAt) 'created_at': createdAt,
      }),
    );
  }

  Future<http.Response> get(String token, String path) =>
      client.get(Uri.parse('$baseUrl$path'), headers: auth(token));

  Future<int> total(String token) async =>
      (jsonDecode((await get(token, '/moods')).body) as Map)['total'] as int;
}

/// When the user recorded the entry, offline.
const recordedAt = '2026-12-10T07:45:00Z';

String newId() => const Uuid().v4();

Map<String, Object?> body(http.Response response) =>
    jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>;

/// The instant a server time stands for. The fake and the server may write
/// the same instant differently (`07:45:00Z` or `07:45:00.000Z`).
DateTime instant(Object? text) => DateTime.parse(text! as String);

void main() {
  final fake = FakeMoodServer(entries: const []);
  final targets = [
    _Target('FakeMoodServer (in-process mock)', fake.client, 'http://fake'),
    if (apiBaseUrl.isNotEmpty)
      _Target('the real server at $apiBaseUrl', http.Client(), apiBaseUrl),
  ];
  tearDownAll(() {
    for (final target in targets) {
      target.client.close();
    }
  });

  for (final target in targets) {
    group(target.name, () => _scenarios(target));
  }
}

void _scenarios(_Target t) {
  test('create: 201 with the acknowledgement and the client\'s time', () async {
    final token = await t.newAccount();
    final clientId = newId();
    final operationId = newId();

    final response = await t.syncPut(
      token,
      clientId,
      operationId,
      null,
      score: 8,
      note: 'Lab went well',
    );

    expect(response.statusCode, 201);
    final ack = body(response);
    expect(ack.keys, [
      'id',
      'client_id',
      'revision',
      'operation_id',
      'score',
      'note',
      'created_at',
    ]);
    expect(ack['id'], isA<int>());
    expect(
      (ack['client_id'], ack['revision'], ack['operation_id']),
      (clientId, 1, operationId),
    );
    expect((ack['score'], ack['note']), (8, 'Lab went well'));
    expect(instant(ack['created_at']), instant(recordedAt));
    // The L06 route sees the same entry, with client_id and revision.
    final entry = body(await t.get(token, '/moods/${ack['id']}'));
    expect(entry, {...ack}..remove('operation_id'));
  });

  test('replay: the same status and body, and one entry', () async {
    final token = await t.newAccount();
    final clientId = newId();
    final operationId = newId();

    final first = await t.syncPut(token, clientId, operationId, null);
    // The answer was lost (a timeout), so the same operation is sent again.
    final again = await t.syncPut(token, clientId, operationId, null);

    expect((first.statusCode, again.statusCode), (201, 201));
    expect(again.bodyBytes, first.bodyBytes);
    expect(await t.total(token), 1);
  });

  test('update with the current base revision: 200, revision 2', () async {
    final token = await t.newAccount();
    final clientId = newId();
    final created = body(await t.syncPut(token, clientId, newId(), null));
    final operationId = newId();

    final response = await t.syncPut(
      token,
      clientId,
      operationId,
      1,
      score: 9,
      note: 'After',
      createdAt: '2030-01-01T00:00:00Z', // ignored: created_at never changes
    );

    expect(response.statusCode, 200);
    final ack = body(response);
    expect((ack['revision'], ack['operation_id']), (2, operationId));
    expect((ack['score'], ack['note']), (9, 'After'));
    expect(instant(ack['created_at']), instant(created['created_at']));
    final again = await t.syncPut(
      token,
      clientId,
      newId(),
      2,
      score: 3,
      sendCreatedAt: false, // an update needs no created_at
    );
    expect(again.statusCode, 200);
  });

  test(
    'stale base revision: 409 with the server entry, nothing applied',
    () async {
      final token = await t.newAccount();
      final clientId = newId();
      await t.syncPut(token, clientId, newId(), null);
      // Device A updates revision 1 to 2.
      final newer = await t.syncPut(
        token,
        clientId,
        newId(),
        1,
        score: 9,
        note: 'From device A',
      );
      expect(newer.statusCode, 200);

      // Device B still has revision 1.
      final staleOperation = newId();
      final response = await t.syncPut(
        token,
        clientId,
        staleOperation,
        1,
        score: 2,
        note: 'From device B',
      );

      expect(response.statusCode, 409);
      expect(body(response), {
        'detail': {'code': 'revision_conflict', 'server_entry': body(newer)},
      });
      final entry = body(await t.get(token, '/moods/${body(newer)['id']}'));
      expect((entry['revision'], entry['note']), (2, 'From device A'));
      // A 409 is not stored: the same operation is evaluated again.
      final again = await t.syncPut(token, clientId, staleOperation, 1);
      expect(again.statusCode, 409);
      // Resolved with a NEW operation ID and the server's revision.
      final resolved = await t.syncPut(
        token,
        clientId,
        newId(),
        2,
        score: 2,
        note: 'Kept B',
      );
      expect((resolved.statusCode, body(resolved)['revision']), (200, 3));
    },
  );

  test('an update queued before its create was acknowledged', () async {
    final token = await t.newAccount();
    final clientId = newId();
    final createOperation = newId();
    // The create arrives, but its answer is lost; the resend gets it.
    await t.syncPut(token, clientId, createOperation, null, score: 4);
    final ack = await t.syncPut(token, clientId, createOperation, null);
    expect(ack.statusCode, 201);

    // The edit's base revision is read at send time: the create's revision.
    final edit = await t.syncPut(
      token,
      clientId,
      newId(),
      body(ack)['revision'] as int?,
      score: 6,
      note: 'Second thought',
    );

    expect(edit.statusCode, 200);
    expect(body(edit)['revision'], 2);
    expect(await t.total(token), 1);
  });

  test('an update for an unknown client_id: 404, not stored', () async {
    final token = await t.newAccount();
    final clientId = newId();
    final editOperation = newId();

    final response = await t.syncPut(token, clientId, editOperation, 1);

    expect(response.statusCode, 404);
    expect(body(response), {'detail': 'Mood entry not found'});
    expect(await t.total(token), 0);
    // A 404 is not stored: after the create, the same edit is applied.
    expect((await t.syncPut(token, clientId, newId(), null)).statusCode, 201);
    expect(
      (await t.syncPut(token, clientId, editOperation, 1)).statusCode,
      200,
    );
  });

  group('a date-time without an offset', () {
    for (final createdAt in <Object>[
      '2026-12-10T07:45:00',
      '2026-12-10',
      1765352700,
    ]) {
      test('$createdAt: 422 datetime_without_offset', () async {
        final token = await t.newAccount();

        final response = await t.syncPut(
          token,
          newId(),
          newId(),
          null,
          createdAt: createdAt,
        );

        expect(response.statusCode, 422);
        final error = (body(response)['detail']! as List).single as Map;
        expect(error['loc'], ['body', 'created_at']);
        expect(error['type'], 'datetime_without_offset');
        expect(await t.total(token), 0);
      });
    }

    test('a create without created_at: 422 missing', () async {
      final token = await t.newAccount();

      final response = await t.syncPut(
        token,
        newId(),
        newId(),
        null,
        sendCreatedAt: false,
      );

      expect(response.statusCode, 422);
      final error = (body(response)['detail']! as List).single as Map;
      expect(error['loc'], ['body', 'created_at']);
      expect(error['type'], 'missing');
    });

    test('an offset is converted to UTC', () async {
      final token = await t.newAccount();

      final response = await t.syncPut(
        token,
        newId(),
        newId(),
        null,
        createdAt: '2026-12-10T08:45:00+01:00',
      );

      expect(response.statusCode, 201);
      expect(body(response)['created_at'], endsWith('Z'));
      expect(instant(body(response)['created_at']), instant(recordedAt));
    });
  });

  test('every returned date-time ends with Z', () async {
    final token = await t.newAccount();
    final clientId = newId();
    final createOperation = newId();
    final responses = [
      await t.syncPut(
        token,
        clientId,
        createOperation,
        null,
        createdAt: '2026-12-10T09:45:00+02:00',
      ),
      await t.syncPut(token, clientId, createOperation, null),
      await t.syncPut(token, clientId, newId(), 1),
      await t.syncPut(token, clientId, newId(), 1), // 409
    ];
    final posted = await t.client.post(
      Uri.parse('${t.baseUrl}/moods'),
      headers: t.auth(token),
      body: jsonEncode({'score': 5}),
    );
    final id = body(posted)['id'];
    responses.addAll([
      posted,
      await t.client.put(
        Uri.parse('${t.baseUrl}/moods/$id'),
        headers: t.auth(token),
        body: jsonEncode({'score': 6}),
      ),
      await t.get(token, '/moods/$id'),
      await t.get(token, '/moods'),
      await t.get(token, '/auth/me'),
    ]);
    expect(
      [for (final response in responses) response.statusCode],
      [201, 201, 200, 409, 201, 200, 200, 200, 200],
    );

    final stamps = [
      for (final response in responses) ..._timesIn(body(response)),
    ];
    expect(stamps.length, greaterThanOrEqualTo(10));
    for (final stamp in stamps) {
      expect(stamp, endsWith('Z'));
      expect(DateTime.parse(stamp).isUtc, isTrue);
    }
  });

  group('two users (object-level authorisation)', () {
    test('another user\'s client_id behaves as unknown', () async {
      final ala = await t.newAccount();
      final bob = await t.newAccount();
      final clientId = newId();
      final alaAck = body(
        await t.syncPut(ala, clientId, newId(), null, note: 'Before'),
      );

      // Bob cannot update Ala's entry: for him it does not exist.
      final update = await t.syncPut(bob, clientId, newId(), 1, note: 'Bob');
      expect(update.statusCode, 404);
      // Bob may use the same client_id for an entry of his own.
      final own = await t.syncPut(bob, clientId, newId(), null, note: 'Bob\'s');
      expect(own.statusCode, 201);
      expect(body(own)['id'], isNot(alaAck['id']));

      final alaEntry = body(await t.get(ala, '/moods/${alaAck['id']}'));
      expect(alaEntry['note'], 'Before');
      expect((await t.get(bob, '/moods/${alaAck['id']}')).statusCode, 404);
      expect((await t.total(ala), await t.total(bob)), (1, 1));
    });

    test('replaying another user\'s operation_id never returns their '
        'acknowledgement', () async {
      final ala = await t.newAccount();
      final bob = await t.newAccount();
      final alaClientId = newId();
      final operationId = newId();
      final alaAck = await t.syncPut(
        ala,
        alaClientId,
        operationId,
        null,
        note: 'Ala\'s private note',
      );
      expect(alaAck.statusCode, 201);

      final replay = await t.syncPut(bob, alaClientId, operationId, 1);
      expect(replay.statusCode, 404);
      expect(replay.body, isNot(contains('Ala\'s private note')));
      final bobsOwn = await t.syncPut(
        bob,
        newId(),
        operationId,
        null,
        note: 'Bob\'s note',
      );
      expect(bobsOwn.statusCode, 201);
      expect(body(bobsOwn)['note'], 'Bob\'s note');
      // Each user's replay returns that user's own acknowledgement.
      final alaAgain = await t.syncPut(ala, alaClientId, operationId, null);
      expect(alaAgain.bodyBytes, alaAck.bodyBytes);
    });
  });

  group('Lecture 6 compatibility', () {
    test('POST, GET and PUT /moods keep their shapes, plus client_id and '
        'revision', () async {
      final token = await t.newAccount();

      final posted = await t.client.post(
        Uri.parse('${t.baseUrl}/moods'),
        headers: t.auth(token),
        body: jsonEncode({'score': 8, 'note': 'Had a good day in the lab'}),
      );
      expect(posted.statusCode, 201);
      final entry = body(posted);
      expect(entry.keys.toSet(), {
        'id',
        'client_id',
        'revision',
        'score',
        'note',
        'created_at',
      });
      expect(
        RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-')
            .hasMatch(entry['client_id']! as String),
        isTrue,
      );
      expect(entry['revision'], 1);

      final list = body(await t.get(token, '/moods'));
      expect(list['total'], 1);
      expect((list['entries']! as List).single, entry);

      final replaced = await t.client.put(
        Uri.parse('${t.baseUrl}/moods/${entry['id']}'),
        headers: t.auth(token),
        body: jsonEncode({'score': 10}),
      );
      expect((replaced.statusCode, body(replaced)['revision']), (200, 2));
      // A sync update based on revision 1 is now stale, and the revision it
      // lost to did not come from the sync route.
      final stale = await t.syncPut(
        token,
        entry['client_id']! as String,
        newId(),
        1,
      );
      expect(stale.statusCode, 409);
      final serverEntry =
          (body(stale)['detail']! as Map)['server_entry'] as Map;
      expect((serverEntry['revision'], serverEntry['operation_id']), (2, null));
    });

    test('a non-numeric ID is 422 int_parsing', () async {
      final token = await t.newAccount();
      final response = await t.get(token, '/moods/abc');
      expect(response.statusCode, 422);
      expect(response.body, contains('int_parsing'));
    });

    test('the two 401s, also before validation', () async {
      final noToken = await t.client.put(
        Uri.parse('${t.baseUrl}/moods/by-client-id/${newId()}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'score': 99}),
      );
      expect(noToken.statusCode, 401);
      expect(body(noToken), {'detail': 'Not authenticated'});
      final badToken = await t.syncPut(
        'not-a-token',
        'not-a-uuid',
        newId(),
        null,
      );
      expect(badToken.statusCode, 401);
      expect(body(badToken), {'detail': 'Could not validate credentials'});
    });
  });
}

/// Every value under a created_at key, at any depth.
Iterable<String> _timesIn(Object? json) sync* {
  if (json is Map) {
    for (final MapEntry(:key, :value) in json.entries) {
      if (key == 'created_at' && value is String) {
        yield value;
      } else {
        yield* _timesIn(value);
      }
    }
  } else if (json is List) {
    for (final item in json) {
      yield* _timesIn(item);
    }
  }
}
