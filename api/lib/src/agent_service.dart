import 'dart:convert';

import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:a2ui_core/a2ui_core.dart';
import 'package:api/src/agents.dart';
import 'package:api/src/model_client.dart';
import 'package:api/src/session_store.dart';
import 'package:genui_api/genui_api.dart';

/// What a client sees when the model fails for a reason that is not about its
/// answer. The detail can name internals, so it only goes to
/// [AgentService.onModelError].
const modelErrorMessage = 'The model failed to answer.';

/// Thrown when a turn starts on a session that is still answering.
class SessionBusyException implements Exception {
  /// Creates the exception.
  const new();

  @override
  String toString() => 'The session is still answering.';
}

/// Runs an agent's turns: asks the model, parses its answer as A2UI and
/// streams it as [AgentEvent]s. It also owns the sessions, so routes only
/// talk to it.
class AgentService {
  /// Creates a service that asks [model].
  ///
  /// [onModelError] hears the exceptions of the model, which clients only see
  /// as [modelErrorMessage].
  new({
    required this.model,
    AgentRegistry? registry,
    SessionStore? sessions,
    this.onModelError,
  }) : registry = registry ?? AgentRegistry.standard(),
       sessions = sessions ?? SessionStore();

  /// How many times a failed chat answer is repeated before giving up.
  static const maxRetries = 3;

  /// The longest message a client may send.
  static const maxTextLength = 8000;

  /// The model the agents talk to.
  final ModelClient model;

  /// The agents a session can talk to.
  final AgentRegistry registry;

  /// The conversations in progress.
  final SessionStore sessions;

  /// Hears the exceptions of the model.
  final void Function(Object error, StackTrace stackTrace)? onModelError;

  /// Starts a session with the agent [agentId], or returns null when there is
  /// no such agent.
  Session? createSession(String agentId) {
    final agent = registry[agentId];
    return agent == null ? null : sessions.create(agent);
  }

  /// The session with [id], or null when there is none.
  Session? session(String id) => sessions[id];

  /// Ends the session with [id]. Does nothing when there is none.
  void endSession(String id) => sessions.remove(id);

  /// Starts [session]'s conversation over.
  ///
  /// Throws [SessionBusyException] while it is answering.
  void resetSession(Session session) {
    if (session.busy) throw const SessionBusyException();
    session.reset();
  }

  /// Streams the answer to [text], a message the user wrote.
  ///
  /// Throws [SessionBusyException] while the session is answering: its
  /// history and renderer state take one turn at a time.
  Stream<AgentEvent> send(Session session, String text) {
    _claim(session);
    return _release(session, _answer(session, text));
  }

  /// Streams the answer to an action of a component, as an `ActionMessage`
  /// in JSON.
  ///
  /// An action nothing on the server handles goes to the model, as the text
  /// `Action "<name>" from surface <id>: <json>`.
  ///
  /// Throws [SessionBusyException] while the session is answering.
  Stream<AgentEvent> handleAction(
    Session session,
    Map<String, Object?> message,
  ) {
    _claim(session);
    return _release(session, _action(session, message));
  }

  void _claim(Session session) {
    if (session.busy) throw const SessionBusyException();
    session.busy = true;
  }

  /// Frees the session when the answer ends or the client goes away.
  Stream<AgentEvent> _release(
    Session session,
    Stream<AgentEvent> events,
  ) async* {
    try {
      yield* events;
    } finally {
      session.busy = false;
    }
  }

  Stream<AgentEvent> _answer(Session session, String text) async* {
    yield* switch (session.agent.mode) {
      AgentMode.canvas => _canvasTurn(session, text),
      AgentMode.chat => _chatTurn(session, text),
    };
    yield const DoneEvent();
  }

  Stream<AgentEvent> _action(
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
    } on Object {
      // A body that is JSON but not a message, such as a mistyped field.
      yield const ErrorEvent(
        code: 'INVALID_MESSAGE',
        message: 'The body is not a valid renderer message.',
      );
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
    yield* _answer(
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
    } on Object catch (e, stackTrace) {
      yield _error(e, stackTrace);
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
      } on Object catch (e, stackTrace) {
        if (retries >= maxRetries) {
          yield _error(e, stackTrace);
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
                'That answer failed with: ${_describe(e, stackTrace)}\n'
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

  /// What the model is told about a failure: the A2UI error, or a generic
  /// line for anything else, whose detail goes to [onModelError].
  String _describe(Object e, StackTrace stackTrace) {
    if (e is A2uiError) return '${e.code}: ${e.message}';
    onModelError?.call(e, stackTrace);
    return modelErrorMessage;
  }

  ErrorEvent _error(Object e, StackTrace stackTrace) {
    if (e is A2uiError) {
      return ErrorEvent(
        code: e.code,
        message: e.message,
        partial: _events(e.partialResults).toList(),
      );
    }
    onModelError?.call(e, stackTrace);
    return const ErrorEvent(code: 'MODEL_ERROR', message: modelErrorMessage);
  }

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
