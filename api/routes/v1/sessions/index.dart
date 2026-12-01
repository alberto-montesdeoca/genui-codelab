import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

/// `POST /v1/sessions` with `{"agentId": "..."}` creates a session.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }
  final body = await readJsonObject(context.request);
  final agentId = body?['agentId'];
  final session = agentId is String
      ? context.read<AgentService>().createSession(agentId)
      : null;
  if (session == null) {
    return Response.json(
      statusCode: HttpStatus.badRequest,
      body: {'error': 'Unknown or missing "agentId": $agentId'},
    );
  }
  return Response.json(
    statusCode: HttpStatus.created,
    body: {'sessionId': session.id},
  );
}
