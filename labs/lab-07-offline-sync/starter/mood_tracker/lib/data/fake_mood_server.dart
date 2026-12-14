import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uuid/uuid.dart';

/// A CONTROLLED SUBSTITUTE for mood-tracker-api, not the real server.
///
/// It answers the requests of the app with the JSON shapes documented in
/// `mood-tracker-api/README.md`, from memory, without a network: the tests
/// use it, and so does the demo without a server (`lib/main_mock.dart`).
/// Passing checks against it show that the app handles these answers; they
/// do not show that the app works with the real server.
/// `test/fake_server_contract_test.dart` runs the same contract scenarios
/// against this fake and, when given a server address, against the real
/// server.
///
/// What it answers:
/// - `POST /auth/register` (JSON): 201 with the new user, 400 for a taken
///   email, 422 for a password over 72 bytes.
/// - `POST /auth/login` (form): a registered email logs in as that user; any
///   other email logs in as the demo user ([demoUserId], token
///   [accessToken]). Passwords are not checked; [rejectLogins] refuses every
///   login with 401.
/// - `GET /auth/me`, and on `/moods`: `GET` (list), `POST`, `GET`, `PUT` and
///   `DELETE /moods/{id}`, and the sync route
///   `PUT /moods/by-client-id/{client_id}` with the server's processing
///   order (README, "Offline sync"). They need the header
///   `Authorization: Bearer <token>`, else 401 with the server's two
///   messages.
///
/// The sync route is in `_sync` and `_applySync`, in the server's processing
/// order; the rest is the Lecture 6 routes, accounts, the demo scenarios
/// ([playScenario]) and the demo's saved state ([exportState]).
///
/// Failures are planned in advance ([syncFailures], [createFailures],
/// [listFailures]), so every run gives the same result. Of the server's
/// validation it checks what the app and the contract tests rely on.
class FakeMoodServer {
  FakeMoodServer({
    List<Map<String, Object?>> entries = fakeServerEntries,
    this.offline = false,
    this.rejectLogins = false,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _users.add(
      _FakeUser(
        id: demoUserId,
        email: 'student@example.com',
        username: 'student',
        token: accessToken,
        createdAt: DateTime.utc(2026, 10, 1, 8),
      ),
    );
    for (final json in entries) {
      _entries.add(_FakeEntry.fromApiJson(json, userId: demoUserId));
    }
  }

  /// The demo user: every unknown email logs in as this user.
  static const demoUserId = 1;

  /// The demo user's token. Synthetic: only this fake accepts it.
  static const accessToken = 'fake-access-token';

  /// Every request fails as if the network were down.
  bool offline;

  /// Every login fails with 401 "Incorrect email or password".
  bool rejectLogins;

  /// How long the fake waits before answering a sync request, AFTER it has
  /// applied the operation: time to edit an entry while it is being sent,
  /// or to stop the app in the middle of a send.
  Duration syncAnswerDelay = Duration.zero;

  /// How the next sync requests (`PUT /moods/by-client-id/...`) fail, used
  /// up one per request. Applied after the token and the body were checked.
  final List<FakeFailure> syncFailures = [];

  /// The same for `POST /moods`.
  final List<FakeFailure> createFailures = [];

  /// The same for `GET /moods`.
  final List<FakeFailure> listFailures = [];

  /// Every request received, in order, as method and path, for example
  /// `PUT /moods/by-client-id/<uuid>`. Headers are not kept, so no token is
  /// ever recorded.
  final List<String> requests = [];

  /// Called after every change of the stored data, before the answer is
  /// sent. `lib/main_mock.dart` saves the fake's state here, so the demo
  /// server keeps its entries when the app is restarted.
  Future<void> Function()? onChanged;

  final DateTime Function() _clock;
  final _users = <_FakeUser>[];
  final _entries = <_FakeEntry>[];

  /// Stored acknowledgements, keyed by `'<user id> <operation id>'`.
  final _acknowledgements = <String, _StoredAnswer>{};

  /// An [http.Client] that sends every request to this fake.
  late final http.Client client = MockClient(handle);

  /// The entries of user [userId], newest first, as `GET /moods` sends them.
  List<Map<String, Object?>> entriesOf(int userId) => [
    for (final entry in _sortedEntriesOf(userId)) entry.toApiJson(),
  ];

  /// How many stored acknowledgements user [userId] has.
  int acknowledgementCount(int userId) =>
      _acknowledgements.keys.where((key) => key.startsWith('$userId ')).length;

  /// Imitates another device (or the web): replaces the score and note of the
  /// entry [clientId] of user [userId] and increases its revision, as
  /// `PUT /moods/{id}` does. A sync update based on the older revision then
  /// gets 409.
  Future<void> changeOnAnotherDevice(
    int userId,
    String clientId, {
    required int score,
    String? note,
  }) async {
    final entry = _findByClientId(userId, clientId)!;
    entry
      ..score = score
      ..note = note
      ..revision += 1
      ..lastOperationId = null;
    await _changed();
  }

  /// Answers one request, the way the server would.
  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    requests.add('${request.method} $path');
    if (offline) {
      throw http.ClientException('Connection refused (fake)', request.url);
    }

    if (request.method == 'POST' && path == '/auth/login') {
      return _logIn(request);
    }
    if (request.method == 'POST' && path == '/auth/register') {
      return _register(request);
    }
    if (path == '/auth/me' || path == '/moods' || path.startsWith('/moods/')) {
      if (path.startsWith('/moods/by-client-id/') &&
          request.method == 'PUT' &&
          _jsonBody(request) == _notJson) {
        // FastAPI reads the body before it checks the token.
        return _validationError('json_invalid', ['body'], 'JSON decode error');
      }
      final user = _authenticate(request);
      if (user is http.Response) return user;
      user as _FakeUser;
      if (path == '/auth/me') {
        return request.method == 'GET' ? _json(200, user.toJson()) : _notFound;
      }
      if (path.startsWith('/moods/by-client-id/') && request.method == 'PUT') {
        return _sync(
          user,
          path.substring('/moods/by-client-id/'.length),
          request,
        );
      }
      if (path == '/moods') {
        if (request.method == 'GET') return _list(user);
        if (request.method == 'POST') return _create(user, request);
      } else {
        final id = path.substring('/moods/'.length);
        switch (request.method) {
          case 'GET':
            return _withEntry(
              user,
              id,
              (entry) => _json(200, entry.toApiJson()),
            );
          case 'PUT':
            return _withEntry(user, id, (entry) => _replace(entry, request));
          case 'DELETE':
            return _withEntry(user, id, (entry) => _delete(entry));
        }
      }
    }
    return _notFound;
  }

  // ---------------------------------------------------------------------
  // Accounts
  // ---------------------------------------------------------------------

  http.Response _logIn(http.Request request) {
    final isForm =
        request.headers['content-type']?.startsWith(
          'application/x-www-form-urlencoded',
        ) ??
        false;
    final fields = isForm ? request.bodyFields : const <String, String>{};
    final email = fields['username'];
    if (email == null || fields['password'] == null) {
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
    final user = _users.firstWhere(
      (user) => user.email == email,
      orElse: () => _users.first,
    );
    return _json(200, {
      'access_token': user.token,
      'refresh_token': 'fake-refresh-token',
      'token_type': 'bearer',
    });
  }

  Future<http.Response> _register(http.Request request) async {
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
      if (_users.any((user) => user.email == email)) {
        return _json(400, {'detail': 'Email already registered'});
      }
      final id = _users.last.id + 1;
      final user = _FakeUser(
        id: id,
        email: email,
        username: username,
        token: '$accessToken-$id',
        createdAt: _clock().toUtc(),
      );
      _users.add(user);
      await _changed();
      return _json(201, user.toJson());
    }
    return _validationError('missing', ['body'], 'Field required');
  }

  /// The user of the request's token, or the server's 401.
  Object _authenticate(http.Request request) {
    final header = request.headers['authorization'];
    if (header == null || !header.startsWith('Bearer ')) {
      return _json(401, {
        'detail': 'Not authenticated',
      }, headers: _bearerChallenge);
    }
    final token = header.substring('Bearer '.length);
    for (final user in _users) {
      if (user.token == token) return user;
    }
    return _json(401, {
      'detail': 'Could not validate credentials',
    }, headers: _bearerChallenge);
  }

  // ---------------------------------------------------------------------
  // The routes of Lecture 6, extended with client_id and revision
  // ---------------------------------------------------------------------

  Future<http.Response> _list(_FakeUser user) async {
    if (listFailures.isNotEmpty) return _fail(listFailures.removeAt(0));
    final entries = _sortedEntriesOf(user.id);
    // Like the server: at most 50 entries (the default limit); total counts
    // all of them.
    return _json(200, {
      'entries': [for (final entry in entries.take(50)) entry.toApiJson()],
      'total': entries.length,
    });
  }

  Future<http.Response> _create(_FakeUser user, http.Request request) async {
    if (createFailures.isNotEmpty) return _fail(createFailures.removeAt(0));
    final body = _jsonBody(request);
    final invalid = _checkScoreAndNote(body);
    if (invalid != null) return invalid;
    body as Map<String, Object?>;
    final entry = _FakeEntry(
      userId: user.id,
      id: _nextEntryId(),
      clientId: const Uuid().v4(),
      revision: 1,
      lastOperationId: null,
      score: body['score']! as int,
      note: body['note'] as String?,
      createdAt: _clock().toUtc(),
    );
    _entries.add(entry);
    await _changed();
    return _json(201, entry.toApiJson());
  }

  Future<http.Response> _replace(_FakeEntry entry, http.Request request) async {
    final body = _jsonBody(request);
    final invalid = _checkScoreAndNote(body);
    if (invalid != null) return invalid;
    body as Map<String, Object?>;
    entry
      ..score = body['score']! as int
      ..note = body['note'] as String?
      ..revision += 1
      ..lastOperationId = null;
    await _changed();
    return _json(200, entry.toApiJson());
  }

  Future<http.Response> _delete(_FakeEntry entry) async {
    // Like the server: the stored acknowledgements stay.
    _entries.remove(entry);
    await _changed();
    return http.Response('', 204);
  }

  Future<http.Response> _withEntry(
    _FakeUser user,
    String id,
    FutureOr<http.Response> Function(_FakeEntry entry) action,
  ) async {
    final number = int.tryParse(id);
    if (number == null) {
      return _validationError(
        'int_parsing',
        ['path', 'mood_id'],
        'Input should be a valid integer, unable to parse string as an '
            'integer',
      );
    }
    for (final entry in _entries) {
      // Another user's entry is "not found", as on the server.
      if (entry.id == number && entry.userId == user.id) return action(entry);
    }
    return _json(404, {'detail': 'Mood entry not found'});
  }

  // ---------------------------------------------------------------------
  // The sync route, in the server's processing order
  // ---------------------------------------------------------------------

  Future<http.Response> _sync(
    _FakeUser user,
    String rawClientId,
    http.Request request,
  ) async {
    // Step 1 (authenticate) is done. Step 2: validate the path and body.
    final clientId = _canonicalUuid(rawClientId);
    if (clientId == null) {
      return _validationError('uuid_parsing', [
        'path',
        'client_id',
      ], 'Input should be a valid UUID');
    }
    final body = _jsonBody(request);
    final operation = _SyncOperation.validate(body);
    if (operation is http.Response) return operation;
    operation as _SyncOperation;

    if (syncFailures.isNotEmpty) {
      final failure = syncFailures.removeAt(0);
      if (failure != FakeFailure.noAnswerAfterApply) return _fail(failure);
      // The server applies the operation, but its answer never arrives.
      await _applySync(user, clientId, operation);
      return Completer<http.Response>().future;
    }
    final answer = await _applySync(user, clientId, operation);
    if (syncAnswerDelay > Duration.zero) {
      await Future<void>.delayed(syncAnswerDelay);
    }
    return http.Response.bytes(
      utf8.encode(answer.body),
      answer.status,
      headers: _jsonType,
    );
  }

  /// Steps 3 to 7 for an authenticated user and a valid body.
  Future<_StoredAnswer> _applySync(
    _FakeUser user,
    String clientId,
    _SyncOperation operation,
  ) async {
    // Step 3: an operation this user has already sent gets its stored
    // answer, and nothing changes.
    final key = '${user.id} ${operation.operationId}';
    final stored = _acknowledgements[key];
    if (stored != null) return stored;

    // Step 4: look up the entry of THIS user.
    final entry = _findByClientId(user.id, clientId);
    final int status;
    final _FakeEntry applied;
    if (entry == null) {
      // Step 5.
      if (operation.baseRevision != null) {
        return _StoredAnswer(
          404,
          jsonEncode({'detail': 'Mood entry not found'}),
        );
      }
      applied = _FakeEntry(
        userId: user.id,
        id: _nextEntryId(),
        clientId: clientId,
        revision: 1,
        lastOperationId: operation.operationId,
        score: operation.score,
        note: operation.note,
        // Validation made sure a create has it: the client's time.
        createdAt: operation.createdAt!,
      );
      _entries.add(applied);
      status = 201;
    } else if (operation.baseRevision == entry.revision) {
      // Step 6: created_at never changes.
      entry
        ..score = operation.score
        ..note = operation.note
        ..revision += 1
        ..lastOperationId = operation.operationId;
      applied = entry;
      status = 200;
    } else {
      // Step 7: nothing is applied, and nothing is stored.
      return _StoredAnswer(
        409,
        jsonEncode({
          'detail': {
            'code': 'revision_conflict',
            'server_entry': entry.toSyncJson(),
          },
        }),
      );
    }
    // The change and its acknowledgement are stored together.
    final answer = _StoredAnswer(status, jsonEncode(applied.toSyncJson()));
    _acknowledgements[key] = answer;
    await _changed();
    return answer;
  }

  // ---------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------

  List<_FakeEntry> _sortedEntriesOf(int userId) =>
      _entries.where((entry) => entry.userId == userId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  _FakeEntry? _findByClientId(int userId, String clientId) {
    for (final entry in _entries) {
      if (entry.userId == userId && entry.clientId == clientId) return entry;
    }
    return null;
  }

  int _nextEntryId() {
    var next = 1;
    for (final entry in _entries) {
      if (entry.id >= next) next = entry.id + 1;
    }
    return next;
  }

  Future<void> _changed() async => onChanged?.call();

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
      case FakeFailure.noAnswer || FakeFailure.noAnswerAfterApply:
        // A Future that never completes: the server never answers.
        return Completer<http.Response>().future;
    }
  }

  http.Response? _checkScoreAndNote(Object? body) {
    if (body is! Map<String, Object?>) {
      return _validationError('model_attributes_type', [
        'body',
      ], 'Input should be a valid dictionary');
    }
    final scoreProblem = _scoreProblem(body);
    if (scoreProblem != null) return scoreProblem;
    return _noteProblem(body);
  }

  /// FastAPI's 422 body.
  static Map<String, Object?> _validationBody(
    String type,
    List<String> location,
    String message,
  ) => {
    'detail': [
      {'type': type, 'loc': location, 'msg': message},
    ],
  };

  static http.Response _validationError(
    String type,
    List<String> location,
    String message,
  ) => _json(422, _validationBody(type, location, message));

  static final _notFound = _json(404, {'detail': 'Not Found'});
  static const _jsonType = {'content-type': 'application/json'};
  static const _bearerChallenge = {'www-authenticate': 'Bearer'};

  static http.Response _json(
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

  // ---------------------------------------------------------------------
  // State, for the demo (lib/main_mock.dart) to keep across restarts
  // ---------------------------------------------------------------------

  /// Everything the fake has stored, as JSON-encodable values.
  Map<String, Object?> exportState() => {
    'users': [for (final user in _users) user.toState()],
    'entries': [for (final entry in _entries) entry.toState()],
    'acknowledgements': {
      for (final MapEntry(:key, :value) in _acknowledgements.entries)
        key: {'status': value.status, 'body': value.body},
    },
  };

  /// Replaces everything stored with [state] from [exportState].
  void importState(Map<String, Object?> state) {
    _users
      ..clear()
      ..addAll([
        for (final user in state['users']! as List<Object?>)
          _FakeUser.fromState(user! as Map<String, Object?>),
      ]);
    _entries
      ..clear()
      ..addAll([
        for (final entry in state['entries']! as List<Object?>)
          _FakeEntry.fromState(entry! as Map<String, Object?>),
      ]);
    _acknowledgements
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value)
            in (state['acknowledgements']! as Map<String, Object?>).entries)
          key: _StoredAnswer.fromState(value! as Map<String, Object?>),
      });
  }

  // ---------------------------------------------------------------------
  // Demo scenarios
  // ---------------------------------------------------------------------

  /// The demo scenarios of `lib/main_mock.dart`, chosen with
  /// `--dart-define=MOCK_SCENARIO=<name>`.
  static const scenarioNames = [
    'normal',
    'offline',
    'slow-sync',
    'timeout-after-commit',
    'expired-on-sync',
    'server-error-on-sync',
    'conflict',
    'wrong-password',
    'lab',
  ];

  /// Sets up the scenario called [name] (see [scenarioNames]) on this fake.
  Future<void> playScenario(String name) async {
    switch (name) {
      case 'normal':
        break;
      case 'offline':
        // Every request fails; recording entries still works, signing in
        // and syncing do not.
        offline = true;
      case 'slow-sync':
        // Each sync answer arrives 8 seconds after the server has applied
        // the operation (the app waits at most 10 seconds).
        syncAnswerDelay = const Duration(seconds: 8);
      case 'timeout-after-commit':
        // The first sync request is applied, but its answer never arrives:
        // the app times out after 10 seconds. Sync again: the stored
        // acknowledgement comes back, and the server keeps one entry.
        syncFailures.add(FakeFailure.noAnswerAfterApply);
      case 'expired-on-sync':
        // The first sync request gets 401, as if the token had expired.
        syncFailures.add(FakeFailure.expiredToken);
      case 'server-error-on-sync':
        // The first sync request gets 503.
        syncFailures.add(FakeFailure.unavailable);
      case 'conflict':
        // Another device has changed the newest fixture entry on the
        // server: editing it here and syncing gets 409.
        final entry = _findByClientId(demoUserId, conflictEntryId);
        if (entry != null && entry.revision == 1) {
          await changeOnAnotherDevice(
            demoUserId,
            conflictEntryId,
            score: 3,
            note: 'Changed on another device.',
          );
        }
      case 'wrong-password':
        rejectLogins = true;
      case 'lab':
        // LAB 7 FIXTURE: every sync answer takes 3 seconds (time to tap
        // Retry again while a sync runs); the first sync request is applied
        // but never answered (the app times out after 10 s). For editing an
        // entry during a send, use slow-sync (8 seconds).
        syncAnswerDelay = const Duration(seconds: 3);
        syncFailures.add(FakeFailure.noAnswerAfterApply);
      default:
        throw ArgumentError.value(
          name,
          'MOCK_SCENARIO',
          'Use one of: ${scenarioNames.join(', ')}',
        );
    }
  }

  /// The entry that the `conflict` scenario changes on the server.
  static const conflictEntryId = '6b0f4c1e-2d3a-4e5f-8a9b-000000000005';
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

  /// The server never answers, and applies nothing.
  noAnswer,

  /// Sync route only: the server applies the operation and stores its
  /// acknowledgement, but the answer never arrives (the app times out).
  noAnswerAfterApply,
}

/// The canonical form of a UUID (lower case, with hyphens), or `null` when
/// [text] is not a UUID. The server accepts upper case and the form without
/// hyphens too.
String? _canonicalUuid(Object? text) {
  if (text is! String) return null;
  final hex = text.toLowerCase().replaceAll('-', '');
  final hyphenated = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );
  if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(hex)) return null;
  if (text.contains('-') && !hyphenated.hasMatch(text.toLowerCase())) {
    return null;
  }
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// A UTC time as the server writes it: ISO 8601 with Z, and fractional
/// seconds only when they are not zero.
String _formatUtc(DateTime time) {
  final utc = time.toUtc();
  String two(int value) => value.toString().padLeft(2, '0');
  final seconds =
      '${utc.year.toString().padLeft(4, '0')}-${two(utc.month)}-${two(utc.day)}'
      'T${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}';
  final micros = utc.millisecond * 1000 + utc.microsecond;
  return micros == 0
      ? '${seconds}Z'
      : '$seconds.${micros.toString().padLeft(6, '0')}Z';
}

/// The reason the body cannot be parsed as JSON.
const _notJson = Object();

Object? _jsonBody(http.Request request) {
  try {
    return jsonDecode(request.body);
  } on FormatException {
    return _notJson;
  }
}

/// The score problem of [body], FastAPI style, or `null`.
http.Response? _scoreProblem(Map<String, Object?> body) {
  if (!body.containsKey('score')) {
    return FakeMoodServer._validationError('missing', [
      'body',
      'score',
    ], 'Field required');
  }
  final score = body['score'];
  if (score is! int) {
    return FakeMoodServer._validationError('int_type', [
      'body',
      'score',
    ], 'Input should be a valid integer');
  }
  if (score < 1) {
    return FakeMoodServer._validationError('greater_than_equal', [
      'body',
      'score',
    ], 'Input should be greater than or equal to 1');
  }
  if (score > 10) {
    return FakeMoodServer._validationError('less_than_equal', [
      'body',
      'score',
    ], 'Input should be less than or equal to 10');
  }
  return null;
}

/// The note problem of [body], or `null`. The server counts characters
/// (code points), so emoji count once.
http.Response? _noteProblem(Map<String, Object?> body) {
  final note = body['note'];
  if (note != null && (note is! String || note.runes.length > 2000)) {
    return FakeMoodServer._validationError('string_too_long', [
      'body',
      'note',
    ], 'String should have at most 2000 characters');
  }
  return null;
}

/// A validated body of the sync route.
class _SyncOperation {
  _SyncOperation({
    required this.operationId,
    required this.baseRevision,
    required this.score,
    required this.note,
    required this.createdAt,
  });

  final String operationId;
  final int? baseRevision;
  final int score;
  final String? note;
  final DateTime? createdAt;

  /// The operation in [body], or the server's 422.
  static Object validate(Object? body) {
    if (body is! Map<String, Object?>) {
      return FakeMoodServer._validationError('model_attributes_type', [
        'body',
      ], 'Input should be a valid dictionary');
    }
    if (!body.containsKey('operation_id')) {
      return FakeMoodServer._validationError('missing', [
        'body',
        'operation_id',
      ], 'Field required');
    }
    final operationId = _canonicalUuid(body['operation_id']);
    if (operationId == null) {
      return FakeMoodServer._validationError('uuid_parsing', [
        'body',
        'operation_id',
      ], 'Input should be a valid UUID');
    }
    if (!body.containsKey('base_revision')) {
      return FakeMoodServer._validationError('missing', [
        'body',
        'base_revision',
      ], 'Field required');
    }
    final baseRevision = body['base_revision'];
    if (baseRevision != null && (baseRevision is! int || baseRevision < 1)) {
      return FakeMoodServer._validationError(
        baseRevision is int ? 'greater_than_equal' : 'int_parsing',
        ['body', 'base_revision'],
        'Input should be an integer of at least 1',
      );
    }
    final scoreProblem = _scoreProblem(body);
    if (scoreProblem != null) return scoreProblem;
    final noteProblem = _noteProblem(body);
    if (noteProblem != null) return noteProblem;
    DateTime? createdAt;
    if (body['created_at'] != null) {
      createdAt = _parseWithOffset(body['created_at']);
      if (createdAt == null) {
        return FakeMoodServer._validationError('datetime_without_offset', [
          'body',
          'created_at',
        ], 'Use an ISO 8601 date-time with Z or an offset');
      }
    }
    if (baseRevision == null && createdAt == null) {
      // A create needs the moment the user recorded the entry.
      return FakeMoodServer._validationError('missing', [
        'body',
        'created_at',
      ], 'Field required when base_revision is null (a create)');
    }
    return _SyncOperation(
      operationId: operationId,
      baseRevision: baseRevision as int?,
      score: body['score']! as int,
      note: body['note'] as String?,
      createdAt: createdAt,
    );
  }

  /// [value] as a UTC time, or `null` when it is not an ISO 8601 date-time
  /// with Z or an offset (a plain date, a time without an offset, a number).
  static DateTime? _parseWithOffset(Object? value) {
    if (value is! String) return null;
    final pattern = RegExp(
      r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:?\d{2})$',
    );
    if (!pattern.hasMatch(value)) return null;
    return DateTime.tryParse(value)?.toUtc();
  }
}

class _FakeUser {
  _FakeUser({
    required this.id,
    required this.email,
    required this.username,
    required this.token,
    required this.createdAt,
  });

  factory _FakeUser.fromState(Map<String, Object?> state) => _FakeUser(
    id: state['id']! as int,
    email: state['email']! as String,
    username: state['username']! as String,
    token: state['token']! as String,
    createdAt: DateTime.parse(state['created_at']! as String),
  );

  final int id;
  final String email;
  final String username;
  final String token;
  final DateTime createdAt;

  /// The user as `GET /auth/me` and `POST /auth/register` send it.
  Map<String, Object?> toJson() => {
    'id': id,
    'email': email,
    'username': username,
    'created_at': _formatUtc(createdAt),
  };

  Map<String, Object?> toState() => {...toJson(), 'token': token};
}

class _FakeEntry {
  _FakeEntry({
    required this.userId,
    required this.id,
    required this.clientId,
    required this.revision,
    required this.lastOperationId,
    required this.score,
    required this.note,
    required this.createdAt,
  });

  factory _FakeEntry.fromApiJson(
    Map<String, Object?> json, {
    required int userId,
  }) => _FakeEntry(
    userId: userId,
    id: json['id']! as int,
    clientId: json['client_id']! as String,
    revision: json['revision']! as int,
    lastOperationId: json['operation_id'] as String?,
    score: json['score']! as int,
    note: json['note'] as String?,
    createdAt: DateTime.parse(json['created_at']! as String),
  );

  factory _FakeEntry.fromState(Map<String, Object?> state) =>
      _FakeEntry.fromApiJson(state, userId: state['user_id']! as int);

  final int userId;
  final int id;
  final String clientId;
  int revision;
  String? lastOperationId;
  int score;
  String? note;
  final DateTime createdAt;

  /// As `GET /moods`, `POST /moods` and `PUT /moods/{id}` send it.
  Map<String, Object?> toApiJson() => {
    'id': id,
    'client_id': clientId,
    'revision': revision,
    'score': score,
    'note': note,
    'created_at': _formatUtc(createdAt),
  };

  /// As the sync route sends it: with the operation that produced this
  /// revision (`null` when it did not come from the sync route).
  Map<String, Object?> toSyncJson() => {
    'id': id,
    'client_id': clientId,
    'revision': revision,
    'operation_id': lastOperationId,
    'score': score,
    'note': note,
    'created_at': _formatUtc(createdAt),
  };

  Map<String, Object?> toState() => {...toSyncJson(), 'user_id': userId};
}

/// The status and exact body of an answer of the sync route.
class _StoredAnswer {
  const _StoredAnswer(this.status, this.body);

  _StoredAnswer.fromState(Map<String, Object?> state)
    : status = state['status']! as int,
      body = state['body']! as String;

  final int status;
  final String body;
}

/// The demo user's entries at the start, newest first, exactly as
/// `GET /moods` sends them: integer IDs, the client UUIDs, revision 1, UTC
/// times ending in Z.
///
/// Invented data, never real user data. The notes are those of the Lecture 5
/// sample entries, and the times are the same moments (19:45 in Kraków on
/// 23 October is 17:45 UTC). `lib/data/local_fixtures.dart` stores the same
/// five entries on the device as synced.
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
