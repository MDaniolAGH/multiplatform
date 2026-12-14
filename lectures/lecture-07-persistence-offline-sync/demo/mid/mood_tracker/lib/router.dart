import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'screens/edit_entry_screen.dart';
import 'screens/entry_detail_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/new_entry_screen.dart';
import 'screens/not_found_screen.dart';
import 'state/session_notifier.dart';

/// Creates the app's router: which screen belongs to which address.
///
/// [initialLocation] is the address the app opens at. Tests use it to start
/// on any screen, the way a deep link would.
GoRouter createRouter({String initialLocation = '/'}) {
  return GoRouter(
    initialLocation: initialLocation,
    // Runs before every navigation, and again whenever MoodTrackerApp calls
    // router.refresh() because the session changed.
    redirect: (context, state) {
      // The router's context is inside the ProviderScope, so it can read
      // the session. listen: false: the redirect only needs the current
      // value; MoodTrackerApp takes care of changes.
      final session = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(sessionProvider);
      // Signed in: the login screen has done its job. Signed out, every
      // other screen works too: since Lecture 7 the entries are on this
      // device, and signing in is needed only to sync.
      if (session.isSignedIn && state.matchedLocation == '/login') return '/';
      return null; // stay where you are
    },
    // Any address that matches no route, such as /entrys/sample-1.
    errorBuilder: (context, state) => const NotFoundScreen(),
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
        // Routes nested here open on top of the history. The back button
        // returns to the history even when the app starts at /entries/<id>.
        routes: [
          GoRoute(
            path: 'login',
            builder: (context, state) => const LoginScreen(),
          ),
          GoRoute(
            path: 'new',
            builder: (context, state) => const NewEntryScreen(),
          ),
          GoRoute(
            // :id is a path parameter: the entry's UUID.
            path: 'entries/:id',
            builder: (context, state) =>
                EntryDetailScreen(entryId: state.pathParameters['id']!),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (context, state) =>
                    EditEntryScreen(entryId: state.pathParameters['id']!),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
