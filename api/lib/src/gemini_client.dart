// Thin SDK wrapper that only a live call exercises.
// coverage:ignore-file

import 'package:api/src/model_client.dart';
import 'package:googleai_dart/googleai_dart.dart';

const geminiModel = 'gemini-3.5-flash-lite';

class GeminiClient implements ModelClient {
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
}
