import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:genui_api/genui_api.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../routes/v1/sessions/[id]/messages.dart' as messages_route;
import '../helpers.dart';

void main() {
  test('sends each line as it is ready, not when the answer ends', () async {
    // The model sends its first chunk and then waits, like a slow answer.
    final release = Completer<void>();
    final model = MockModelClient();
    when(
      () => model.generate(
        systemPrompt: any(named: 'systemPrompt'),
        history: any(named: 'history'),
      ),
    ).thenAnswer((_) async* {
      yield validChunks.join();
      await release.future;
    });

    final service = AgentService(model: model);
    final session = service.createSession(chatAgentId)!;
    final handler = ((RequestContext context) => messages_route.onRequest(
      context,
      session.id,
    )).use(cors()).use(provider<AgentService>((_) => service));
    final server = await serve(handler, InternetAddress.loopbackIPv4, 0);
    final client = HttpClient();
    addTearDown(() async {
      release.complete();
      client.close(force: true);
      await server.close(force: true);
    });

    final request = await client.postUrl(
      Uri.parse('http://localhost:${server.port}/'),
    );
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode({'text': 'hello'}));
    final response = await request.close();
    // The CORS middleware does not stop the streaming, nor drop the headers.
    expect(response.headers.value('access-control-allow-origin'), equals('*'));
    expect(
      response.headers.contentType?.mimeType,
      equals('application/x-ndjson'),
    );
    expect(response.headers.value('cache-control'), equals('no-cache'));

    // The first events arrive while the model is still "thinking".
    final first = await decodeNdjson(response).first.timeout(
      const Duration(seconds: 5),
      onTimeout: () => throw TestFailure(
        'Nothing arrived before the answer ended: the output is buffered.',
      ),
    );
    expect(first, isA<TextEvent>());
  });
}
