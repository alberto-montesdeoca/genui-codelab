/// The Gemini API key in [environment]; throws if it is missing, so the
/// server stops at startup.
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
