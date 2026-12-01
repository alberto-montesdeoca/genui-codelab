import 'dart:convert';

import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:a2ui_core/a2ui_core.dart';
import 'package:api/src/agents.dart';
import 'package:api/src/model_client.dart';
import 'package:api/src/session_store.dart';
import 'package:genui_api/genui_api.dart';

/// Runs an agent's turns: asks the model, parses its answer as A2UI and
/// streams it as [AgentEvent]s.
class AgentService {
  /// Creates a service that asks [model].
  const new({required this.model});

  /// How many times a failed chat answer is repeated before giving up.
  static const maxRetries = 3;

  /// The model the agents talk to.
  final ModelClient model;

  /// Streams the answer to [text], a message the user wrote.
  Stream<AgentEvent> send(Session session, String text) async* {
    yield* switch (session.agent.mode) {
      AgentMode.canvas => _canvasTurn(session, text),
      AgentMode.chat => _chatTurn(session, text),
    };
    yield const DoneEvent();
  }

  /// Streams the answer to an action of a component, as an `ActionMessage`
  /// in JSON.
  ///
  /// An action nothing on the server handles goes to the model, as the text
  /// `Action "<name>" from surface <id>: <json>`.
  Stream<AgentEvent> handleAction(
    Session session,
    Map<String, Object?> message,
  ) async* {
    ActionMessage? action;
    final processor = RendererToAgentMessageProcessor(
      catalogs: [session.agent.catalog],
      // The callback's `false` tells the processor the action is not handled
      // here, which its `void` return type does not express.
      // ignore: void_checks
      onAction: (received) {
        action = received;
        // Not handled here: the model gets the action.
        return false;
      },
    );
    final ProcessResult result;
    try {
      result = await processor.processMessage(message);
    } on A2uiError catch (e) {
      yield ErrorEvent(code: e.code, message: e.message);
      yield const DoneEvent();
      return;
    }
    if (result.handled) {
      for (final reply in result.replies) {
        yield A2uiEvent(reply.toJson());
      }
      yield const DoneEvent();
      return;
    }
    final received = action;
    if (received == null) {
      yield const ErrorEvent(
        code: 'UNSUPPORTED_MESSAGE',
        message: 'The server does not handle this message.',
      );
      yield const DoneEvent();
      return;
    }
    final a = received.action;
    yield* send(
      session,
      'Action "${a.name}" from surface ${a.surfaceId}: '
      '${jsonEncode(a.context)}',
    );
  }

  Stream<AgentEvent> _canvasTurn(Session session, String text) async* {
    final reader = session.agent.processor.openStream(
      state: session.canvasState,
    );
    try {
      await for (final chunk in model.generate(
        systemPrompt: session.agent.systemPrompt,
        history: [(fromUser: true, text: text)],
      )) {
        yield* _stream(reader.feed(chunk));
      }
      yield* _stream(reader.close());
    } on Object catch (e) {
      yield _error(e);
    }
  }

  Stream<AgentEvent> _chatTurn(Session session, String text) async* {
    final raw = StringBuffer();
    // Messages that tell the model what went wrong in the last attempt.
    var feedback = <ChatMessage>[];
    var retries = 0;
    while (true) {
      raw.clear();
      final reader = session.agent.processor.openStream();
      try {
        await for (final chunk in model.generate(
          systemPrompt: session.agent.systemPrompt,
          history: [
            ...session.history,
            (fromUser: true, text: text),
            ...feedback,
          ],
        )) {
          raw.write(chunk);
          yield* _stream(reader.feed(chunk));
        }
        yield* _stream(reader.close());
        break;
      } on Object catch (e) {
        if (retries >= maxRetries) {
          yield _error(e);
          break;
        }
        retries += 1;
        // Ask again, showing the model its failed answer and the error.
        final failed = raw.toString();
        feedback = [
          if (failed.isNotEmpty) (fromUser: false, text: failed),
          (
            fromUser: true,
            text:
                'That answer failed with: ${_describe(e)}\n'
                'Answer again, fixing it.',
          ),
        ];
        yield const ResetEvent();
      }
    }
    session.history.add((fromUser: true, text: text));
    if (raw.isNotEmpty) {
      session.history.add((fromUser: false, text: raw.toString()));
    }
  }

  static Stream<AgentEvent> _stream(List<ResponsePart> parts) =>
      Stream.fromIterable(_events(parts));

  static String _describe(Object e) =>
      e is A2uiError ? '${e.code}: ${e.message}' : '$e';

  static ErrorEvent _error(Object e) => e is A2uiError
      ? ErrorEvent(
          code: e.code,
          message: e.message,
          partial: _events(e.partialResults).toList(),
        )
      : ErrorEvent(code: 'MODEL_ERROR', message: '$e');

  static Iterable<AgentEvent> _events(List<ResponsePart> parts) sync* {
    for (final part in parts) {
      switch (part) {
        case TextPart(:final text):
          yield TextEvent(text);
        case A2uiPart(:final a2ui):
          for (final message in a2ui) {
            yield A2uiEvent(message.toJson().cast<String, Object?>());
          }
      }
    }
  }
}
