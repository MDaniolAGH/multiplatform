import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mood_tracker/main.dart';
import 'package:mood_tracker/router.dart';

/// Tall enough that a ListView builds the whole form or every card.
const tallWindow = Size(400, 2400);

/// Starts the app at [location] in a window of the given logical [size], and
/// returns its router so that a test can check or change the address.
///
/// Every call creates a new ProviderScope and a new router, so each test
/// starts from the sample entries at its own address, whatever earlier tests
/// did.
Future<GoRouter> pumpApp(
  WidgetTester tester, {
  String location = '/',
  Size size = tallWindow,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = createRouter(initialLocation: location);
  await tester.pumpWidget(ProviderScope(child: MoodTrackerApp(router: router)));
  await tester.pumpAndSettle();
  return router;
}
