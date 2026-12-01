import 'dart:io';

import 'package:dart_frog/dart_frog.dart';

/// The JSON object in the body of [request], or null when the body is not
/// valid JSON or not an object.
Future<Map<String, Object?>?> readJsonObject(Request request) async {
  try {
    final json = await request.json();
    return json is Map ? json.cast<String, Object?>() : null;
  } on FormatException {
    return null;
  }
}

/// The answer to a turn that starts while the session is still answering.
Response busyResponse() => Response.json(
  statusCode: HttpStatus.conflict,
  body: {'error': 'The session is still answering. Wait for it to finish.'},
);
