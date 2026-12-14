import '../models/api_exceptions.dart';
import '../models/mood_entry.dart';
import 'api_client.dart';
import 'mood_repository.dart';

/// A [MoodRepository] that keeps the entries on mood-tracker-api.
///
/// It receives the access token of the signed-in user through its
/// constructor; `moodRepositoryProvider` creates a new repository whenever
/// the session changes. When the server refuses the token (401), it calls
/// [onUnauthorized].
///
/// IDs: the server gives each entry an integer ID, such as 7. The app keeps
/// it as the String '7' in [MoodEntry.id], the type Lecture 5 introduced, so
/// routes stay `/entries/7`. To ask the server, the String goes back into the
/// path unchanged: `/moods/7`.
class ApiMoodRepository implements MoodRepository {
  ApiMoodRepository(
    this._api, {
    required this.accessToken,
    this.onUnauthorized,
  });

  final ApiClient _api;

  /// The signed-in user's access token, `null` while nobody is signed in.
  /// Never print or log it.
  final String? accessToken;

  /// Called with the refused token when the server answers 401 to any
  /// /moods request: the token has expired or is no longer valid, so the
  /// session must end.
  final void Function(String token)? onUnauthorized;

  @override
  Future<List<MoodEntry>> getAll() async {
    // GET /moods answers {"entries": [...], "total": n}, newest first, at
    // most 50 entries (the server's default page size).
    final json = await _withToken(
      (token) => _api.getJson('/moods', accessToken: token),
    );
    return decodeEntryList(json);
  }

  @override
  Future<MoodEntry?> getById(String id) async {
    // An ID that the server cannot have, such as an old link to
    // /entries/sample-4, is not found: no request is sent.
    if (!isServerId(id)) return null;
    try {
      final json = await _withToken(
        (token) => _api.getJson('/moods/$id', accessToken: token),
      );
      return decodeEntry(json);
    } on NotFoundException {
      return null;
    } on RejectedRequestException catch (failure) {
      // If a non-numeric ID ever reaches the server, it answers 422 with
      // the error type int_parsing. That also means: no such entry.
      if (failure.errorTypes.contains('int_parsing')) return null;
      rethrow;
    }
  }

  @override
  Future<MoodEntry> add({required int score, String? note}) async {
    final json = await _withToken(
      (token) => _api.postJson('/moods', {
        'score': score,
        'note': note,
      }, accessToken: token),
    );
    return decodeEntry(json);
  }

  /// The access token, or an [UnauthorizedException] without sending
  /// anything when nobody is signed in: the server would only answer 401.
  String _token() {
    final token = accessToken;
    if (token == null) throw const UnauthorizedException('Not signed in');
    return token;
  }

  /// Sends one request with the access token. Every /moods request passes
  /// here, so a 401 is handled in one place: [onUnauthorized] ends the
  /// session, and the exception still reaches the caller. A 401 is never
  /// retried: the same token would be refused again.
  Future<Object?> _withToken(
    Future<Object?> Function(String token) request,
  ) async {
    final token = _token();
    try {
      return await request(token);
    } on UnauthorizedException {
      onUnauthorized?.call(token);
      rethrow;
    }
  }
}

/// Whether [id] can be the ID of an entry on the server: the decimal form of
/// a positive integer, exactly as the app writes it ('7', not '07', '+7' or
/// 'sample-4').
bool isServerId(String id) {
  final number = int.tryParse(id);
  return number != null && number > 0 && '$number' == id;
}

/// The entries in the body of GET /moods, in the order the server sent them.
List<MoodEntry> decodeEntryList(Object? json) {
  if (json case {'entries': List<Object?> entries, 'total': int _}) {
    return [for (final entry in entries) decodeEntry(entry)];
  }
  throw const MalformedResponseException('not {"entries": [...], "total": n}');
}

/// One entry as the server sends it:
/// `{"id": 7, "score": 8, "note": "...", "created_at": "2026-12-07T23:29:24Z"}`.
///
/// Fields the app does not use, such as `client_id` and `revision` (added to
/// the server for Lecture 7), are ignored. Anything else that does not match
/// is malformed: the app never guesses a missing value.
MoodEntry decodeEntry(Object? json) {
  return switch (json) {
    {
      'id': int id,
      'score': int score,
      'note': String? note,
      'created_at': String createdAt,
    }
        when score >= 1 && score <= 10 =>
      MoodEntry(
        id: '$id',
        score: score,
        note: note,
        createdAt: _parseUtc(createdAt),
      ),
    _ => throw const MalformedResponseException('not a valid entry'),
  };
}

/// Parses a server time. The server always ends it with Z (UTC), and
/// DateTime.parse then returns a UTC DateTime. The app keeps it in UTC and
/// converts it to local time only for display (formatEntryTime).
DateTime _parseUtc(String text) {
  final time = DateTime.tryParse(text);
  // Without Z or an offset, DateTime.parse would read the time as local
  // time and silently shift it.
  if (time == null || !time.isUtc) {
    throw const MalformedResponseException('created_at is not a UTC time');
  }
  return time;
}
