import '../models/api_exceptions.dart';
import 'outbox.dart';
import 'sync_api.dart';

/// What one run of the [SyncWorker] did.
class SyncReport {
  const SyncReport({
    this.sent = 0,
    this.failed = 0,
    this.conflicts = 0,
    this.stoppedBy,
  });

  /// Operations the server acknowledged.
  final int sent;

  /// Operations that failed or were refused; they stay queued.
  final int failed;

  /// Operations the server answered with 409; they wait for a review.
  final int conflicts;

  /// Why the run stopped before the end of the queue: a 401, a timeout, no
  /// connection, a server error. `null` when it went through the queue.
  final ApiException? stoppedBy;
}

/// PREPARED for Lecture 7: sends the queue to the server, one operation at a
/// time, in queue order, when the user asks for it (Sync now). It runs in
/// the foreground only: no background scheduling.
///
/// Serialized: while a run is in progress, another call does not start a
/// second run; it gets the result of the running one. Two runs could
/// otherwise send the same operation at the same time.
///
/// How each answer is handled:
///
/// | Answer | The operation | The run |
/// |---|---|---|
/// | 200 or 201 | leaves the queue; acknowledged for the generation it carried (`Outbox.acknowledge`) | continues |
/// | 401 | stays `pending`; the session ends | stops |
/// | 409 | `conflict`, with the server's version; later changes of the entry wait | continues with other entries |
/// | timeout, no connection, 5xx, an answer it cannot read | `failed`, same operation ID; the server may have applied it, so it is sent again later | stops |
/// | 404, 422, another 4xx | `failed`, with the reason; later changes of the entry wait | continues with other entries |
class SyncWorker {
  SyncWorker(this._outbox, this._api, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Outbox _outbox;
  final SyncApi _api;
  final DateTime Function() _clock;

  /// The run in progress, if any.
  Future<SyncReport>? _running;

  /// Whether a run is in progress.
  bool get isRunning => _running != null;

  /// Sends the queued operations of the user [userId] with [accessToken].
  ///
  /// [onUnauthorized] is called with the token when the server refuses it
  /// (401). [onProgress] is called whenever the state of an operation has
  /// changed, so that the screens can read the list again.
  ///
  /// A call while a run is in progress returns that run, with the token and
  /// the user it was started with. That is safe because the session changes
  /// during a run only through a 401, which stops the run.
  Future<SyncReport> run({
    required String accessToken,
    required int userId,
    required void Function(String token) onUnauthorized,
    void Function()? onProgress,
  }) {
    return _running ??= _run(
      accessToken,
      userId,
      onUnauthorized,
      onProgress,
    ).whenComplete(() => _running = null);
  }

  Future<SyncReport> _run(
    String accessToken,
    int userId,
    void Function(String token) onUnauthorized,
    void Function()? onProgress,
  ) async {
    var sent = 0;
    var failed = 0;
    var conflicts = 0;
    // Entries whose operation failed in this run: their later operations
    // must not overtake it. (An entry in conflict is held by nextToSend.)
    final held = <String>{};

    while (true) {
      final operation = await _outbox.nextToSend(userId, held: held);
      if (operation == null) {
        return SyncReport(sent: sent, failed: failed, conflicts: conflicts);
      }
      await _outbox.markSyncing(operation, _clock());
      onProgress?.call();
      // Read NOW, not when the operation was queued: if an earlier operation
      // of this entry was acknowledged a moment ago, this is its revision.
      final baseRevision = await _outbox.acknowledgedRevision(
        operation.entryId,
      );
      try {
        final acknowledgement = await _api.send(
          operation,
          baseRevision: baseRevision,
          accessToken: accessToken,
        );
        await _outbox.acknowledge(operation, acknowledgement);
        sent++;
      } on UnauthorizedException catch (failure) {
        // Not a failure of the operation: the session has ended. It waits
        // as it is, and nothing else is sent with this token.
        await _outbox.markPending(operation);
        onUnauthorized(accessToken);
        return SyncReport(
          sent: sent,
          failed: failed,
          conflicts: conflicts,
          stoppedBy: failure,
        );
      } on RevisionConflictException catch (conflict) {
        await _outbox.markConflict(operation, conflict.serverEntry);
        conflicts++;
      } on ApiException catch (failure) {
        await _outbox.markFailed(operation, _reason(failure));
        failed++;
        if (_outcomeUnknown(failure)) {
          // A timeout proves nothing: the server may have applied the
          // operation. It is sent again later with the same ID, and the
          // server answers a repeat with its stored acknowledgement.
          return SyncReport(
            sent: sent,
            failed: failed,
            conflicts: conflicts,
            stoppedBy: failure,
          );
        }
        // Refused (404, 422, another 4xx): the same request would be refused
        // again. It stays failed and is sent again by the next Sync now.
        held.add(operation.entryId);
      } catch (error) {
        // Not an answer of the server (a bug, a TLS error, the database):
        // never leave the operation in "syncing". The error goes on to the
        // caller.
        await _outbox.markFailed(operation, 'Unexpected error: $error');
        rethrow;
      } finally {
        onProgress?.call();
      }
    }
  }
}

/// A timeout, no connection, a server error or an unreadable answer: the
/// operation may or may not have been applied, and the next operation would
/// most likely fail the same way.
bool _outcomeUnknown(ApiException failure) =>
    failure is ApiTimeoutException ||
    failure is NetworkException ||
    failure is ServerException ||
    failure is MalformedResponseException;

String _reason(ApiException failure) => failure is NotFoundException
    ? 'The server does not have this entry (404).'
    : failure.message;
