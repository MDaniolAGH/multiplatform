/// The address of the course backend, mood-tracker-api, set when the app is
/// built or started:
///
/// ```bash
/// flutter run -d chrome --dart-define-from-file=config/dev.json
/// ```
///
/// `config/dev.json` holds `{"API_BASE_URL": "http://localhost:8000"}`;
/// `config/dev-android.json` holds the Android emulator's address of the
/// computer, `http://10.0.2.2:8000`. The value is the server's root, without
/// a slash at the end. It is empty when the app was started without the
/// option.
///
/// A setting is not a secret: anyone who has the app can read it. Never put
/// passwords, tokens or demo accounts into a config file.
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');
