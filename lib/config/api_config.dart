class ApiConfig {
  // Defaults to production. For a test build, pass a different server:
  //   flutter run --dart-define=API_BASE_URL=https://your-test-api.onrender.com
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://preinspection-api.onrender.com',
  );

  // Returns standard headers, optionally with auth token
  static Map<String, String> headers({String? token}) {
    final baseHeaders = {'Content-Type': 'application/json'};
    if (token != null && token.isNotEmpty) {
      baseHeaders['Authorization'] = 'Bearer $token';
    }
    return baseHeaders;
  }
}
