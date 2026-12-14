import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client_provider.dart';

/// Who is signed in, kept in memory only.
///
/// The app keeps the access token and nothing else: no refresh token, no
/// password, nothing on disk. After a restart the user logs in again.
/// Secure storage, refresh and logout arrive in Lecture 10.
class Session {
  /// Nobody is signed in. [message] says why, when the app ended the
  /// session itself.
  const Session.signedOut({this.message}) : accessToken = null;

  /// Signed in with [token], the access token from POST /auth/login.
  const Session.signedIn(String token) : accessToken = token, message = null;

  /// Sent as `Authorization: Bearer <token>` with every /moods request.
  /// Never print or log it.
  final String? accessToken;

  /// Shown on the login screen, for example after the token expired.
  final String? message;

  bool get isSignedIn => accessToken != null;
}

/// The current [Session].
final sessionProvider = NotifierProvider<SessionNotifier, Session>(
  SessionNotifier.new,
);

/// Logs the user in and holds the session.
class SessionNotifier extends Notifier<Session> {
  @override
  Session build() => const Session.signedOut();

  /// Logs in; on success the session holds the new access token.
  ///
  /// A wrong email or password throws a LoginFailedException, and the
  /// session stays signed out.
  Future<void> logIn({required String email, required String password}) async {
    final api = ref.read(apiClientProvider);
    final token = await api.logIn(email: email, password: password);
    // A new Session object, so Riverpod tells every listener.
    state = Session.signedIn(token);
  }

  /// Creates an account and logs in with it (registering returns no token).
  Future<void> register({
    required String email,
    required String username,
    required String password,
  }) async {
    final api = ref.read(apiClientProvider);
    await api.register(email: email, username: username, password: password);
    await logIn(email: email, password: password);
  }

  /// The server refused [token] (401): forget it, so the router shows the
  /// login screen with a short message.
  ///
  /// Only when [token] is still the current one. A late 401 for a token from
  /// before the last login must not end the new session, and several
  /// requests failing at once end the session only once.
  void expire(String token) {
    if (state.accessToken != token) return;
    state = const Session.signedOut(
      message: 'Your session has ended. Please log in again.',
    );
  }
}
