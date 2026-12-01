import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

/// `POST /v1/sessions/[id]/actions` with an A2UI `ActionMessage` streams the
/// agent's answer as NDJSON.
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }
  final session = context.read<SessionStore>()[id];
  if (session == null) return Response(statusCode: HttpStatus.notFound);
  final message = await readJsonObject(context.request);
  if (message == null) {
    return Response.json(
      statusCode: HttpStatus.badRequest,
      body: {'error': 'The body must be a JSON object.'},
    );
  }
  return ndjsonResponse(
    context.read<AgentService>().handleAction(session, message),
  );
}
