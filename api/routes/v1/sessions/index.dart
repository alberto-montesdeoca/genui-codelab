import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }
  final body = await readJsonObject(context.request);
  final agentId = body?['agentId'];
  // Missing means v1.0; anything but a known string is a mistake.
  final wire = body?.containsKey('protocol') ?? false
      ? body!['protocol']
      : '1.0';
  final protocol = sessionProtocols[wire];
  if (protocol == null) {
    return Response.json(
      statusCode: HttpStatus.badRequest,
      body: {'error': 'Unknown "protocol": $wire. Use "0.9" or "1.0".'},
    );
  }
  final session = agentId is String
      ? context.read<AgentService>().createSession(agentId, protocol: protocol)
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
