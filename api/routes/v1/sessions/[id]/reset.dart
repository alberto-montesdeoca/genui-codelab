import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

/// `POST /v1/sessions/[id]/reset` starts the conversation over: the canvas
/// forgets its surfaces and a chat forgets its history.
Response onRequest(RequestContext context, String id) {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }
  final session = context.read<SessionStore>()[id];
  if (session == null) return Response(statusCode: HttpStatus.notFound);
  session.reset();
  return Response(statusCode: HttpStatus.noContent);
}
