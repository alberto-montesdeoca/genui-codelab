import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

Response onRequest(RequestContext context, String id) {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }
  final service = context.read<AgentService>();
  final session = service.session(id);
  if (session == null) return Response(statusCode: HttpStatus.notFound);
  try {
    service.resetSession(session);
  } on SessionBusyException {
    return busyResponse();
  }
  return Response(statusCode: HttpStatus.noContent);
}
