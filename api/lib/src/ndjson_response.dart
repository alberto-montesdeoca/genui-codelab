import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:genui_api/genui_api.dart';

/// A response that streams [events] as NDJSON, one line per event.
///
/// Output buffering is off: Dart's default would hold the lines back until
/// the answer ends, which defeats the streaming.
Response ndjsonResponse(Stream<AgentEvent> events) => Response.stream(
  headers: {'content-type': ndjsonContentType, 'cache-control': 'no-cache'},
  bufferOutput: false,
  body: events.map((event) => utf8.encode(encodeNdjsonLine(event))),
);
