import 'dart:convert';

import 'package:genui_api/genui_api.dart';
import 'package:test/test.dart';

void main() {
  group('AgentEvent', () {
    final events = <AgentEvent>[
      const TextEvent('Hello'),
      const A2uiEvent({
        'version': 'v1.0',
        'createSurface': {'surfaceId': 's1'},
      }),
      const ResetEvent(),
      const ErrorEvent(code: 'X', message: 'boom'),
      const ErrorEvent(
        code: 'X',
        message: 'boom',
        partial: [
          TextEvent('half'),
          A2uiEvent({'a': 1}),
        ],
      ),
      const DoneEvent(),
    ];

    test('round-trips every event through JSON', () {
      for (final event in events) {
        final copy = AgentEvent.fromJson(
          jsonDecode(jsonEncode(event.toJson())) as Map<String, Object?>,
        );
        expect(copy.toJson(), equals(event.toJson()));
        expect(copy.runtimeType, equals(event.runtimeType));
      }
    });

    test('writes the type of each event', () {
      expect([
        for (final event in events) event.toJson()['type'],
      ], equals(['text', 'a2ui', 'reset', 'error', 'error', 'done']));
    });

    test('reads the partial results of an error', () {
      final error = AgentEvent.fromJson(events[4].toJson()) as ErrorEvent;
      expect(error.partial, hasLength(2));
      expect(error.partial.first, isA<TextEvent>());
      expect(error.partial.last, isA<A2uiEvent>());
    });

    test('reads an error with no partial results', () {
      final error = AgentEvent.fromJson({
        'type': 'error',
        'code': 'X',
        'message': 'm',
      }) as ErrorEvent;
      expect(error.partial, isEmpty);
    });

    test('rejects an unknown type', () {
      expect(
        () => AgentEvent.fromJson({'type': 'nope'}),
        throwsFormatException,
      );
    });

    test('rejects an event with a missing or mistyped field', () {
      expect(
        () => AgentEvent.fromJson({'type': 'text'}),
        throwsFormatException,
      );
      expect(
        () => AgentEvent.fromJson({'type': 'a2ui', 'message': 'x'}),
        throwsFormatException,
      );
    });
  });

  group('ndjson', () {
    test('writes one line per event', () {
      final line = encodeNdjsonLine(const TextEvent('hi'));
      expect(line, equals('{"type":"text","text":"hi"}\n'));
    });

    test('decodes events split across chunks, skipping blank lines', () async {
      final text =
          '${encodeNdjsonLine(const TextEvent('a'))}\n'
          '${encodeNdjsonLine(const DoneEvent())}';
      final bytes = utf8.encode(text);
      final chunks = Stream.fromIterable([
        bytes.sublist(0, 10),
        bytes.sublist(10),
      ]);
      final events = await decodeNdjson(chunks).toList();
      expect(events.map((e) => e.runtimeType), [TextEvent, DoneEvent]);
    });

    test('rejects a line that is not an object', () {
      final chunks = Stream.value(utf8.encode('[1]\n'));
      expect(decodeNdjson(chunks).toList(), throwsFormatException);
    });
  });

  test('agent ids are the ones the server registers', () {
    expect([
      uiGeneratorAgentId,
      chatAgentId,
      travelAgentId,
    ], equals(['ui-generator', 'chat', 'travel']));
  });
}
