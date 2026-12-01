import 'dart:convert';

import 'package:genui_api/genui_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

http.StreamedResponse _ndjson(List<AgentEvent> events, {int status = 200}) {
  final lines = events.map(encodeNdjsonLine).join();
  return http.StreamedResponse(Stream.value(utf8.encode(lines)), status);
}

http.StreamedResponse _text(String body, int status) =>
    http.StreamedResponse(Stream.value(utf8.encode(body)), status);

void main() {
  final baseUrl = Uri.parse('http://localhost:8080');

  group('AgentClient', () {
    late List<http.Request> requests;

    AgentClient clientAnswering(
      Future<http.StreamedResponse> Function(http.Request request) answer,
    ) {
      requests = [];
      return AgentClient(
        baseUrl: baseUrl,
        httpClient: MockClient.streaming((request, body) async {
          final copy = http.Request(request.method, request.url)
            ..headers.addAll(request.headers)
            ..body = utf8.decode(await body.expand((c) => c).toList());
          requests.add(copy);
          return await answer(copy);
        }),
      );
    }

    test('creates a session of an agent', () async {
      final client = clientAnswering(
        (_) async => _text('{"sessionId":"abc"}', 201),
      );
      expect(await client.createSession('travel'), equals('abc'));
      expect(requests.single.method, equals('POST'));
      expect(requests.single.url.path, equals('/v1/sessions'));
      expect(jsonDecode(requests.single.body), {'agentId': 'travel'});
    });

    test('asks for a protocol only when it is given', () async {
      final client = clientAnswering(
        (_) async => _text('{"sessionId":"abc"}', 201),
      );
      await client.createSession('chat', protocol: '0.9');
      expect(jsonDecode(requests.single.body), {
        'agentId': 'chat',
        'protocol': '0.9',
      });
    });

    test('reports the server error when it cannot create a session', () {
      final client = clientAnswering(
        (_) async => _text('{"error":"Unknown agent"}', 400),
      );
      expect(
        client.createSession('nope'),
        throwsA(
          isA<AgentApiException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.message, 'message', 'Unknown agent'),
        ),
      );
    });

    test('rejects a created session without an id', () {
      final client = clientAnswering((_) async => _text('{}', 201));
      expect(client.createSession('chat'), throwsA(isA<AgentApiException>()));
    });

    test('streams the events of a message', () async {
      final client = clientAnswering(
        (_) async => _ndjson([const TextEvent('hi'), const DoneEvent()]),
      );
      final events = await client.sendMessage('abc', 'hello').toList();
      expect(events.map((e) => e.runtimeType), [TextEvent, DoneEvent]);
      expect(requests.single.url.path, equals('/v1/sessions/abc/messages'));
      expect(jsonDecode(requests.single.body), {'text': 'hello'});
    });

    test('sends an action as it is', () async {
      final client = clientAnswering((_) async => _ndjson([const DoneEvent()]));
      const action = {
        'version': '1.0',
        'action': {'name': 'book'},
      };
      await client.sendAction('abc', action).toList();
      expect(requests.single.url.path, equals('/v1/sessions/abc/actions'));
      expect(jsonDecode(requests.single.body), equals(action));
    });

    test('says the session is gone on a 404', () {
      final client = clientAnswering((_) async => _text('', 404));
      expect(
        client.sendMessage('abc', 'hi').toList(),
        throwsA(isA<SessionNotFoundException>()),
      );
    });

    test('reports an error status while streaming starts', () {
      final client = clientAnswering(
        (_) async => _text('{"error":"The session is still answering."}', 409),
      );
      expect(
        client.sendMessage('abc', 'hi').toList(),
        throwsA(
          isA<AgentApiException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having((e) => e.message, 'message', contains('still')),
        ),
      );
    });

    test('uses the body as the message when it is not JSON', () {
      final client = clientAnswering((_) async => _text('Bad gateway', 502));
      expect(
        client.sendMessage('abc', 'hi').toList(),
        throwsA(
          isA<AgentApiException>().having(
            (e) => e.message,
            'message',
            'Bad gateway',
          ),
        ),
      );
    });

    test('resets and deletes a session', () async {
      final client = clientAnswering((_) async => _text('', 204));
      await client.resetSession('abc');
      await client.deleteSession('abc');
      expect(requests.map((r) => '${r.method} ${r.url.path}'), [
        'POST /v1/sessions/abc/reset',
        'DELETE /v1/sessions/abc',
      ]);
    });

    test('says the session is gone when resetting or deleting', () {
      final client = clientAnswering((_) async => _text('', 404));
      expect(
        client.resetSession('abc'),
        throwsA(isA<SessionNotFoundException>()),
      );
      expect(
        client.deleteSession('abc'),
        throwsA(isA<SessionNotFoundException>()),
      );
    });

    test('reports an unexpected status when resetting', () {
      final client = clientAnswering(
        (_) async => _text('{"error":"busy"}', 409),
      );
      expect(client.resetSession('abc'), throwsA(isA<AgentApiException>()));
    });

    test('describes its exceptions', () {
      expect(
        const AgentApiException(409, 'busy').toString(),
        equals('AgentApiException(409): busy'),
      );
      expect(
        const SessionNotFoundException('abc').toString(),
        equals('SessionNotFoundException(abc)'),
      );
    });

    test('builds its own http client when none is given', () {
      expect(AgentClient(baseUrl: baseUrl).baseUrl, equals(baseUrl));
    });

    test('keeps the path of the base url', () async {
      requests = [];
      final client = AgentClient(
        baseUrl: Uri.parse('https://example.com/api/'),
        httpClient: MockClient((request) async {
          requests.add(http.Request(request.method, request.url));
          return http.Response('{"sessionId":"abc"}', 201);
        }),
      );
      await client.createSession('chat');
      expect(requests.single.url.path, equals('/api/v1/sessions'));
    });

    test('says the session is gone when an action finds none', () {
      final client = clientAnswering((_) async => _text('', 404));
      expect(
        client.sendAction('abc', {'version': '1.0'}).toList(),
        throwsA(isA<SessionNotFoundException>()),
      );
    });

    test('sends json', () async {
      final client = clientAnswering((_) async => _ndjson([const DoneEvent()]));
      await client.sendMessage('abc', 'hi').toList();
      expect(requests.single.headers['content-type'], contains('json'));
    });
  });
}
