import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client_provider.dart';

/// Who is signed in, kept in memory only.
///
/// The app keeps the access token and the user's ID and nothing else: no
/// refresh token, no password, nothing on disk. After a restart nobody is
/// signed in until the user logs in again. Secure storage, refresh and logout
/// arrive in Lecture 10.
class Session {
  /// Nobody is signed in. [message] says why, when the app ended the
  /// session itself.
  const Session.signedOut({this.message}) : accessToken = null, userId = null;

  /// Signed in with [token], the access token from POST /auth/login, as the
  /// user [userId].
  const Session.signedIn(String token, {required int this.userId})
    : accessToken = token,
      message = null;

  /// Sent as `Authorization: Bearer <token>` with every /moods request.
  /// Never print or log it.
  final String? accessToken;

  /// The signed-in user's ID on the server, from `GET /auth/me`. Entries
  /// recorded while signed in get it as their owner.
  final int? userId;

  /// Shown on the login screen, for example after the token expired.
  final String? message;

  bool get isSignedIn => accessToken != null;
}

/// The current [Session].
final sessionProvider = NotifierProvider<SessionNotifier, Session>(
  SessionNotifier.new,
);

/// The ID of the signed-in user, or `null` when nobody is signed in.
///
/// The list of entries is kept per value of this provider
/// (`moodEntriesProvider(signedInUserId)`): when another account signs in,
/// or the session ends, the screens switch to a different list, and nothing
/// of the previous account's list is carried over.
final signedInUserIdProvider = Provider<int?>(
  (ref) => ref.watch(sessionProvider.select((session) => session.userId)),
);

/// Logs the user in and holds the session.
class SessionNotifier extends Notifier<Session> {
  @override
  Session build() => const Session.signedOut();

  /// Logs in, asks the server who the user is (GET /auth/me), and keeps the
  /// access token and the user's ID.
  ///
  /// A wrong email or password throws a LoginFailedException, and the
  /// session stays signed out.
  Future<void> logIn({required String email, required String password}) async {
    final api = ref.read(apiClientProvider);
    final token = await api.logIn(email: email, password: password);
    final userId = await api.fetchUserId(accessToken: token);
    // A new Session object, so Riverpod tells every listener.
    state = Session.signedIn(token, userId: userId);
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

  /// The server refused [token] (401): forget it. The entries stay on this
  /// device; the user signs in again to sync.
  ///
  /// Only when [token] is still the current one. A late 401 for a token from
  /// before the last login must not end the new session, and several
  /// requests failing at once end the session only once.
  void expire(String token) {
    if (state.accessToken != token) return;
    state = const Session.signedOut(
      message: 'Your session has ended. Please log in again to sync.',
    );
  }
}
