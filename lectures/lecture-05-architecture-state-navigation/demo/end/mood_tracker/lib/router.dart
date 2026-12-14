import 'package:go_router/go_router.dart';

import 'screens/entry_detail_screen.dart';
import 'screens/home_screen.dart';
import 'screens/new_entry_screen.dart';
import 'screens/not_found_screen.dart';

/// Creates the app's router: which screen belongs to which address.
///
/// [initialLocation] is the address the app opens at. Tests use it to start
/// on any screen, the way a deep link would.
GoRouter createRouter({String initialLocation = '/'}) {
  return GoRouter(
    initialLocation: initialLocation,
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
            path: 'new',
            builder: (context, state) => const NewEntryScreen(),
          ),
          GoRoute(
            // :id is a path parameter: /entries/sample-4 gives 'sample-4'.
            path: 'entries/:id',
            builder: (context, state) =>
                EntryDetailScreen(entryId: state.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );
}
