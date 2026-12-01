/// One event of an agent's answer.
///
/// The server streams them as NDJSON, one JSON object per line, and every
/// answer ends with [DoneEvent].
sealed class AgentEvent {
  const new();

  /// Reads an event written by [toJson].
  ///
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

  /// The JSON object that is written on one NDJSON line.
  Map<String, Object?> toJson();

  static String _string(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('The "$key" of an event must be a string.');
    }
    return value;
  }
}

/// A piece of the model's prose.
final class TextEvent extends AgentEvent {
  /// Creates a text event.
  const new(this.text);

  /// The text, which the model may split anywhere.
  final String text;

  @override
  Map<String, Object?> toJson() => {'type': 'text', 'text': text};
}

/// One A2UI message, as JSON, ready for the renderer.
final class A2uiEvent extends AgentEvent {
  /// Creates an A2UI event.
  const new(this.message);

  /// The A2UI message.
  final Map<String, Object?> message;

  @override
  Map<String, Object?> toJson() => {'type': 'a2ui', 'message': message};
}

/// Chat only: a retry is coming, so the client drops this turn's answer so
/// far and starts a new renderer.
final class ResetEvent extends AgentEvent {
  /// Creates a reset event.
  const new();

  @override
  Map<String, Object?> toJson() => {'type': 'reset'};
}

/// The answer failed.
final class ErrorEvent extends AgentEvent {
  /// Creates an error event.
  const new({
    required this.code,
    required this.message,
    this.partial = const [],
  });

  /// A short code, such as the A2UI error code or `MODEL_ERROR`.
  final String code;

  /// What went wrong.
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

/// The end of the answer. It comes last, also after an [ErrorEvent].
final class DoneEvent extends AgentEvent {
  /// Creates a done event.
  const new();

  @override
  Map<String, Object?> toJson() => {'type': 'done'};
}
