import 'package:genui_api/src/agent_client.dart';
import 'package:genui_api/src/agent_event.dart';

/// A conversation with one agent. The server session starts with the first
/// message and starts again if the server forgot it.
class AgentSession {
  new({required this.client, required this.agentId});

  final AgentClient client;
  final String agentId;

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
    } on SessionNotFoundException {
      _id = null;
    } on AgentApiException {
      // Most likely still answering: a new session starts clean anyway.
      await close();
    }
  }

  /// Ends the server session, if there is one. It does not close [client].
  Future<void> close() async {
    final id = _id;
    _id = null;
    if (id == null) return;
    try {
      await client.deleteSession(id);
    } on Object {
      // Nothing to recover: the server expires old sessions anyway.
    }
  }

  Future<String> _ensure() async => _id ??= await client.createSession(agentId);

  Stream<AgentEvent> _withSession(
    Stream<AgentEvent> Function(String id) call,
  ) async* {
    // `await for`, not `yield*`: only it throws the stream's errors here.
    try {
      await for (final event in call(await _ensure())) {
        yield event;
      }
    } on SessionNotFoundException {
      // The history is lost with the old session; the conversation goes on.
      _id = null;
      yield* call(await _ensure());
    }
  }
}
