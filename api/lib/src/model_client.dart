/// A message of a conversation; the model's are kept as it wrote them.
typedef ChatMessage = ({bool fromUser, String text});

abstract interface class ModelClient {
  /// Streams the answer to [history] as text chunks.
  Stream<String> generate({
    required String systemPrompt,
    required List<ChatMessage> history,
  });
}
