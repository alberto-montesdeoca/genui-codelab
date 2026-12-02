import 'dart:convert';

import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:a2ui_core/a2ui_core.dart';
import 'package:api/src/agents.dart';
import 'package:api/src/model_client.dart';
import 'package:api/src/session_store.dart';
import 'package:genui_api/genui_api.dart';

/// What clients see when the model fails; the detail goes to
/// [AgentService.onModelError], as it can name internals.
const modelErrorMessage = 'The model failed to answer.';

/// A turn started on a session that is still answering.
class SessionBusyException implements Exception {
  const new();

  @override
  String toString() => 'The session is still answering.';
}

/// Runs an agent's turns and streams the model's answers as [AgentEvent]s.
/// It owns the sessions, so routes only talk to it.
class AgentService {
  new({
    required this.model,
    Map<A2uiProtocolVersion, AgentRegistry>? registries,
    SessionStore? sessions,
    this.onModelError,
  }) : registries =
           registries ??
           {
             for (final protocol in servedProtocols)
               protocol: AgentRegistry.standard(protocol: protocol),
           },
       sessions = sessions ?? SessionStore();

  static const maxRetries = 3;

  static const maxTextLength = 8000;

  final ModelClient model;

  /// The protocols the server speaks.
  static const List<A2uiProtocolVersion> servedProtocols = [
    A2uiProtocolVersion.v1_0,
    A2uiProtocolVersion.v0_9,
  ];

  /// The agents of each protocol.
  final Map<A2uiProtocolVersion, AgentRegistry> registries;

  final SessionStore sessions;

  final void Function(Object error, StackTrace stackTrace)? onModelError;

  Session? createSession(
    String agentId, {
    A2uiProtocolVersion protocol = A2uiProtocolVersion.v1_0,
  }) {
    final agent = registries[protocol]?[agentId];
    return agent == null ? null : sessions.create(agent);
  }

  Session? session(String id) => sessions[id];

  void endSession(String id) => sessions.remove(id);

  /// Throws [SessionBusyException] while the session is answering.
  void resetSession(Session session) {
    if (session.busy) throw const SessionBusyException();
    session.reset();
  }

  /// Throws [SessionBusyException] while the session is answering.
  Stream<AgentEvent> send(Session session, String text) {
    _claim(session);
    return _release(session, _answer(session, text));
  }

  /// An action no handler takes reaches the model as the text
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
    if (!session.agent.protocol.isAtLeast(A2uiProtocolVersion.v1_0)) {
      yield* _legacyAction(session, message);
      return;
    }
    ActionMessage? action;
    final processor = RendererToAgentMessageProcessor(
      catalogs: [session.agent.catalog],
      // Returning `false` leaves the action to the model.
      // ignore: void_checks
      onAction: (received) {
        action = received;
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
    yield* _forward(session, received.action);
  }

  /// A v0.9 session: the processor of `a2ui_agent` only reads v1.0, so the
  /// envelope is parsed here, and only its `action` reaches the model.
  Stream<AgentEvent> _legacyAction(
    Session session,
    Map<String, Object?> message,
  ) async* {
    final RendererToAgentMessage parsed;
    try {
      parsed = RendererToAgentMessage.fromJson(message);
      if (A2uiProtocolVersion.parse(parsed.version)
          .isAtLeast(A2uiProtocolVersion.v1_0)) {
        throw A2uiValidationError(
          'A v0.9 session takes v0.9 messages, got version '
          "'${parsed.version}'.",
        );
      }
    } on A2uiError catch (e) {
      yield ErrorEvent(code: e.code, message: e.message);
      yield const DoneEvent();
      return;
    } on Object {
      yield const ErrorEvent(
        code: 'INVALID_MESSAGE',
        message: 'The body is not a valid renderer message.',
      );
      yield const DoneEvent();
      return;
    }
    if (parsed is! ActionMessage) {
      yield const ErrorEvent(
        code: 'UNSUPPORTED_MESSAGE',
        message: 'The server does not handle this message.',
      );
      yield const DoneEvent();
      return;
    }
    yield* _forward(session, parsed.action);
  }

  Stream<AgentEvent> _forward(Session session, A2uiRendererAction a) => _answer(
    session,
    'Action "${a.name}" from surface ${a.surfaceId}: '
    '${jsonEncode(a.context)}',
  );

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

  /// The model is told the A2UI error, or a generic line for anything else.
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
