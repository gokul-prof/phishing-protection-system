class AppConfig {
  /// Dev: phone-la 127.0.0.1:8000 -> USB (adb reverse) vazhiyaa laptop backend-ku pogum.
  /// Maatha venum na: flutter run --dart-define=API_BASE_URL=https://your-server
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );
}
