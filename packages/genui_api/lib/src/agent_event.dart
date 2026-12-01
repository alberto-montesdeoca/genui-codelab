/// An event of an agent's answer, streamed as one NDJSON line each. Every
/// answer ends with [DoneEvent].
sealed class AgentEvent {
  const new();

  /// Throws a [FormatException] when [json] is not a known event.
  factory fromJson(Map<String, Object?> json) {
    final type = json['type'];
    switch (type) {
      case 'text':
        return TextEvent(_string(json, 'text'));
      case 'a2ui':
        final message = json['message'];
        if (message is! Map) {
          throw const FormatException(
            'An a2ui event needs a "message" object.',
          );
        }
        return A2uiEvent(message.cast<String, Object?>());
      case 'reset':
        return const ResetEvent();
      case 'error':
        final partial = json['partial'];
        return ErrorEvent(
          code: _string(json, 'code'),
          message: _string(json, 'message'),
          partial: [
            if (partial is List)
              for (final event in partial)
                if (event is Map)
                  AgentEvent.fromJson(event.cast<String, Object?>()),
          ],
        );
      case 'done':
        return const DoneEvent();
      default:
        throw FormatException('Unknown event type: $type.');
    }
  }

  Map<String, Object?> toJson();

  static String _string(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('The "$key" of an event must be a string.');
    }
    return value;
  }
}

/// A piece of the model's prose, split anywhere.
final class TextEvent extends AgentEvent {
  const new(this.text);

  final String text;

  @override
  Map<String, Object?> toJson() => {'type': 'text', 'text': text};
}

/// One A2UI message as JSON.
final class A2uiEvent extends AgentEvent {
  const new(this.message);

  final Map<String, Object?> message;

  @override
  Map<String, Object?> toJson() => {'type': 'a2ui', 'message': message};
}

/// Chat only: a retry is coming, so drop the answer so far.
final class ResetEvent extends AgentEvent {
  const new();

  @override
  Map<String, Object?> toJson() => {'type': 'reset'};
}

/// The answer failed.
final class ErrorEvent extends AgentEvent {
  const new({
    required this.code,
    required this.message,
    this.partial = const [],
  });

  /// The A2UI error code, or `MODEL_ERROR`.
  final String code;

  final String message;

  /// The valid events that were ready before the failure.
  final List<AgentEvent> partial;

  @override
  Map<String, Object?> toJson() => {
    'type': 'error',
    'code': code,
    'message': message,
    'partial': [for (final event in partial) event.toJson()],
  };
}

/// The end of the answer, also after an [ErrorEvent].
final class DoneEvent extends AgentEvent {
  const new();

  @override
  Map<String, Object?> toJson() => {'type': 'done'};
}
