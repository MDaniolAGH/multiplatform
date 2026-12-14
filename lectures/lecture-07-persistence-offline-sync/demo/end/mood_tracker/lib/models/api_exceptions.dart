import 'server_entry.dart';

/// The ways a request to the course backend (mood-tracker-api) can fail, as
/// the app sees them.
///
/// The data layer throws them; screens decide what to do with them (show a
/// message, offer Try again, keep the form, go back to the login screen).
/// Every failure has a short [message] for the user. None of them ever holds
/// the access token or a password, so printing one in a test is safe.
class ApiException implements Exception {
  const ApiException(this.message);

  /// A short explanation for the user.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// No answer at all: the server is not running, the address in
/// `config/<env>.json` is wrong, or the device is offline. A browser also
/// reports a request blocked by CORS this way.
class NetworkException extends ApiException {
  const NetworkException()
    : super(
        'Cannot reach the server. Check that it is running and that the '
        'app uses the right address.',
      );
}

/// 401 from a protected request (every /moods request): no token was sent,
/// or the server no longer accepts it, for example because it expired.
class UnauthorizedException extends ApiException {
  const UnauthorizedException(this.detail)
    : super('Your session has ended. Please log in again.');

  /// The server's `detail`: "Not authenticated" (no token was sent) or
  /// "Could not validate credentials" (a bad or expired token). Kept for
  /// tests and debugging; the app treats both the same way.
  final String detail;
}

/// 401 from POST /auth/login: a wrong email or password. This is a login
/// error, not an expired session.
class LoginFailedException extends ApiException {
  const LoginFailedException(super.message);
}

/// 404: there is no such entry, or it belongs to another user (the server
/// does not say which).
class NotFoundException extends ApiException {
  const NotFoundException() : super('Not found.');
}

/// 400 or 422: the server rejected what the app sent.
class RejectedRequestException extends ApiException {
  const RejectedRequestException(
    super.message, {
    required this.statusCode,
    this.errorTypes = const [],
  });

  final int statusCode;

  /// For a 422, FastAPI's error type of each problem, such as
  /// `int_parsing` or `password_too_long`.
  final List<String> errorTypes;
}

/// 409 from any route: the request conflicts with what the server holds.
/// [detail] is the server's `detail`, still undecoded; the sync code turns
/// the sync route's 409 into a [RevisionConflictException].
class ConflictException extends ApiException {
  const ConflictException(this.detail)
    : super('The server holds a newer version.');

  final Object? detail;
}

/// 409 from the sync route (`revision_conflict`): the change was based on an
/// older revision than the server's, so the server applied nothing.
/// [serverEntry] is the server's current version, for the user to review.
class RevisionConflictException extends ApiException {
  const RevisionConflictException(this.serverEntry)
    : super('Changed on another device. Review both versions.');

  final ServerEntry serverEntry;
}

/// 5xx: the server, or a proxy in front of it, had a problem.
class ServerException extends ApiException {
  ServerException(this.statusCode)
    : super('The server had a problem ($statusCode). Try again later.');

  final int statusCode;
}

/// No answer within the time limit. The request may still have reached the
/// server: the app only stopped waiting for it.
class ApiTimeoutException extends ApiException {
  ApiTimeoutException(Duration limit)
    : super('The server did not answer within ${limit.inSeconds} seconds.');
}

/// The answer is not the JSON that the API documents: broken JSON, a
/// missing field, a field of the wrong type, a time without a time zone.
class MalformedResponseException extends ApiException {
  const MalformedResponseException(this.problem)
    : super('The server sent data the app does not understand.');

  /// What exactly was wrong, for tests and debugging.
  final String problem;
}

/// The text the app shows for [error]: the failure's own message, or a
/// general one for anything that is not an [ApiException].
String describeFailure(Object error) => error is ApiException
    ? error.message
    : 'Something went wrong. Please try again.';
