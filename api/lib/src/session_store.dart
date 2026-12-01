import 'dart:math';

import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:api/src/agents.dart';
import 'package:api/src/model_client.dart';

class Session {
  new({required this.id, required this.agent})
    : canvasState = agent.mode == AgentMode.canvas
          ? agent.processor.createState()
          : null;

  final String id;
  final AgentDefinition agent;

  /// Canvas only: lets each turn update the surfaces of earlier turns.
  RendererState? canvasState;

  /// Chat only: the conversation so far.
  final List<ChatMessage> history = [];

  /// A session takes one turn at a time: its history and state are shared.
  bool busy = false;

  void reset() {
    history.clear();
    if (agent.mode == AgentMode.canvas) {
      canvasState = agent.processor.createState();
    }
  }
}

/// In-memory sessions: lost on restart, one server instance only. It keeps at
/// most [maxSessions], dropping the oldest first.
class SessionStore {
  new({this.maxSessions = 1000, Random? random})
    : _random = random ?? Random.secure();

  final int maxSessions;
  final Random _random;
  final _sessions = <String, Session>{};

  Session create(AgentDefinition agent) {
    final id = [
      for (var i = 0; i < 16; i++)
        _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    if (_sessions.length >= maxSessions) {
      // The first key is the oldest: maps keep insertion order.
      _sessions.remove(_sessions.keys.first);
    }
    return _sessions[id] = Session(id: id, agent: agent);
  }

  Session? operator [](String id) => _sessions[id];

  void remove(String id) => _sessions.remove(id);
}
