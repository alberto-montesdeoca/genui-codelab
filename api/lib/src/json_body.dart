import 'dart:io';

import 'package:dart_frog/dart_frog.dart';

/// The JSON object in [request]'s body, or null if it is not one.
Future<Map<String, Object?>?> readJsonObject(Request request) async {
  try {
    final json = await request.json();
    return json is Map ? json.cast<String, Object?>() : null;
  } on FormatException {
    return null;
  }
}

Response busyResponse() => Response.json(
  statusCode: HttpStatus.conflict,
  body: {'error': 'The session is still answering. Wait for it to finish.'},
);
