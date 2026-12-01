import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';

Response onRequest(RequestContext context, String id) {
  if (context.request.method != HttpMethod.delete) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }
  context.read<AgentService>().endSession(id);
  return Response(statusCode: HttpStatus.noContent);
}
