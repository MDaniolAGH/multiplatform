import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../data/api_client.dart';
import '../data/api_config.dart';

/// The one [http.Client] of the app.
///
/// This provider creates the client, so it also closes it: when the
/// ProviderScope is disposed (the app ends, or a test finishes), Riverpod
/// runs onDispose. Tests and the demo without a server replace it with a
/// fake client through an override.
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Talks to mood-tracker-api at the address from `config/<env>.json`.
final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(ref.watch(httpClientProvider), baseUrl: apiBaseUrl),
);
