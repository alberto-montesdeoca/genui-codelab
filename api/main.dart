import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

Future<HttpServer> run(Handler handler, InternetAddress ip, int port) {
  final apiKey = requireGeminiApiKey(Platform.environment);
  final service = AgentService(
    model: GeminiClient(apiKey: apiKey),
    onModelError: (error, stackTrace) =>
        stderr.writeln('Model error: $error\n$stackTrace'),
  );
  return serve(handler.use(provider<AgentService>((_) => service)), ip, port);
}
