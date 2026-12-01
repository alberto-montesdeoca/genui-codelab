import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:genui_api/genui_api.dart';
import 'package:test/test.dart';

import '../../routes/v1/sessions/[id]/actions.dart' as actions_route;
import '../../routes/v1/sessions/[id]/messages.dart' as messages_route;
import '../../routes/v1/sessions/[id]/reset.dart' as reset_route;
import '../helpers.dart';
import 'route_helpers.dart';

void main() {
  group('POST /v1/sessions/[id]/messages', () {
    test('streams the answer as NDJSON', () async {
      final h = Harness(body: {'text': 'hello'});
      answerWith(h.model, [validChunks]);
      final response = await messages_route.onRequest(
        h.context,
        h.newSession().id,
      );
      expect(response.statusCode, equals(HttpStatus.ok));
      expect(response.headers['content-type'], equals('application/x-ndjson'));
      expect(response.headers['cache-control'], equals('no-cache'));
      final events = await eventsOf(response);
      expect(events.map((e) => e.runtimeType), [
        TextEvent,
        A2uiEvent,
        DoneEvent,
      ]);
    });

    test('is a 404 for an unknown session', () async {
      final h = Harness(body: {'text': 'hello'});
      final response = await messages_route.onRequest(h.context, 'nope');
      expect(response.statusCode, equals(HttpStatus.notFound));
    });

    for (final (name, body) in <(String, Object?)>[
      ('missing', <String, Object?>{}),
      ('blank', {'text': '  '}),
      ('not a string', {'text': 1}),
      ('too long', {'text': 'x' * (AgentService.maxTextLength + 1)}),
    ]) {
      test('rejects a text that is $name', () async {
        final h = Harness(body: body);
        final response = await messages_route.onRequest(
          h.context,
          h.newSession().id,
        );
        expect(response.statusCode, equals(HttpStatus.badRequest));
      });
    }

    test('is a 409 while the session is still answering', () async {
      final h = Harness(body: {'text': 'hello'});
      final session = h.newSession()..busy = true;
      final response = await messages_route.onRequest(h.context, session.id);
      expect(response.statusCode, equals(HttpStatus.conflict));
    });

    test('only accepts POST', () async {
      final h = Harness(method: HttpMethod.get);
      final response = await messages_route.onRequest(h.context, 'x');
      expect(response.statusCode, equals(HttpStatus.methodNotAllowed));
    });
  });

  group('POST /v1/sessions/[id]/actions', () {
    final action = {
      'version': '1.0',
      'action': {
        'name': 'book',
        'surfaceId': 's1',
        'sourceComponentId': 'btn',
        'timestamp': '2026-01-01T00:00:00.000Z',
        'context': {'flight': 'LX123'},
      },
    };

    test('streams the answer to the action as NDJSON', () async {
      final h = Harness(body: action);
      answerWith(h.model, [validChunks]);
      final response = await actions_route.onRequest(
        h.context,
        h.newSession().id,
      );
      final events = await eventsOf(response);
      expect(events.last, isA<DoneEvent>());
      expect(events.whereType<A2uiEvent>(), hasLength(1));
    });

    test('is a 404 for an unknown session', () async {
      final h = Harness(body: action);
      final response = await actions_route.onRequest(h.context, 'nope');
      expect(response.statusCode, equals(HttpStatus.notFound));
    });

    test('is a 409 while the session is still answering', () async {
      final h = Harness(body: action);
      final session = h.newSession()..busy = true;
      final response = await actions_route.onRequest(h.context, session.id);
      expect(response.statusCode, equals(HttpStatus.conflict));
    });

    test('rejects a body that is not an object', () async {
      final h = Harness(body: 'nope');
      final response = await actions_route.onRequest(
        h.context,
        h.newSession().id,
      );
      expect(response.statusCode, equals(HttpStatus.badRequest));
    });

    test('only accepts POST', () async {
      final h = Harness(method: HttpMethod.get);
      final response = await actions_route.onRequest(h.context, 'x');
      expect(response.statusCode, equals(HttpStatus.methodNotAllowed));
    });
  });

  group('POST /v1/sessions/[id]/reset', () {
    test('starts the conversation over', () {
      final h = Harness();
      final session = h.newSession()..history.add((fromUser: true, text: 'hi'));
      final response = reset_route.onRequest(h.context, session.id);
      expect(response.statusCode, equals(HttpStatus.noContent));
      expect(session.history, isEmpty);
    });

    test('is a 404 for an unknown session', () {
      final response = reset_route.onRequest(Harness().context, 'nope');
      expect(response.statusCode, equals(HttpStatus.notFound));
    });

    test('is a 409 while the session is still answering', () {
      final h = Harness();
      final session = h.newSession()
        ..busy = true
        ..history.add((fromUser: true, text: 'hi'));
      final response = reset_route.onRequest(h.context, session.id);
      expect(response.statusCode, equals(HttpStatus.conflict));
      expect(session.history, isNotEmpty);
    });

    test('only accepts POST', () {
      final h = Harness(method: HttpMethod.get);
      final response = reset_route.onRequest(h.context, 'x');
      expect(response.statusCode, equals(HttpStatus.methodNotAllowed));
    });
  });
}
