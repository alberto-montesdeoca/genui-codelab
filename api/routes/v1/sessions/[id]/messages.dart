import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

/// `POST /v1/sessions/[id]/messages` with `{"text": "..."}` streams the
/// agent's answer as NDJSON.
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }
  final session = context.read<SessionStore>()[id];
  if (session == null) return Response(statusCode: HttpStatus.notFound);
  final text = (await readJsonObject(context.request))?['text'];
  if (text is! String || text.trim().isEmpty) {
    return Response.json(
      statusCode: HttpStatus.badRequest,
      body: {'error': 'Missing "text".'},
    );
  }
  return ndjsonResponse(context.read<AgentService>().send(session, text));
}
