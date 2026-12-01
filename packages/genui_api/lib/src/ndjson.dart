import 'dart:convert';

import 'package:genui_api/src/agent_event.dart';

const ndjsonContentType = 'application/x-ndjson';

String encodeNdjsonLine(AgentEvent event) => '${jsonEncode(event.toJson())}\n';

/// Reads events as each line arrives, skipping blank lines. Throws a
/// [FormatException] on a line that is not a known event.
Stream<AgentEvent> decodeNdjson(Stream<List<int>> bytes) async* {
  // A byte stream can be a `Stream<Uint8List>` at runtime, which
  // `utf8.decoder` rejects as is.
  final lines = bytes
      .cast<List<int>>()
      .transform(utf8.decoder)
      .transform(const LineSplitter());
  await for (final line in lines) {
    if (line.trim().isEmpty) continue;
    final json = jsonDecode(line);
    if (json is! Map) {
      throw FormatException('An NDJSON line must be an object: $line');
    }
    yield AgentEvent.fromJson(json.cast<String, Object?>());
  }
}
