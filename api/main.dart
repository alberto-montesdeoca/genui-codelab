import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

/// The server's entry point: reads the Gemini API key once, so a missing key
/// stops the server at startup.
Future<HttpServer> run(Handler handler, InternetAddress ip, int port) {
  final apiKey = requireGeminiApiKey(Platform.environment);
  final service = AgentService(
    model: GeminiClient(apiKey: apiKey),
    onModelError: (error, stackTrace) =>
        stderr.writeln('Model error: $error\n$stackTrace'),
  );
  return serve(handler.use(provider<AgentService>((_) => service)), ip, port);
}
