// This file talks to a REAL mood-tracker-api, unlike every other test here,
// which use FakeMoodServer. It is skipped unless a server address is given:
//
//   flutter test test/real_server_test.dart --dart-define-from-file=config/dev.json
//
// Start the server first (mood-tracker-api/README.md, "Setup"). Each run
// registers a new synthetic account with an invented address ending in
// @example.com and a password made up on the spot, so no password is stored
// anywhere. Delete the server's database file to clean up (README,
// "Database schema changes").

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mood_tracker/data/api_client.dart';
import 'package:mood_tracker/data/api_config.dart';
import 'package:mood_tracker/data/api_mood_repository.dart';
import 'package:mood_tracker/models/api_exceptions.dart';

void main() {
  group('against the real server at $apiBaseUrl', () {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final email = 'l06-check-$stamp@example.com';
    final password = 'synthetic-$stamp';
    late http.Client client;
    late ApiClient api;
    late String token;

    setUpAll(() async {
      client = http.Client();
      api = ApiClient(client, baseUrl: apiBaseUrl);
      await api.register(
        email: email,
        username: 'l06check$stamp',
        password: password,
      );
      token = await api.logIn(email: email, password: password);
    });
    tearDownAll(() => client.close());

    test('a new entry comes back with a server ID and a UTC time', () async {
      final repository = ApiMoodRepository(api, accessToken: token);
      expect(await repository.getAll(), isEmpty); // a brand-new account

      final created = await repository.add(score: 7, note: 'L06 check');

      expect(isServerId(created.id), isTrue);
      expect(created.createdAt.isUtc, isTrue);
      final listed = await repository.getAll();
      expect(listed.single.id, created.id);
      expect(listed.single.createdAt, created.createdAt);
      expect((await repository.getById(created.id))?.note, 'L06 check');
    });

    test('an unknown numeric ID is not found (404)', () async {
      final repository = ApiMoodRepository(api, accessToken: token);
      expect(await repository.getById('999999999'), isNull);
    });

    test('the server answers a non-numeric ID with 422 int_parsing', () {
      // The app never sends such an ID; this shows what the server would do.
      expect(
        api.getJson('/moods/abc', accessToken: token),
        throwsA(
          isA<RejectedRequestException>().having(
            (failure) => failure.errorTypes,
            'errorTypes',
            contains('int_parsing'),
          ),
        ),
      );
    });

    test('a token the server never issued gets 401', () {
      final repository = ApiMoodRepository(api, accessToken: 'not-a-token');
      expect(
        repository.getAll(),
        throwsA(
          isA<UnauthorizedException>().having(
            (failure) => failure.detail,
            'detail',
            'Could not validate credentials',
          ),
        ),
      );
    });

    test('no token at all gets the other 401', () async {
      // Sent by hand: the app itself never sends /moods without a token.
      final response = await client.get(Uri.parse('$apiBaseUrl/moods'));
      expect(response.statusCode, 401);
      expect(response.body, contains('Not authenticated'));
    });

    test('a wrong password is a login error', () {
      expect(
        api.logIn(email: email, password: 'wrong-$stamp'),
        throwsA(isA<LoginFailedException>()),
      );
    });

    test('a password over 72 bytes is rejected with 422', () {
      expect(
        api.register(
          email: 'l06-long-$stamp@example.com',
          username: 'l06long$stamp',
          password: 'ą' * 37, // 74 bytes in UTF-8
        ),
        throwsA(
          isA<RejectedRequestException>().having(
            (failure) => failure.errorTypes,
            'errorTypes',
            contains('password_too_long'),
          ),
        ),
      );
    });
  }, skip: apiBaseUrl.isEmpty ? 'needs --dart-define-from-file' : false);
}
