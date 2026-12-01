import 'dart:async';
import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:genui_api/genui_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A request the fake server received, with its decoded JSON body.
typedef Received = ({String method, String path, Object? body});

/// A fake backend: it answers every message and action with the next of
/// [answers], and records what the app sent.
class FakeAgent {
  new({List<List<AgentEvent>> answers = const []}) : answers = [...answers];

  final List<List<AgentEvent>> answers;
  final received = <Received>[];

  /// When set, answers the next message or action instead of [answers].
  Future<http.StreamedResponse> Function()? override;

  late final client = AgentClient(
    baseUrl: Uri.parse('http://localhost:8080'),
    httpClient: MockClient.streaming(_handle),
  );

  List<Received> get messages => [
    for (final r in received)
      if (r.path.endsWith('/messages')) r,
  ];

  List<Received> get actions => [
    for (final r in received)
      if (r.path.endsWith('/actions')) r,
  ];

  Future<http.StreamedResponse> _handle(
    http.BaseRequest request,
    http.ByteStream body,
  ) async {
    final text = utf8.decode(await body.expand((chunk) => chunk).toList());
    final path = request.url.path;
    received.add((
      method: request.method,
      path: path,
      body: text.isEmpty ? null : jsonDecode(text),
    ));
    if (path == '/v1/sessions') return _text('{"sessionId":"s1"}', 201);
    if (path.endsWith('/messages') || path.endsWith('/actions')) {
      final custom = override;
      if (custom != null) return await custom();
      final events = answers.isEmpty ? <AgentEvent>[] : answers.removeAt(0);
      return _text(events.map(encodeNdjsonLine).join(), 200);
    }
    return _text('', 204);
  }

  http.StreamedResponse _text(String body, int status) =>
      http.StreamedResponse(Stream.value(utf8.encode(body)), status);
}

/// A basic-catalog surface with a single text.
A2uiEvent textSurface(String surfaceId, String text) => A2uiEvent({
  'version': '1.0',
  'createSurface': {
    'surfaceId': surfaceId,
    'catalogId': BasicCatalog.v1_0Id,
    'components': [
      {'id': 'root', 'component': 'Text', 'text': text},
    ],
  },
});

/// A basic-catalog surface with a button that dispatches the action [name].
A2uiEvent buttonSurface(String surfaceId, String label, String name) =>
    A2uiEvent({
      'version': '1.0',
      'createSurface': {
        'surfaceId': surfaceId,
        'catalogId': BasicCatalog.v1_0Id,
        'components': [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['button'],
          },
          {
            'id': 'button',
            'component': 'Button',
            'child': 'label',
            'action': {
              'event': {
                'name': name,
                'context': {'picked': 'one'},
              },
            },
          },
          {'id': 'label', 'component': 'Text', 'text': label},
        ],
      },
    });
