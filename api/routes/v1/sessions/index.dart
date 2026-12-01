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
  final agent = agentId is String
      ? context.read<AgentRegistry>()[agentId]
      : null;
  if (agent == null) {
    return Response.json(
      statusCode: HttpStatus.badRequest,
      body: {'error': 'Unknown or missing "agentId": $agentId'},
    );
  }
  final session = context.read<SessionStore>().create(agent);
  return Response.json(
    statusCode: HttpStatus.created,
    body: {'sessionId': session.id},
  );
}
