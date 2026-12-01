import 'dart:convert';

import 'package:genui_api/genui_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  late List<String> calls;
  late List<Object?> createBodies;
  late Set<String> knownSessions;
  late int created;
  late int resetStatus;
  late AgentSession session;

  http.StreamedResponse text(String body, int status) =>
      http.StreamedResponse(Stream.value(utf8.encode(body)), status);

  setUp(() {
    calls = [];
    createBodies = [];
    knownSessions = {};
    created = 0;
    resetStatus = 204;
    final client = AgentClient(
      baseUrl: Uri.parse('http://localhost:8080'),
      httpClient: MockClient.streaming((request, body) async {
        final sent = utf8.decode(await body.expand((c) => c).toList());
        final path = request.url.path;
        calls.add('${request.method} $path');
        if (path == '/v1/sessions') {
          createBodies.add(jsonDecode(sent));
          final id = 's${created += 1}';
          knownSessions.add(id);
          return text('{"sessionId":"$id"}', 201);
        }
        final id = path.split('/')[3];
        if (!knownSessions.contains(id)) return text('', 404);
        if (path.endsWith('/messages') || path.endsWith('/actions')) {
          return text(encodeNdjsonLine(const DoneEvent()), 200);
        }
        if (path.endsWith('/reset') && resetStatus != 204) {
          return text('{"error":"busy"}', resetStatus);
        }
        return text('', 204);
      }),
    );
    session = AgentSession(client: client, agentId: 'chat');
  });

  test('starts the server session with the first message only', () async {
    expect(calls, isEmpty);
    await session.send('one').toList();
    await session.send('two').toList();
    expect(calls, [
      'POST /v1/sessions',
      'POST /v1/sessions/s1/messages',
      'POST /v1/sessions/s1/messages',
    ]);
  });

  test('sends actions to the same session', () async {
    await session.send('one').toList();
    await session.sendAction({'version': '1.0'}).toList();
    expect(calls.last, equals('POST /v1/sessions/s1/actions'));
  });

  test('starts a new session when the server forgot it', () async {
    await session.send('one').toList();
    knownSessions.clear();
    final events = await session.send('two').toList();
    expect(events.single, isA<DoneEvent>());
    expect(calls.last, equals('POST /v1/sessions/s2/messages'));
    expect(created, equals(2));
  });

  test('does not hide errors other than a lost session', () async {
    final failing = AgentSession(
      client: AgentClient(
        baseUrl: Uri.parse('http://localhost:8080'),
        httpClient: MockClient.streaming((request, body) async {
          return request.url.path == '/v1/sessions'
              ? text('{"sessionId":"x"}', 201)
              : text('{"error":"busy"}', 409);
        }),
      ),
      agentId: 'chat',
    );
    expect(failing.send('hi').toList(), throwsA(isA<AgentApiException>()));
  });

  test('resets the server session', () async {
    await session.send('one').toList();
    await session.reset();
    expect(calls.last, equals('POST /v1/sessions/s1/reset'));
  });

  test('starts clean when the server refuses to reset', () async {
    await session.send('one').toList();
    resetStatus = 409;
    await session.reset();
    expect(calls.last, equals('DELETE /v1/sessions/s1'));
    await session.send('two').toList();
    expect(calls.last, equals('POST /v1/sessions/s2/messages'));
  });

  test('has nothing to reset before the first message', () async {
    await session.reset();
    expect(calls, isEmpty);
  });

  test('forgets a session the server lost when resetting', () async {
    await session.send('one').toList();
    knownSessions.clear();
    await session.reset();
    await session.send('two').toList();
    expect(calls.last, equals('POST /v1/sessions/s2/messages'));
  });

  test('ends the server session on close', () async {
    await session.send('one').toList();
    await session.close();
    expect(calls.last, equals('DELETE /v1/sessions/s1'));
    await session.close();
    expect(calls.where((c) => c.startsWith('DELETE')), hasLength(1));
  });

  test('closing does not fail when the server is gone', () async {
    await session.send('one').toList();
    knownSessions.clear();
    await expectLater(session.close(), completes);
  });

  test('gives up when a new session is lost too', () async {
    await session.send('one').toList();
    final lost = AgentSession(
      client: AgentClient(
        baseUrl: Uri.parse('http://localhost:8080'),
        httpClient: MockClient.streaming((request, body) async {
          return request.url.path == '/v1/sessions'
              ? text('{"sessionId":"x"}', 201)
              : text('', 404);
        }),
      ),
      agentId: 'chat',
    );
    expect(lost.send('hi').toList(), throwsA(isA<SessionNotFoundException>()));
  });

  test('asks for its protocol on every session it creates', () async {
    final v09 = AgentSession(
      client: AgentClient(
        baseUrl: Uri.parse('http://localhost:8080'),
        httpClient: MockClient.streaming((request, body) async {
          final sent = utf8.decode(await body.expand((c) => c).toList());
          if (request.url.path == '/v1/sessions') {
            createBodies.add(jsonDecode(sent));
            return text('{"sessionId":"s${createBodies.length}"}', 201);
          }
          // The first session is forgotten, so the retry creates another.
          return request.url.path.contains('/s1/')
              ? text('', 404)
              : text(encodeNdjsonLine(const DoneEvent()), 200);
        }),
      ),
      agentId: 'travel',
      protocol: '0.9',
    );
    await v09.send('hi').toList();
    expect(createBodies, [
      {'agentId': 'travel', 'protocol': '0.9'},
      {'agentId': 'travel', 'protocol': '0.9'},
    ]);
  });

  test('sends no protocol when it has none', () async {
    await session.send('one').toList();
    expect(createBodies, [
      {'agentId': 'chat'},
    ]);
  });

  test('closing before any message does nothing', () async {
    await session.close();
    expect(calls, isEmpty);
  });
}
