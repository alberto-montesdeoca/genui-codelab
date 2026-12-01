import 'package:googleai_dart/googleai_dart.dart';

// A cheap, fast model is enough for this demo.
const String _model = 'gemini-3.5-flash-lite';

// Pass it with --dart-define=GEMINI_API_KEY=... so it stays out of the code.
// It still ends up inside the binary: fine for an internal demo only.
const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');

/// One message of a conversation: what the user wrote, or what the model
/// answered (as the model wrote it, A2UI blocks included).
typedef ChatMessage = ({bool fromUser, String text});

/// Streams Gemini's answer to [prompt] as text chunks.
Stream<String> geminiGenerate({
  required String systemPrompt,
  required String prompt,
}) => geminiGenerateChat(
  systemPrompt: systemPrompt,
  history: [(fromUser: true, text: prompt)],
);

/// Streams Gemini's answer to the conversation [history] as text chunks.
Stream<String> geminiGenerateChat({
  required String systemPrompt,
  required List<ChatMessage> history,
}) async* {
  if (_apiKey.isEmpty) {
    throw StateError('Missing --dart-define=GEMINI_API_KEY=<your key>.');
  }
  final client = GoogleAIClient(
    config: const GoogleAIConfig.googleAI(
      authProvider: ApiKeyProvider(_apiKey),
    ),
  );
  try {
    await for (final chunk in client.models.streamGenerateContent(
      model: _model,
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
  } finally {
    client.close();
  }
}
