import 'dart:convert';

import 'package:genui_api/src/agent_event.dart';
import 'package:genui_api/src/http_client.dart';
import 'package:genui_api/src/ndjson.dart';
import 'package:http/http.dart' as http;

class AgentApiException implements Exception {
  const new(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'AgentApiException($statusCode): $message';
}

/// The server forgot the session, for example after a restart.
class SessionNotFoundException implements Exception {
  const new(this.sessionId);

  final String sessionId;

  @override
  String toString() => 'SessionNotFoundException($sessionId)';
}

class AgentClient {
  new({required this.baseUrl, http.Client? httpClient})
    : _http = httpClient ?? createHttpClient();

  final Uri baseUrl;
  final http.Client _http;

  /// [protocol] is the A2UI version the session speaks, `"0.9"` or `"1.0"`.
  /// Without it the server uses `"1.0"`.
  Future<String> createSession(String agentId, {String? protocol}) async {
    final response = await _http.post(
      _uri('/v1/sessions'),
      headers: _jsonHeaders,
      body: jsonEncode({'agentId': agentId, 'protocol': ?protocol}),
    );
    if (response.statusCode != 201) {
      throw AgentApiException(response.statusCode, _errorOf(response.body));
    }
    final body = jsonDecode(response.body);
    final id = body is Map ? body['sessionId'] : null;
    if (id is! String) {
      throw AgentApiException(response.statusCode, 'No "sessionId" in $body');
    }
    return id;
  }

  /// Throws [SessionNotFoundException] on a 404.
  Stream<AgentEvent> sendMessage(String sessionId, String text) =>
      _stream(sessionId, 'messages', {'text': text});

  /// [action] is an A2UI `ActionMessage` as JSON.
  ///
  /// Throws [SessionNotFoundException] on a 404.
  Stream<AgentEvent> sendAction(
    String sessionId,
    Map<String, Object?> action,
  ) => _stream(sessionId, 'actions', action);

  Future<void> resetSession(String sessionId) async {
    final response = await _http.post(_sessionUri(sessionId, 'reset'));
    _check(response, sessionId, expected: 204);
  }

  Future<void> deleteSession(String sessionId) async {
    final response = await _http.delete(_sessionUri(sessionId));
    _check(response, sessionId, expected: 204);
  }

  Stream<AgentEvent> _stream(
    String sessionId,
    String route,
    Map<String, Object?> body,
  ) async* {
    final request = http.Request('POST', _sessionUri(sessionId, route))
      ..headers.addAll(_jsonHeaders)
      ..body = jsonEncode(body);
    final response = await _http.send(request);
    if (response.statusCode != 200) {
      final text = await response.stream.bytesToString();
      if (response.statusCode == 404) throw SessionNotFoundException(sessionId);
      throw AgentApiException(response.statusCode, _errorOf(text));
    }
    yield* decodeNdjson(response.stream);
  }

  void _check(
    http.Response response,
    String sessionId, {
    required int expected,
  }) {
    if (response.statusCode == expected) return;
    if (response.statusCode == 404) throw SessionNotFoundException(sessionId);
    throw AgentApiException(response.statusCode, _errorOf(response.body));
  }

  /// Keeps the path of [baseUrl], for a server behind a prefix like `/api`.
  Uri _uri(String path) => baseUrl.replace(
    path: '${baseUrl.path.replaceAll(RegExp(r'/+$'), '')}$path',
  );

  Uri _sessionUri(String id, [String? route]) =>
      _uri('/v1/sessions/$id${route == null ? '' : '/$route'}');

  static const _jsonHeaders = {'content-type': 'application/json'};

  /// The server's `{"error": "..."}`, or the body as it is.
  static String _errorOf(String body) {
    try {
      final json = jsonDecode(body);
      if (json is Map && json['error'] is String) {
        return json['error'] as String;
      }
    } on FormatException {
      // Not JSON: the body is the message.
    }
    return body;
  }
}
