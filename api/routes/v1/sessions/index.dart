import 'dart:io';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }
  final body = await readJsonObject(context.request);
  final agentId = body?['agentId'];
  final wire = body?['protocol'];
  // Missing means v1.0; anything but a known string is a mistake.
  final protocol = body == null || !body.containsKey('protocol')
      ? A2uiProtocolVersion.v1_0
      : wire is String
      ? sessionProtocols[wire]
      : null;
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
