import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/models/api_exceptions.dart';
import 'package:mood_tracker/state/mood_entries_notifier.dart';

void main() {
  test('no connection and 502, 503, 504 are retried, at most twice', () {
    for (final error in [
      const NetworkException(),
      ServerException(502),
      ServerException(503),
      ServerException(504),
    ]) {
      expect(retryTransientReads(0, error), const Duration(seconds: 1));
      expect(retryTransientReads(1, error), const Duration(seconds: 2));
      expect(retryTransientReads(2, error), isNull, reason: '$error');
    }
  });

  test('every other failure is shown at once', () {
    for (final error in <Object>[
      const UnauthorizedException('Could not validate credentials'),
      const MalformedResponseException('not a valid entry'),
      const NotFoundException(),
      ServerException(500),
      ApiTimeoutException(const Duration(seconds: 10)),
      const RejectedRequestException('Invalid', statusCode: 422),
      StateError('a bug in the app'),
    ]) {
      expect(retryTransientReads(0, error), isNull, reason: '$error');
    }
  });
}
