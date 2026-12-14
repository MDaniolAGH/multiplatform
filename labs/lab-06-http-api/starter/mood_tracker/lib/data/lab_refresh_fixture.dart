import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fake_mood_server.dart';

/// LAB 6 FIXTURE: a slow, scripted substitute for the server.
///
/// Every answer takes [delay] (2 seconds), so a refresh in progress can be
/// seen. The answers to GET /moods follow a fixed script, so every run
/// gives the same sequence:
///
/// | Request | Answer |
/// |---|---|
/// | 1 (the first load) | the five sample entries |
/// | 2 | six entries: "Added on another device." is new, on top |
/// | 3 | 500 Internal Server Error; the six entries stay on the server |
/// | 4 and later | an empty list: everything was deleted on another device |
///
/// With [expireOnSecondLoad], request 2 gets 401 instead (the token has
/// expired), and the lists continue from request 2 of the script after the
/// next login. Everything else (logging in, saving, opening an entry) is
/// answered by a [FakeMoodServer]. Restart the app to start the script again.
class LabRefreshFixture {
  LabRefreshFixture({
    this.delay = const Duration(seconds: 2),
    this.expireOnSecondLoad = false,
  });

  final Duration delay;
  final bool expireOnSecondLoad;

  /// The server behind the script. Its stored entries change as the script
  /// goes on.
  final FakeMoodServer server = FakeMoodServer();

  /// How many GET /moods requests arrived so far. Tests check that a
  /// refresh sends one request and that a second tap sends none.
  int listRequests = 0;

  /// The [http.Client] to give the app (through httpClientProvider).
  late final http.Client client = MockClient(_handle);

  /// One step of the script happens just before its request is answered.
  Future<http.Response> _handle(http.Request request) async {
    if (request.method == 'GET' && request.url.path == '/moods') {
      listRequests++;
      _prepareListAnswer(listRequests);
    }
    await Future<void>.delayed(delay);
    return server.handle(request);
  }

  void _prepareListAnswer(int requestNumber) {
    var step = requestNumber;
    if (expireOnSecondLoad) {
      if (requestNumber == 2) {
        server.listFailures.add(FakeFailure.expiredToken);
        return;
      }
      // After the new login, continue with the rest of the script.
      if (requestNumber > 2) step = requestNumber - 1;
    }
    switch (step) {
      case 2:
        server.entries.insert(0, {
          'id': 6,
          'client_id': '6b0f4c1e-2d3a-4e5f-8a9b-000000000006',
          'revision': 1,
          'score': 6,
          'note': 'Added on another device.',
          'created_at': '2026-10-24T08:00:00Z',
        });
      case 3:
        server.listFailures.add(FakeFailure.serverError);
      case 4:
        server.entries.clear();
    }
  }
}
