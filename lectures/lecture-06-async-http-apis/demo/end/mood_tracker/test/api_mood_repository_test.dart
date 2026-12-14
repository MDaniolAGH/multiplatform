import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mood_tracker/data/api_client.dart';
import 'package:mood_tracker/data/api_mood_repository.dart';
import 'package:mood_tracker/models/api_exceptions.dart';

/// A GET /moods answer copied from the API contract, including the fields
/// added for Lecture 7 (client_id, revision), which the app ignores.
const listBody = '''
{"entries": [
  {"id": 7, "client_id": "0e7a1d2c-8b1f-4c1e-9f00-5d6b3a2e4f10", "revision": 1,
   "score": 8, "note": "Had a good day in the lab",
   "created_at": "2026-12-07T23:29:24.415503Z"},
  {"id": 3, "client_id": "1f8b2e3d-9c20-4d2f-8a11-6e7c4b3f5a21", "revision": 2,
   "score": 4, "note": null, "created_at": "2026-12-01T08:15:00Z"}
], "total": 2}''';

http.Response jsonAnswer(String body, [int status = 200]) =>
    http.Response(body, status, headers: {'content-type': 'application/json'});

/// A repository whose server always gives [answer], recording what it was
/// sent in [sent].
ApiMoodRepository repositoryAnswering(
  http.Response answer, {
  List<http.Request>? sent,
  String? accessToken = 'token-abc',
}) {
  final client = MockClient((request) async {
    sent?.add(request);
    return answer;
  });
  return ApiMoodRepository(
    ApiClient(client, baseUrl: 'http://server.test'),
    accessToken: accessToken,
  );
}

void main() {
  group('getAll', () {
    test('decodes the entries: string IDs, UTC times, null notes', () async {
      final entries = await repositoryAnswering(jsonAnswer(listBody)).getAll();

      expect(entries.map((entry) => entry.id), ['7', '3']);
      expect(entries.first.score, 8);
      expect(entries.first.note, 'Had a good day in the lab');
      expect(entries.last.note, isNull);
      // Compare instants, not local wall-clock text: the test then passes in
      // every time zone.
      expect(entries.first.createdAt.isUtc, isTrue);
      expect(
        entries.first.createdAt,
        DateTime.utc(2026, 12, 7, 23, 29, 24, 415, 503),
      );
    });

    test('sends GET /moods with the bearer token', () async {
      final sent = <http.Request>[];
      await repositoryAnswering(jsonAnswer(listBody), sent: sent).getAll();

      expect(sent.single.method, 'GET');
      expect(sent.single.url.toString(), 'http://server.test/moods');
      expect(sent.single.headers['Authorization'], 'Bearer token-abc');
    });

    test('an empty list is a valid answer', () async {
      final entries = await repositoryAnswering(
        jsonAnswer('{"entries": [], "total": 0}'),
      ).getAll();

      expect(entries, isEmpty);
    });

    // Each body breaks the contract in one way. None may turn into data.
    final malformed = {
      'broken JSON': '{"entries": [',
      'no entries list': '{"total": 0}',
      'no total': '{"entries": []}',
      'a missing field':
          '{"entries": [{"id": 7, "score": 8, "note": null}], "total": 1}',
      'a score as text':
          '{"entries": [{"id": 7, "score": "8", "note": null, '
          '"created_at": "2026-12-07T23:29:24Z"}], "total": 1}',
      'a score out of range':
          '{"entries": [{"id": 7, "score": 11, "note": null, '
          '"created_at": "2026-12-07T23:29:24Z"}], "total": 1}',
      'a time without Z':
          '{"entries": [{"id": 7, "score": 8, "note": null, '
          '"created_at": "2026-12-07T23:29:24"}], "total": 1}',
    };
    for (final MapEntry(key: problem, value: body) in malformed.entries) {
      test('$problem is malformed, not an empty list', () {
        expect(
          repositoryAnswering(jsonAnswer(body)).getAll(),
          throwsA(isA<MalformedResponseException>()),
        );
      });
    }

    test('both 401 shapes are UnauthorizedException', () async {
      for (final detail in [
        'Not authenticated',
        'Could not validate credentials',
      ]) {
        await expectLater(
          repositoryAnswering(jsonAnswer('{"detail": "$detail"}', 401))
              .getAll(),
          throwsA(
            isA<UnauthorizedException>().having(
              (failure) => failure.detail,
              'detail',
              detail,
            ),
          ),
        );
      }
    });

    test('without a token nothing is sent', () async {
      final sent = <http.Request>[];
      final repository = repositoryAnswering(
        jsonAnswer(listBody),
        sent: sent,
        accessToken: null,
      );

      await expectLater(
        repository.getAll(),
        throwsA(isA<UnauthorizedException>()),
      );
      expect(sent, isEmpty);
    });
  });

  group('getById', () {
    test('IDs that cannot be server IDs are not found, unasked', () async {
      final sent = <http.Request>[];
      final repository = repositoryAnswering(jsonAnswer('{}'), sent: sent);

      for (final id in ['sample-4', 'entry-1', '07', '+7', '0', '', 'abc']) {
        expect(await repository.getById(id), isNull, reason: id);
      }
      expect(sent, isEmpty);
    });

    test('404 is not found', () async {
      final repository = repositoryAnswering(
        jsonAnswer('{"detail": "Mood entry not found"}', 404),
      );

      expect(await repository.getById('99'), isNull);
    });

    test('a 422 int_parsing from the server is not found too', () async {
      final repository = repositoryAnswering(
        jsonAnswer(
          '{"detail": [{"type": "int_parsing", "loc": ["path", "mood_id"], '
          '"msg": "Input should be a valid integer"}]}',
          422,
        ),
      );

      expect(await repository.getById('7'), isNull);
    });

    test('decodes one entry', () async {
      final sent = <http.Request>[];
      final entry = await repositoryAnswering(
        jsonAnswer(
          '{"id": 7, "client_id": "0e7a1d2c-8b1f-4c1e-9f00-5d6b3a2e4f10", '
          '"revision": 1, "score": 8, "note": "Lab", '
          '"created_at": "2026-12-07T23:29:24Z"}',
        ),
        sent: sent,
      ).getById('7');

      expect(entry?.id, '7');
      expect(sent.single.url.path, '/moods/7');
    });
  });

  group('add', () {
    test('posts the score and note as JSON and decodes the 201', () async {
      final sent = <http.Request>[];
      final entry = await repositoryAnswering(
        jsonAnswer(
          '{"id": 8, "client_id": "2a9c3f4e-0d31-4e30-9b22-7f8d5c406b32", '
          '"revision": 1, "score": 3, "note": null, '
          '"created_at": "2026-12-14T09:00:00Z"}',
          201,
        ),
        sent: sent,
      ).add(score: 3);

      expect(entry.id, '8');
      expect(sent.single.method, 'POST');
      expect(
        sent.single.headers['Content-Type'],
        startsWith('application/json'),
      );
      expect(sent.single.headers['Authorization'], 'Bearer token-abc');
      expect(sent.single.body, '{"score":3,"note":null}');
    });
  });
}
