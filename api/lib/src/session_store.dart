import 'dart:math';

import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:api/src/agents.dart';
import 'package:api/src/model_client.dart';

/// One conversation with an agent.
class Session {
  /// Creates a session of [agent].
  new({required this.id, required this.agent})
    : canvasState = agent.mode == AgentMode.canvas
          ? agent.processor.createState()
          : null;

  /// The id a client uses in the routes.
  final String id;

  /// The agent this session talks to.
  final AgentDefinition agent;

  /// Canvas only: the renderer state, so each turn updates earlier surfaces.
  RendererState? canvasState;

  /// Chat only: the conversation so far.
  final List<ChatMessage> history = [];

  /// Starts the conversation over.
  void reset() {
    history.clear();
    if (agent.mode == AgentMode.canvas) {
      canvasState = agent.processor.createState();
    }
  }
}

/// Keeps the sessions in memory: enough for a codelab, but sessions are lost
/// when the server restarts and do not work across several instances.
class SessionStore {
  /// Creates a store. Pass a [random] to get predictable ids in tests.
  new({Random? random}) : _random = random ?? Random.secure();

  final Random _random;
  final _sessions = <String, Session>{};

  /// Creates a session of [agent].
  Session create(AgentDefinition agent) {
    final id = [
      for (var i = 0; i < 16; i++)
        _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    return _sessions[id] = Session(id: id, agent: agent);
  }

  /// The session with [id], or null when there is none.
  Session? operator [](String id) => _sessions[id];

  /// Forgets the session with [id]. Does nothing when there is none.
  void remove(String id) => _sessions.remove(id);
}
