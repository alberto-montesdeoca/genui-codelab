import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../../routes/v1/sessions/[id]/index.dart' as session_route;
import '../../routes/v1/sessions/index.dart' as sessions_route;
import 'route_helpers.dart';

void main() {
  group('POST /v1/sessions', () {
    test('creates a session of the agent and returns its id', () async {
      final h = Harness(body: {'agentId': 'travel'});
      final response = await sessions_route.onRequest(h.context);
      expect(response.statusCode, equals(HttpStatus.created));
      final id = (await response.json() as Map)['sessionId'] as String;
      expect(h.store[id]!.agent.id, equals('travel'));
    });

    test('rejects an unknown agent', () async {
      final h = Harness(body: {'agentId': 'nope'});
      final response = await sessions_route.onRequest(h.context);
      expect(response.statusCode, equals(HttpStatus.badRequest));
    });

    test('rejects a missing agent id', () async {
      final h = Harness(body: <String, Object?>{});
      final response = await sessions_route.onRequest(h.context);
      expect(response.statusCode, equals(HttpStatus.badRequest));
    });

    test('rejects a body that is not valid JSON', () async {
      final h = Harness(invalidJson: true);
      final response = await sessions_route.onRequest(h.context);
      expect(response.statusCode, equals(HttpStatus.badRequest));
    });

    test('rejects a body that is not an object', () async {
      final h = Harness(body: [1, 2]);
      final response = await sessions_route.onRequest(h.context);
      expect(response.statusCode, equals(HttpStatus.badRequest));
    });

    test('only accepts POST', () async {
      final h = Harness(method: HttpMethod.get);
      final response = await sessions_route.onRequest(h.context);
      expect(response.statusCode, equals(HttpStatus.methodNotAllowed));
    });
  });

  group('DELETE /v1/sessions/[id]', () {
    test('ends the session', () {
      final h = Harness(method: HttpMethod.delete);
      final session = h.newSession();
      final response = session_route.onRequest(h.context, session.id);
      expect(response.statusCode, equals(HttpStatus.noContent));
      expect(h.store[session.id], isNull);
    });

    test('is fine with a session that is already gone', () {
      final h = Harness(method: HttpMethod.delete);
      final response = session_route.onRequest(h.context, 'gone');
      expect(response.statusCode, equals(HttpStatus.noContent));
    });

    test('only accepts DELETE', () {
      final h = Harness(method: HttpMethod.get);
      final response = session_route.onRequest(h.context, 'x');
      expect(response.statusCode, equals(HttpStatus.methodNotAllowed));
    });
  });
}
