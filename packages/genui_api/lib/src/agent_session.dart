import 'package:genui_api/src/agent_client.dart';
import 'package:genui_api/src/agent_event.dart';

/// A conversation with one agent. It starts with the first message, and
/// starts again if the server forgot it.
class AgentSession {
  new({required this.client, required this.agentId, this.protocol});

  final AgentClient client;
  final String agentId;

  /// The A2UI version asked for on every new server session; see
  /// [AgentClient.createSession].
  final String? protocol;

  String? _id;

  Stream<AgentEvent> send(String text) =>
      _withSession((id) => client.sendMessage(id, text));

  /// [action] is an A2UI `ActionMessage` as JSON.
  Stream<AgentEvent> sendAction(Map<String, Object?> action) =>
      _withSession((id) => client.sendAction(id, action));

  Future<void> reset() async {
    final id = _id;
    if (id == null) return;
    try {
      await client.resetSession(id);
    } on Object {
      // Maybe still answering: a new session starts clean anyway.
      await close();
    }
  }

  /// Ends the server session, if there is one.
  Future<void> close() async {
    final id = _id;
    _id = null;
    if (id == null) return;
    try {
      await client.deleteSession(id);
    } on Object {
      // The server drops old sessions anyway.
    }
  }

  Future<String> _ensure() async =>
      _id ??= await client.createSession(agentId, protocol: protocol);

  Stream<AgentEvent> _withSession(
    Stream<AgentEvent> Function(String id) call,
  ) async* {
    // `await for`, not `yield*`: `yield*` would skip the catch below.
    try {
      await for (final event in call(await _ensure())) {
        yield event;
      }
    } on SessionNotFoundException {
      // The history went with the old session.
      _id = null;
      yield* call(await _ensure());
    }
  }
}
