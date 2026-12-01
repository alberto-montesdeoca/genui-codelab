import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:genui_api/genui_api.dart';

/// Streams [events] as NDJSON. Buffering is off: the default holds the lines
/// back until the answer ends.
Response ndjsonResponse(Stream<AgentEvent> events) => Response.stream(
  headers: {'content-type': ndjsonContentType, 'cache-control': 'no-cache'},
  bufferOutput: false,
  body: events.map((event) => utf8.encode(encodeNdjsonLine(event))),
);
