import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:api/api.dart';
import 'package:genui_api/genui_api.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../helpers.dart';

void main() {
  late MockModelClient model;
  late AgentService service;
  late SessionStore store;
  final registry = AgentRegistry.standard();

  setUp(() {
    model = MockModelClient();
    service = AgentService(model: model);
    store = SessionStore();
  });

  Future<List<AgentEvent>> run(Stream<AgentEvent> events) => events.toList();

  List<String> kinds(List<AgentEvent> events) => [
    for (final event in events) event.toJson()['type']! as String,
  ];

  group('canvas', () {
    late Session session;

    setUp(() => session = store.create(registry[uiGeneratorAgentId]!));

    test('streams the prose and the A2UI messages, then done', () async {
      answerWith(model, [validChunks]);
      final events = await run(service.send(session, 'a login form'));
      expect(kinds(events), equals(['text', 'a2ui', 'done']));
      expect(
        (events[1] as A2uiEvent).message['createSurface'],
        containsPair('surfaceId', 's1'),
      );
    });

    test('sends only the prompt, never the earlier turns', () async {
      answerWith(model, [validChunks]);
      await run(service.send(session, 'one'));
      await run(service.send(session, 'two'));
      expect(historiesOf(model), [
        [(fromUser: true, text: 'one')],
        [(fromUser: true, text: 'two')],
      ]);
      expect(session.history, isEmpty);
    });

    test('does not retry a bad answer: it reports the error', () async {
      answerWith(model, [bogusChunks]);
      final events = await run(service.send(session, 'x'));
      expect(kinds(events), equals(['error', 'done']));
      expect((events.first as ErrorEvent).code, equals('VALIDATION_FAILED'));
      verify(
        () => model.generate(
          systemPrompt: any(named: 'systemPrompt'),
          history: any(named: 'history'),
        ),
      ).called(1);
    });

    test('keeps the messages that were valid before the failure', () async {
      answerWith(model, [partiallyValidChunks]);
      final events = await run(service.send(session, 'x'));
      expect(kinds(events), equals(['error', 'done']));
      final error = events.first as ErrorEvent;
      expect(kinds(error.partial), contains('a2ui'));
      expect(
        error.partial.whereType<A2uiEvent>().single.message['createSurface'],
        containsPair('surfaceId', 's1'),
      );
    });

    test('reports a failing model as MODEL_ERROR', () async {
      answerWith(model, [StateError('quota')]);
      final events = await run(service.send(session, 'x'));
      expect(kinds(events), equals(['error', 'done']));
      expect((events.first as ErrorEvent).code, equals('MODEL_ERROR'));
      expect((events.first as ErrorEvent).message, contains('quota'));
    });
  });

  group('chat', () {
    late Session session;

    setUp(() => session = store.create(registry[chatAgentId]!));

    test('keeps the history with the raw answers of the model', () async {
      answerWith(model, [validChunks]);
      await run(service.send(session, 'one'));
      await run(service.send(session, 'two'));
      final histories = historiesOf(model);
      expect(histories.first, [(fromUser: true, text: 'one')]);
      expect(histories.last, [
        (fromUser: true, text: 'one'),
        (fromUser: false, text: validChunks.join()),
        (fromUser: true, text: 'two'),
      ]);
    });

    test(
      'resets and retries a bad answer, showing the model its error',
      () async {
        answerWith(model, [bogusChunks, validChunks]);
        final events = await run(service.send(session, 'x'));
        expect(kinds(events), equals(['reset', 'text', 'a2ui', 'done']));
        final retry = historiesOf(model).last;
        expect(retry, hasLength(3));
        expect(retry[1], (fromUser: false, text: bogusChunks.single));
        expect(retry[2].fromUser, isTrue);
        expect(retry[2].text, startsWith('That answer failed with: '));
        expect(retry[2].text, endsWith('Answer again, fixing it.'));
        // Only the answer that worked stays in the history.
        expect(session.history, [
          (fromUser: true, text: 'x'),
          (fromUser: false, text: validChunks.join()),
        ]);
      },
    );

    test('gives up after ${AgentService.maxRetries} retries', () async {
      answerWith(model, [bogusChunks]);
      final events = await run(service.send(session, 'x'));
      expect(
        kinds(events),
        equals([
          for (var i = 0; i < AgentService.maxRetries; i++) 'reset',
          'error',
          'done',
        ]),
      );
      verify(
        () => model.generate(
          systemPrompt: any(named: 'systemPrompt'),
          history: any(named: 'history'),
        ),
      ).called(AgentService.maxRetries + 1);
      expect(session.history.first, (fromUser: true, text: 'x'));
    });

    test('retries a failing model too', () async {
      answerWith(model, [StateError('boom'), validChunks]);
      final events = await run(service.send(session, 'x'));
      expect(kinds(events).first, equals('reset'));
      expect(kinds(events).last, equals('done'));
      expect(kinds(events), isNot(contains('error')));
    });
  });

  group('handleAction', () {
    Map<String, Object?> action({String version = '1.0'}) => ActionMessage(
      version: version,
      action: A2uiRendererAction(
        name: 'book',
        surfaceId: 's1',
        sourceComponentId: 'btn',
        timestamp: DateTime.utc(2026),
        context: {'flight': 'LX123'},
      ),
    ).toJson().cast<String, Object?>();

    test('sends an action no handler takes to the model as text', () async {
      final session = store.create(registry[chatAgentId]!);
      answerWith(model, [validChunks]);
      final events = await run(service.handleAction(session, action()));
      expect(kinds(events), equals(['text', 'a2ui', 'done']));
      expect(historiesOf(model).single, [
        (
          fromUser: true,
          text:
              'Action "book" from surface s1: '
              '${jsonEncode({'flight': 'LX123'})}',
        ),
      ]);
    });

    test('also works on a canvas session', () async {
      final session = store.create(registry[uiGeneratorAgentId]!);
      answerWith(model, [validChunks]);
      final events = await run(service.handleAction(session, action()));
      expect(kinds(events).last, equals('done'));
      expect(kinds(events), contains('a2ui'));
    });

    test('reports an invalid message without asking the model', () async {
      final session = store.create(registry[chatAgentId]!);
      final events = await run(
        service.handleAction(session, action(version: '9.9')),
      );
      expect(kinds(events), equals(['error', 'done']));
      expect((events.first as ErrorEvent).code, equals('VALIDATION_FAILED'));
      verifyNever(
        () => model.generate(
          systemPrompt: any(named: 'systemPrompt'),
          history: any(named: 'history'),
        ),
      );
    });

    test('answers a call to an agent function without the model', () async {
      final session = store.create(registry[chatAgentId]!);
      final events = await run(
        service.handleAction(session, {
          'version': '1.0',
          'callAgentFunction': {
            'surfaceId': 's1',
            'functionCallId': 'c1',
            'callFunction': {'call': 'nope', 'args': <String, Object?>{}},
          },
        }),
      );
      expect(kinds(events), equals(['a2ui', 'done']));
      expect(
        (events.first as A2uiEvent).message,
        containsPair('version', '1.0'),
      );
      verifyNever(
        () => model.generate(
          systemPrompt: any(named: 'systemPrompt'),
          history: any(named: 'history'),
        ),
      );
    });

    test('reports a message the server does not handle', () async {
      final session = store.create(registry[chatAgentId]!);
      final events = await run(
        service.handleAction(session, {
          'version': '1.0',
          'error': <String, Object?>{},
        }),
      );
      expect(kinds(events), equals(['error', 'done']));
      expect((events.first as ErrorEvent).code, equals('UNSUPPORTED_MESSAGE'));
    });
  });
}
