import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

/// `DELETE /v1/sessions/[id]` ends a session. It is not an error to end one
/// that is already gone.
Response onRequest(RequestContext context, String id) {
  if (context.request.method != HttpMethod.delete) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }
  context.read<AgentService>().endSession(id);
  return Response(statusCode: HttpStatus.noContent);
}
