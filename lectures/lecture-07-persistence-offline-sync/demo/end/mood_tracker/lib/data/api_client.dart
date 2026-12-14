import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/api_exceptions.dart';

/// Sends requests to mood-tracker-api and turns its answers into Dart values
/// or [ApiException]s. The contract is in `mood-tracker-api/README.md` and on
/// the server's /docs page.
///
/// The [http.Client] is injected: the app passes a real one, tests and the
/// demo without a server pass a fake one. [ApiClient] never closes it,
/// because it does not own it; whoever created the client closes it.
class ApiClient {
  ApiClient(
    this._http, {
    required this.baseUrl,
    this.timeout = const Duration(seconds: 10),
  });

  final http.Client _http;

  /// The server's root, for example `http://localhost:8000`.
  final String baseUrl;

  /// How long the app waits for an answer before it gives up.
  final Duration timeout;

  /// POST /auth/login. Returns the access token.
  ///
  /// The body is an OAuth2 password form, not JSON:
  /// `username=<email>&password=<password>`. Given a Map, package:http sends
  /// exactly that, as `application/x-www-form-urlencoded`.
  Future<String> logIn({
    required String email,
    required String password,
  }) async {
    final response = await _send(
      _http.post(
        _url('/auth/login'),
        body: {'username': email, 'password': password},
      ),
    );
    // Here a 401 means a wrong email or password, not an expired session.
    if (response.statusCode == 401) {
      throw LoginFailedException(
        _errorDetail(response) ?? 'Incorrect email or password',
      );
    }
    final json = _decode(response);
    // The answer also holds a refresh token and the token type. Lecture 6
    // keeps only the access token, and only in memory.
    if (json case {'access_token': String token}) return token;
    throw const MalformedResponseException('no access_token in the answer');
  }

  /// POST /auth/register. The answer (201) is the new user without a token,
  /// so the app logs in afterwards.
  Future<void> register({
    required String email,
    required String username,
    required String password,
  }) async {
    final response = await _send(
      _http.post(
        _url('/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'username': username,
          'password': password,
        }),
      ),
    );
    _decode(response);
  }

  /// GET /auth/me: the ID of the user the access token belongs to. The app
  /// stores it as the owner of the entries recorded while signed in.
  Future<int> fetchUserId({required String accessToken}) async {
    final json = await getJson('/auth/me', accessToken: accessToken);
    if (json case {'id': int id}) return id;
    throw const MalformedResponseException('no user id in /auth/me');
  }

  /// GET [path] with the access token; returns the decoded JSON body.
  Future<Object?> getJson(String path, {required String accessToken}) async {
    final response = await _send(
      _http.get(_url(path), headers: _authorization(accessToken)),
    );
    return _decode(response);
  }

  /// POST [body] as JSON to [path] with the access token; returns the
  /// decoded JSON body of the answer.
  Future<Object?> postJson(
    String path,
    Object? body, {
    required String accessToken,
  }) async {
    final response = await _send(
      _http.post(
        _url(path),
        headers: {
          ..._authorization(accessToken),
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      ),
    );
    return _decode(response);
  }

  /// PUT [body] as JSON to [path] with the access token; returns the
  /// decoded JSON body of the answer.
  Future<Object?> putJson(
    String path,
    Object? body, {
    required String accessToken,
  }) async {
    final response = await _send(
      _http.put(
        _url(path),
        headers: {
          ..._authorization(accessToken),
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      ),
    );
    return _decode(response);
  }

  /// The header that proves who is asking. The token travels only here and
  /// is never printed or logged.
  Map<String, String> _authorization(String accessToken) => {
    'Authorization': 'Bearer $accessToken',
  };

  Uri _url(String path) => Uri.parse('$baseUrl$path');

  /// Waits for the answer to a request that is already on its way, at most
  /// [timeout].
  ///
  /// A connection that fails before any answer arrives becomes a
  /// [NetworkException]; no answer in time becomes an [ApiTimeoutException].
  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      // timeout only stops the waiting. It does not cancel the request: the
      // server may still receive it and act on it. (package:http can abort
      // a request with an AbortableRequest since version 1.5.0; this app
      // does not need that.)
      return await request.timeout(timeout);
    } on TimeoutException {
      throw ApiTimeoutException(timeout);
    } on http.ClientException {
      throw const NetworkException();
    }
  }

  /// The JSON body of a successful answer, or the matching [ApiException].
  Object? _decode(http.Response response) {
    final status = response.statusCode;
    if (status >= 200 && status < 300) {
      try {
        // The API always sends UTF-8. Decoding the bytes ourselves keeps
        // letters such as ą correct, whatever the headers say.
        return jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        throw const MalformedResponseException('the body is not JSON');
      }
    }
    if (status == 401) {
      throw UnauthorizedException(_errorDetail(response) ?? '');
    }
    if (status == 404) throw const NotFoundException();
    if (status == 409) {
      final json = _tryDecode(response);
      throw ConflictException(json is Map ? json['detail'] : null);
    }
    if (status == 400 || status == 422) {
      throw RejectedRequestException(
        _errorDetail(response) ?? 'The server rejected the request.',
        statusCode: status,
        errorTypes: _errorTypes(response),
      );
    }
    if (status >= 500) throw ServerException(status);
    throw ApiException('Unexpected answer from the server ($status).');
  }

  /// The server's explanation of an error, if it gave one.
  ///
  /// Errors raised by the routes have a string `detail`; validation errors
  /// (422) have a list of problems, each with a `msg`. A 422 item also
  /// repeats the rejected `input`, which may be a password, so the app never
  /// shows or logs it.
  String? _errorDetail(http.Response response) {
    final json = _tryDecode(response);
    if (json case {'detail': String detail}) return detail;
    if (json case {'detail': [{'msg': String message}, ...]}) return message;
    return null;
  }

  /// The `type` of every problem in a 422 answer, such as `int_parsing`.
  List<String> _errorTypes(http.Response response) {
    final json = _tryDecode(response);
    if (json case {'detail': List<Object?> problems}) {
      return [
        for (final problem in problems)
          if (problem case {'type': String type}) type,
      ];
    }
    return const [];
  }

  Object? _tryDecode(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      return null;
    }
  }
}
