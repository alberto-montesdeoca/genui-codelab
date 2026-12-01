import 'package:dotenv/dotenv.dart';

/// The Gemini API key in [environment]; throws if it is missing, so the
/// server stops at startup.
String requireGeminiApiKey(DotEnv environment) {
  final apiKey = environment['GEMINI_API_KEY'];
  if (apiKey == null || apiKey.isEmpty) {
    throw StateError(
      'Missing GEMINI_API_KEY. Set it in api/.env or export it before '
      'starting the server.',
    );
  }
  return apiKey;
}
