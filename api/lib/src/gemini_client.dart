// This is a thin wrapper over the SDK that only a live call can exercise.
// coverage:ignore-file

import 'package:api/src/model_client.dart';
import 'package:googleai_dart/googleai_dart.dart';

/// A cheap, fast model is enough for this demo.
const geminiModel = 'gemini-3.5-flash-lite';

/// A [ModelClient] that calls Gemini with an API key the server holds.
class GeminiClient implements ModelClient {
  /// Creates a client that authenticates with [apiKey].
  new({required String apiKey})
    : _client = GoogleAIClient(
        config: GoogleAIConfig.googleAI(authProvider: ApiKeyProvider(apiKey)),
      );

  final GoogleAIClient _client;

  @override
  Stream<String> generate({
    required String systemPrompt,
    required List<ChatMessage> history,
  }) async* {
    await for (final chunk in _client.models.streamGenerateContent(
      model: geminiModel,
      request: GenerateContentRequest(
        contents: [
          for (final message in history)
            if (message.fromUser)
              Content.user([TextPart(message.text)])
            else
              Content.model([TextPart(message.text)]),
        ],
        systemInstruction: Content.text(systemPrompt),
      ),
    )) {
      final text = chunk.text;
      if (text != null) yield text;
    }
  }

  /// Releases the underlying HTTP client.
  void close() => _client.close();
}
