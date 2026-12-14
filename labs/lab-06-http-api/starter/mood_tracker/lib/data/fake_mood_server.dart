import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A CONTROLLED SUBSTITUTE for mood-tracker-api, not the real server.
///
/// It answers the requests the app sends with the JSON shapes documented in
/// `mood-tracker-api/README.md`, from memory, without a network. Tests use
/// it, and so does the demo without a server (`lib/main_mock.dart`, from the
/// mid checkpoint on). Passing checks against it show that the app handles
/// these answers; they do not show that the app works with the real server.
///
/// What it answers:
/// - POST /auth/login (form): any email and password log in, unless
///   [rejectLogins] is set. The token is always [accessToken].
/// - POST /auth/register (JSON): 201, or 400 for an email in
///   [registeredEmails], or 422 for a password over 72 bytes.
/// - GET /moods, GET /moods/{id}, POST /moods: need the header
///   `Authorization: Bearer <accessToken>`, else 401 with the server's two
///   messages. A non-numeric {id} gives 422 `int_parsing`, an unknown one 404.
///
/// Failures are planned in advance with [listFailures], [entryFailures] and
/// [createFailures], so every run gives the same result. The fake knows one
/// account only, and of the server's registration rules it checks only a
/// taken email and the 72-byte password limit.
class FakeMoodServer {
  FakeMoodServer({
    List<Map<String, Object?>> entries = fakeServerEntries,
    this.delay = Duration.zero,
    this.offline = false,
    this.rejectLogins = false,
    DateTime Function()? clock,
  }) : entries = [for (final entry in entries) Map.of(entry)],
       _clock = clock ?? DateTime.now;

  /// The token the fake hands out at every login. Synthetic: it is accepted
  /// by this fake only.
  static const accessToken = 'fake-access-token';

  /// How long the fake waits before every answer, so that a loading state
  /// can be seen in a demo.
  final Duration delay;

  /// Every request fails as if the network were down.
  bool offline;

  /// Every login fails with 401 "Incorrect email or password".
  bool rejectLogins;

  /// Emails that are already taken: registering one gives 400.
  final Set<String> registeredEmails = {};

  /// How the next GET /moods requests fail, used up one per request. When
  /// the list is empty, the stored entries are served again.
  final List<FakeFailure> listFailures = [];

  /// The same for GET /moods/{id}.
  final List<FakeFailure> entryFailures = [];

  /// The same for POST /moods.
  final List<FakeFailure> createFailures = [];

  /// Every request received, in order, as method and path, for example
  /// `GET /moods`. Tests count them. Headers are not kept, so no token is
  /// ever recorded.
  final List<String> requests = [];

  /// The stored entries, newest first, as the server would send them. A
  /// test or a fixture may change this list to imitate changes made on
  /// another device.
  final List<Map<String, Object?>> entries;

  /// Gives created entries their time; tests can pass a fixed clock.
  final DateTime Function() _clock;

  /// An [http.Client] that sends every request to this fake.
  late final http.Client client = MockClient(handle);

  /// Answers one request, the way the server would.
  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    requests.add('${request.method} $path');
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (offline) {
      throw http.ClientException('Connection refused (fake)', request.url);
    }

    if (request.method == 'POST' && path == '/auth/login') {
      return _logIn(request);
    }
    if (request.method == 'POST' && path == '/auth/register') {
      return _register(request);
    }
    if (path == '/moods' || path.startsWith('/moods/')) {
      final refused = _checkToken(request);
      if (refused != null) return refused;
      if (request.method == 'GET' && path == '/moods') return _list();
      if (request.method == 'POST' && path == '/moods') return _create(request);
      if (request.method == 'GET') {
        return _getOne(path.substring('/moods/'.length));
      }
    }
    return _json(404, {'detail': 'Not Found'});
  }

  http.Response _logIn(http.Request request) {
    final isForm =
        request.headers['content-type']?.startsWith(
          'application/x-www-form-urlencoded',
        ) ??
        false;
    final fields = isForm ? request.bodyFields : const <String, String>{};
    if (fields['username'] == null || fields['password'] == null) {
      return _validationError('missing', [
        'body',
        'username',
      ], 'Field required');
    }
    if (rejectLogins) {
      return _json(401, {
        'detail': 'Incorrect email or password',
      }, headers: _bearerChallenge);
    }
    return _json(200, {
      'access_token': accessToken,
      'refresh_token': 'fake-refresh-token',
      'token_type': 'bearer',
    });
  }

  http.Response _register(http.Request request) {
    final body = _jsonBody(request);
    if (body case {
      'email': String email,
      'username': String username,
      'password': String password,
    }) {
      if (utf8.encode(password).length > 72) {
        return _validationError('password_too_long', [
          'body',
          'password',
        ], 'Password must be at most 72 bytes in UTF-8');
      }
      if (!registeredEmails.add(email)) {
        return _json(400, {'detail': 'Email already registered'});
      }
      return _json(201, {
        'id': registeredEmails.length,
        'email': email,
        'username': username,
        'created_at': _now(),
      });
    }
    return _validationError('missing', ['body'], 'Field required');
  }

  /// null when the request carries the token, otherwise the server's 401.
  http.Response? _checkToken(http.Request request) {
    final header = request.headers['authorization'];
    if (header == null || !header.startsWith('Bearer ')) {
      return _json(401, {
        'detail': 'Not authenticated',
      }, headers: _bearerChallenge);
    }
    if (header != 'Bearer $accessToken') {
      return _json(401, {
        'detail': 'Could not validate credentials',
      }, headers: _bearerChallenge);
    }
    return null;
  }

  Future<http.Response> _list() async {
    if (listFailures.isNotEmpty) return _fail(listFailures.removeAt(0));
    // Like the server: at most 50 entries (the default limit); total counts
    // all of them.
    return _json(200, {
      'entries': entries.take(50).toList(),
      'total': entries.length,
    });
  }

  Future<http.Response> _getOne(String id) async {
    if (entryFailures.isNotEmpty) return _fail(entryFailures.removeAt(0));
    final number = int.tryParse(id);
    if (number == null) {
      return _validationError(
        'int_parsing',
        ['path', 'mood_id'],
        'Input should be a valid integer, unable to parse string as an '
            'integer',
      );
    }
    for (final entry in entries) {
      if (entry['id'] == number) return _json(200, entry);
    }
    return _json(404, {'detail': 'Mood entry not found'});
  }

  Future<http.Response> _create(http.Request request) async {
    if (createFailures.isNotEmpty) return _fail(createFailures.removeAt(0));
    final body = _jsonBody(request);
    final score = body is Map ? body['score'] : null;
    final note = body is Map ? body['note'] : null;
    if (score is! int || score < 1 || score > 10) {
      return _validationError('less_than_equal', [
        'body',
        'score',
      ], 'Input should be an integer from 1 to 10');
    }
    if (note != null && (note is! String || note.length > 2000)) {
      return _validationError('string_too_long', [
        'body',
        'note',
      ], 'String should have at most 2000 characters');
    }
    var newId = 1;
    for (final entry in entries) {
      final id = entry['id'] as int;
      if (id >= newId) newId = id + 1;
    }
    final entry = <String, Object?>{
      'id': newId,
      'client_id': '00000000-0000-4000-8000-${'$newId'.padLeft(12, '0')}',
      'revision': 1,
      'score': score,
      'note': note,
      'created_at': _now(),
    };
    entries.insert(0, entry); // newest first, like the server's list
    return _json(201, entry);
  }

  /// The answer for a planned failure.
  Future<http.Response> _fail(FakeFailure failure) async {
    switch (failure) {
      case FakeFailure.malformed:
        // JSON that stops in the middle, as if the connection were cut.
        return http.Response.bytes(
          utf8.encode('{"entries": [{"id": 5, "score": 8'),
          200,
          headers: _jsonType,
        );
      case FakeFailure.expiredToken:
        return _json(401, {
          'detail': 'Could not validate credentials',
        }, headers: _bearerChallenge);
      case FakeFailure.serverError:
        return _json(500, {'detail': 'Internal Server Error'});
      case FakeFailure.unavailable:
        return _json(503, {'detail': 'Service Unavailable'});
      case FakeFailure.network:
        throw http.ClientException('Connection reset (fake)');
      case FakeFailure.noAnswer:
        // A Future that never completes: the server never answers.
        return Completer<http.Response>().future;
    }
  }

  String _now() => _clock().toUtc().toIso8601String();

  Object? _jsonBody(http.Request request) {
    try {
      return jsonDecode(request.body);
    } on FormatException {
      return null;
    }
  }

  http.Response _validationError(
    String type,
    List<String> location,
    String message,
  ) {
    // Like FastAPI's 422; the real server also echoes the input.
    return _json(422, {
      'detail': [
        {'type': type, 'loc': location, 'msg': message},
      ],
    });
  }

  static const _jsonType = {'content-type': 'application/json'};
  static const _bearerChallenge = {'www-authenticate': 'Bearer'};

  http.Response _json(
    int status,
    Object? body, {
    Map<String, String> headers = const {},
  }) {
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {..._jsonType, ...headers},
    );
  }

  /// The demo scenarios of `lib/main_mock.dart`, chosen with
  /// `--dart-define=MOCK_SCENARIO=<name>`.
  static const scenarioNames = [
    'normal',
    'empty',
    'slow',
    'malformed-then-ok',
    'unavailable-then-ok',
    'server-error-then-ok',
    'no-answer-then-ok',
    'expired',
    'create-fails',
    'wrong-password',
    'offline',
  ];

  /// A fake set up for the scenario called [name] (see [scenarioNames]).
  static FakeMoodServer scenario(String name) {
    final server = switch (name) {
      'empty' => FakeMoodServer(entries: const []),
      'slow' => FakeMoodServer(delay: const Duration(seconds: 3)),
      'wrong-password' => FakeMoodServer(rejectLogins: true),
      'offline' => FakeMoodServer(offline: true),
      _ => FakeMoodServer(),
    };
    switch (name) {
      case 'malformed-then-ok':
        server.listFailures.add(FakeFailure.malformed);
      case 'unavailable-then-ok':
        server.listFailures.addAll([
          FakeFailure.unavailable,
          FakeFailure.unavailable,
        ]);
      case 'server-error-then-ok':
        server.listFailures.add(FakeFailure.serverError);
      case 'no-answer-then-ok':
        server.listFailures.add(FakeFailure.noAnswer);
      case 'expired':
        server.listFailures.add(FakeFailure.expiredToken);
      case 'create-fails':
        server.createFailures.add(FakeFailure.unavailable);
      case 'normal' || 'empty' || 'slow' || 'wrong-password' || 'offline':
        break;
      default:
        throw ArgumentError.value(
          name,
          'MOCK_SCENARIO',
          'Use one of: ${scenarioNames.join(', ')}',
        );
    }
    return server;
  }
}

/// A planned failure of the fake server.
enum FakeFailure {
  /// 200, but the body is broken JSON.
  malformed,

  /// 401 "Could not validate credentials": the token has expired.
  expiredToken,

  /// 500 Internal Server Error: a bug on the server.
  serverError,

  /// 503 Service Unavailable: the server is overloaded or restarting.
  unavailable,

  /// The connection fails; no answer arrives.
  network,

  /// The server never answers.
  noAnswer,
}

/// The fake's entries at the start, newest first, exactly as GET /moods
/// sends them: integer IDs, UTC times ending in Z, and the two fields added
/// for Lecture 7 (`client_id`, `revision`), which the app ignores.
///
/// Invented data, never real user data. The notes are those of the Lecture 5
/// sample entries, and the times are the same moments (19:45 in Kraków on
/// 23 October is 17:45 UTC).
const List<Map<String, Object?>> fakeServerEntries = [
  {
    'id': 5,
    'client_id': '6b0f4c1e-2d3a-4e5f-8a9b-000000000005',
    'revision': 1,
    'score': 8,
    'note': 'Finished the Dart lab early and went for a run.',
    'created_at': '2026-10-23T17:45:00Z',
  },
  {
    'id': 4,
    'client_id': '6b0f4c1e-2d3a-4e5f-8a9b-000000000004',
    'revision': 1,
    'score': 4,
    'note':
        'Tired after a long day: two lectures, a group project meeting, '
        'a lab that ran late and a tram that never seemed to arrive.',
    'created_at': '2026-10-22T19:10:00Z',
  },
  {
    'id': 3,
    'client_id': '6b0f4c1e-2d3a-4e5f-8a9b-000000000003',
    'revision': 1,
    'score': 6,
    'note': null,
    'created_at': '2026-10-21T16:30:00Z',
  },
  {
    'id': 2,
    'client_id': '6b0f4c1e-2d3a-4e5f-8a9b-000000000002',
    'revision': 1,
    'score': 9,
    'note': 'Weekend hike with friends.',
    'created_at': '2026-10-19T15:05:00Z',
  },
  {
    'id': 1,
    'client_id': '6b0f4c1e-2d3a-4e5f-8a9b-000000000001',
    'revision': 1,
    'score': 7,
    'note': 'Productive morning in the library.',
    'created_at': '2026-10-18T09:20:00Z',
  },
];
