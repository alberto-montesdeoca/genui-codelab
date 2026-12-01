/// One message of a conversation: what the user wrote, or what the model
/// answered (as the model wrote it, A2UI blocks included).
typedef ChatMessage = ({bool fromUser, String text});

/// Streams a model's answer to a conversation, as text chunks.
abstract interface class ModelClient {
  /// Streams the model's answer to [history], given the [systemPrompt].
  Stream<String> generate({
    required String systemPrompt,
    required List<ChatMessage> history,
  });
}
