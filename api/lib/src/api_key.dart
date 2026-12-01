/// The Gemini API key in [environment].
///
/// Throws a [StateError] when it is missing, so the server stops at startup
/// instead of failing on the first request.
String requireGeminiApiKey(Map<String, String> environment) {
  final apiKey = environment['GEMINI_API_KEY'];
  if (apiKey == null || apiKey.isEmpty) {
    throw StateError(
      'Missing GEMINI_API_KEY. Export it before starting the server: '
      'export GEMINI_API_KEY=<your key>',
    );
  }
  return apiKey;
}
