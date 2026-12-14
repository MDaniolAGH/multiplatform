import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mood_tracker/data/api_client.dart';
import 'package:mood_tracker/models/api_exceptions.dart';

/// The answer of POST /auth/login, as in mood-tracker-api/README.md. The
/// tokens are invented.
http.Response tokenAnswer() => http.Response(
  '{"access_token": "token-abc", "refresh_token": "refresh-xyz", '
  '"token_type": "bearer"}',
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  test('logIn sends the OAuth2 form and returns the access token', () async {
    late http.Request sent;
    // A MockClient never touches the network: it hands every request to
    // this function and returns its answer.
    final client = MockClient((request) async {
      sent = request;
      return tokenAnswer();
    });
    final api = ApiClient(client, baseUrl: 'http://server.test');

    final token = await api.logIn(
      email: 'student@example.com',
      password: 'secret123',
    );

    expect(token, 'token-abc');
    expect(sent.method, 'POST');
    expect(sent.url.toString(), 'http://server.test/auth/login');
    // A form, not JSON; the field "username" holds the email.
    expect(
      sent.headers['content-type'],
      startsWith('application/x-www-form-urlencoded'),
    );
    expect(sent.bodyFields, {
      'username': 'student@example.com',
      'password': 'secret123',
    });
  });

  test('a wrong password is a login error, not an expired session', () {
    final client = MockClient(
      (request) async => http.Response(
        '{"detail": "Incorrect email or password"}',
        401,
        headers: {'content-type': 'application/json'},
      ),
    );
    final api = ApiClient(client, baseUrl: 'http://server.test');

    expect(
      api.logIn(email: 'student@example.com', password: 'wrong'),
      throwsA(
        isA<LoginFailedException>().having(
          (failure) => failure.message,
          'message',
          'Incorrect email or password',
        ),
      ),
    );
  });

  test('await pauses logIn, not the code that called it', () async {
    final events = <String>[];
    // The server's answer, held back until the test completes it.
    final answer = Completer<http.Response>();
    final client = MockClient((request) => answer.future);
    final api = ApiClient(client, baseUrl: 'http://server.test');

    events.add('before logIn');
    // logIn runs until its first await and then returns a Future at once.
    final login = api.logIn(
      email: 'student@example.com',
      password: 'secret123',
    );
    events.add('logIn returned a Future');

    // Let every pending task run. The request is waiting for the server,
    // and nothing is blocked: this line runs, and so would the UI.
    await Future<void>.delayed(Duration.zero);
    events.add('still waiting for the server');

    answer.complete(tokenAnswer());
    // Only now does logIn continue after its await and finish.
    final token = await login;
    events.add('logIn finished with $token');

    expect(events, [
      'before logIn',
      'logIn returned a Future',
      'still waiting for the server',
      'logIn finished with token-abc',
    ]);
  });
}
