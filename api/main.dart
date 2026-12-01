import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

/// The server's entry point: reads the Gemini API key once, so a missing key
/// stops the server at startup instead of failing on the first request.
Future<HttpServer> run(Handler handler, InternetAddress ip, int port) {
  final apiKey = Platform.environment['GEMINI_API_KEY'];
  if (apiKey == null || apiKey.isEmpty) {
    throw StateError(
      'Missing GEMINI_API_KEY. Export it before starting the server: '
      'export GEMINI_API_KEY=<your key>',
    );
  }
  final registry = AgentRegistry.standard();
  final sessions = SessionStore();
  final service = AgentService(model: GeminiClient(apiKey: apiKey));
  return serve(
    handler
        .use(provider<AgentRegistry>((_) => registry))
        .use(provider<SessionStore>((_) => sessions))
        .use(provider<AgentService>((_) => service)),
    ip,
    port,
  );
}
