import 'dart:convert';

import 'package:genui_api/src/agent_event.dart';

/// The media type of a stream of events.
const ndjsonContentType = 'application/x-ndjson';

/// Writes [event] as one NDJSON line, newline included.
String encodeNdjsonLine(AgentEvent event) => '${jsonEncode(event.toJson())}\n';

/// Reads the events of an NDJSON byte stream, as each line arrives.
///
/// Blank lines are skipped. Throws a [FormatException] on a line that is not
/// a JSON object or not a known event.
Stream<AgentEvent> decodeNdjson(Stream<List<int>> bytes) async* {
  // `cast` because a byte stream may carry a runtime type such as
  // `Stream<Uint8List>`, which `utf8.decoder` does not accept as is.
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
