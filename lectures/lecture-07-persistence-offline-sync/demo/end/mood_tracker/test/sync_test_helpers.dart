import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:mood_tracker/data/api_client.dart';
import 'package:mood_tracker/data/fake_mood_server.dart';
import 'package:mood_tracker/data/local_database.dart';
import 'package:mood_tracker/data/outbox.dart';
import 'package:mood_tracker/data/sync_api.dart';
import 'package:mood_tracker/data/sync_worker.dart';

/// A worker on [database] that talks to [server], waiting at most [timeout]
/// for an answer (short, so that a test does not wait 10 seconds).
SyncWorker workerFor(
  LocalDatabase database,
  FakeMoodServer server, {
  Duration timeout = const Duration(milliseconds: 200),
}) => SyncWorker(
  Outbox(database),
  SyncApi(ApiClient(server.client, baseUrl: 'http://fake', timeout: timeout)),
);

/// One Sync now as the demo user, with the demo user's token. Refused tokens
/// are added to [expired].
Future<SyncReport> syncAsDemoUser(SyncWorker worker, {List<String>? expired}) =>
    worker.run(
      accessToken: FakeMoodServer.accessToken,
      userId: FakeMoodServer.demoUserId,
      onUnauthorized: (token) => expired?.add(token),
    );

/// A FakeMoodServer that holds back sync requests: each one waits, before
/// the server handles it, until the test calls [release]. [arrived]
/// completes when the next held request has come in.
class HoldingServer extends FakeMoodServer {
  HoldingServer() : super(entries: const []);

  final _gates = <Completer<void>>[];
  var _arrived = Completer<void>();

  /// Completes when a sync request is waiting.
  Future<void> get arrived => _arrived.future;

  /// Whether a sync request is waiting to be let through.
  bool get isHolding => _gates.isNotEmpty;

  /// Lets the oldest waiting sync request through.
  void release() => _gates.removeAt(0).complete();

  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.method == 'PUT' &&
        request.url.path.startsWith('/moods/by-client-id/')) {
      final gate = Completer<void>();
      _gates.add(gate);
      _arrived.complete();
      _arrived = Completer<void>();
      await gate.future;
    }
    return super.handle(request);
  }
}

/// How many sync requests [server] received.
int syncRequestsTo(FakeMoodServer server) => server.requests
    .where((request) => request.startsWith('PUT /moods/by-client-id/'))
    .length;
