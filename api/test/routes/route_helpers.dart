import 'dart:convert';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:genui_api/genui_api.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers.dart';

class MockRequestContext extends Mock implements RequestContext;

class MockRequest extends Mock implements Request;

/// A route's world: a store, a fake model and a request with a method and a
/// JSON body.
class Harness {
  new({
    HttpMethod method = HttpMethod.post,
    Object? body,
    bool invalidJson = false,
  }) {
    final request = MockRequest();
    when(() => request.method).thenReturn(method);
    when(request.json)
        .thenAnswer((_) async => invalidJson ? jsonDecode('{') : body);
    when(() => context.request).thenReturn(request);
    when(() => context.read<AgentService>()).thenReturn(service);
  }

  final context = MockRequestContext();
  final model = MockModelClient();
  late final service = AgentService(model: model);

  SessionStore get store => service.sessions;

  Session newSession([String agentId = chatAgentId]) =>
      service.createSession(agentId)!;
}

/// The events of a streamed NDJSON [response].
Future<List<AgentEvent>> eventsOf(Response response) =>
    decodeNdjson(response.bytes()).toList();
