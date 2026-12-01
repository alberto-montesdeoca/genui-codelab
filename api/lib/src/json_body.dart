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
