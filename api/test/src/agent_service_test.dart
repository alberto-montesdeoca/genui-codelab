import 'dart:async';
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
  late List<Object> modelErrors;
  final registry = AgentRegistry.standard();

  setUp(() {
    model = MockModelClient();
    store = SessionStore();
    modelErrors = [];
    service = AgentService(
      model: model,
      sessions: store,
      onModelError: (error, _) => modelErrors.add(error),
    );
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

    test('reports a failing model as MODEL_ERROR, once', () async {
      answerWith(model, [StateError('quota')]);
      final events = await run(service.send(session, 'x'));
      expect(kinds(events), equals(['error', 'done']));
      expect((events.first as ErrorEvent).code, equals('MODEL_ERROR'));
      verify(
        () => model.generate(
          systemPrompt: any(named: 'systemPrompt'),
          history: any(named: 'history'),
        ),
      ).called(1);
    });

    test('does not show the client what the model failed with', () async {
      answerWith(model, [StateError('key=secret')]);
      final events = await run(service.send(session, 'x'));
      final error = events.first as ErrorEvent;
      expect(error.message, equals(modelErrorMessage));
      expect(error.message, isNot(contains('secret')));
      expect(modelErrors.single, isA<StateError>());
    });

    test(
      'keeps the renderer state, so a turn updates earlier surfaces',
      () async {
        answerWith(model, [validChunks]);
        final state = session.canvasState;
        final first = await run(service.send(session, 'one'));
        expect(kinds(first), isNot(contains('error')));
        // The surface of the first turn exists, so creating it again fails.
        final second = await run(service.send(session, 'two'));
        expect(kinds(second), contains('error'));
        expect(session.canvasState, same(state));
      },
    );

    test('forgets the surfaces after a reset', () async {
      answerWith(model, [validChunks]);
      await run(service.send(session, 'one'));
      service.resetSession(session);
      final again = await run(service.send(session, 'two'));
      expect(kinds(again), equals(['text', 'a2ui', 'done']));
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

    test('resets an answer that already streamed some events', () async {
      answerWith(model, [
        // The first chunk streams a surface; the second one breaks the answer.
        [validChunks.join(), bogusChunks.single],
        validChunks,
      ]);
      final events = await run(service.send(session, 'x'));
      // The client got the first answer's text and surface, then drops them.
      expect(
        kinds(events),
        equals(['text', 'a2ui', 'reset', 'text', 'a2ui', 'done']),
      );
    });

    test('shows each retry only the latest failure', () async {
      answerWith(model, [bogusChunks, otherBogusChunks, validChunks]);
      await run(service.send(session, 'x'));
      final histories = historiesOf(model);
      expect(histories, hasLength(3));
      expect(histories[1][1].text, equals(bogusChunks.single));
      expect(histories[2], hasLength(3));
      expect(histories[2][1].text, equals(otherBogusChunks.single));
    });

    test('does not tell the model or the client what the SDK threw', () async {
      answerWith(model, [StateError('key=secret'), validChunks]);
      await run(service.send(session, 'x'));
      final retry = historiesOf(model).last;
      expect(retry.last.text, contains(modelErrorMessage));
      expect(retry.last.text, isNot(contains('secret')));
      expect(modelErrors.single, isA<StateError>());
    });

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
      // The prompt and the last failed answer stay in the history.
      expect(session.history, [
        (fromUser: true, text: 'x'),
        (fromUser: false, text: bogusChunks.single),
      ]);
    });

    test('keeps only the prompt when the model never answered', () async {
      answerWith(model, [StateError('down')]);
      final events = await run(service.send(session, 'x'));
      expect(kinds(events).last, equals('done'));
      expect(events.whereType<ErrorEvent>().single.code, equals('MODEL_ERROR'));
      expect(session.history, [(fromUser: true, text: 'x')]);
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

    test('reports a body that is not a message', () async {
      final session = store.create(registry[chatAgentId]!);
      final events = await run(
        service.handleAction(session, {'version': '1.0', 'action': 5}),
      );
      expect(kinds(events), equals(['error', 'done']));
      expect(events.first, isA<ErrorEvent>());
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

  group('protocol v0.9', () {
    const v09 = A2uiProtocolVersion.v0_9;

    Map<String, Object?> action({String version = 'v0.9'}) => ActionMessage(
      version: version,
      action: A2uiRendererAction(
        name: 'submit',
        surfaceId: 'hello',
        sourceComponentId: 'submit',
        timestamp: DateTime.utc(2026),
        context: {'name': 'Ada'},
      ),
    ).toJson().cast<String, Object?>();

    test('creates sessions on the v0.9 registry only when asked', () {
      expect(
        service.createSession(chatAgentId, protocol: v09)!.agent.protocol,
        equals(v09),
      );
      expect(
        service.createSession(chatAgentId)!.agent.protocol,
        equals(A2uiProtocolVersion.v1_0),
      );
      expect(service.createSession('nope', protocol: v09), isNull);
    });

    test('streams a2ui events that declare version v0.9', () async {
      final session = service.createSession(uiGeneratorAgentId, protocol: v09)!;
      answerWith(model, [validChunksV09]);
      final events = await run(service.send(session, 'a form'));
      expect(kinds(events), equals(['text', 'a2ui', 'a2ui', 'a2ui', 'done']));
      for (final event in events.whereType<A2uiEvent>()) {
        expect(event.message['version'], equals('v0.9'));
      }
    });

    test('reports a v1.0 answer as an error on a v0.9 session', () async {
      final session = service.createSession(uiGeneratorAgentId, protocol: v09)!;
      answerWith(model, [validChunks]);
      final events = await run(service.send(session, 'a form'));
      expect(kinds(events), contains('error'));
    });

    test('sends a v0.9 action to the model as text', () async {
      final session = service.createSession(chatAgentId, protocol: v09)!;
      answerWith(model, [validChunksV09]);
      final events = await run(service.handleAction(session, action()));
      expect(kinds(events), equals(['text', 'a2ui', 'a2ui', 'a2ui', 'done']));
      expect(historiesOf(model).single, [
        (
          fromUser: true,
          text:
              'Action "submit" from surface hello: '
              '${jsonEncode({'name': 'Ada'})}',
        ),
      ]);
    });

    test('also takes a v0.9.1 action', () async {
      final session = service.createSession(chatAgentId, protocol: v09)!;
      answerWith(model, [validChunksV09]);
      final events = await run(
        service.handleAction(session, action(version: 'v0.9.1')),
      );
      expect(kinds(events).last, equals('done'));
      expect(kinds(events), contains('a2ui'));
    });

    test('rejects a v1.0 action without asking the model', () async {
      final session = service.createSession(chatAgentId, protocol: v09)!;
      final events = await run(
        service.handleAction(session, action(version: '1.0')),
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

    test('rejects a v0.9 action on a v1.0 session', () async {
      final session = service.createSession(chatAgentId)!;
      final events = await run(service.handleAction(session, action()));
      expect(kinds(events), equals(['error', 'done']));
    });

    test('reports a malformed action', () async {
      final session = service.createSession(chatAgentId, protocol: v09)!;
      final events = await run(
        service.handleAction(session, {'version': 'v0.9', 'action': 5}),
      );
      expect(kinds(events), equals(['error', 'done']));
      expect((events.first as ErrorEvent).code, equals('VALIDATION_FAILED'));
    });

    test('reports an envelope that is not an action', () async {
      final session = service.createSession(chatAgentId, protocol: v09)!;
      final events = await run(
        service.handleAction(session, {
          'version': 'v0.9',
          'error': {
            'code': 'VALIDATION_FAILED',
            'surfaceId': 'hello',
            'path': '/components/root',
            'message': 'Bad component.',
          },
        }),
      );
      expect(kinds(events), equals(['error', 'done']));
      expect((events.first as ErrorEvent).code, equals('UNSUPPORTED_MESSAGE'));
    });
  });

  group('sessions', () {
    test('creates a session of a known agent only', () {
      expect(service.createSession(travelAgentId)!.agent.id, 'travel');
      expect(service.createSession('nope'), isNull);
    });

    test('finds, ends and forgets sessions', () {
      final session = service.createSession(chatAgentId)!;
      expect(service.session(session.id), same(session));
      service.endSession(session.id);
      expect(service.session(session.id), isNull);
    });

    test('takes one turn at a time', () async {
      final session = service.createSession(chatAgentId)!;
      answerWith(model, [validChunks]);
      final first = service.send(session, 'one');
      expect(
        () => service.send(session, 'two'),
        throwsA(isA<SessionBusyException>()),
      );
      expect(
        () => service.handleAction(session, {}),
        throwsA(isA<SessionBusyException>()),
      );
      expect(
        () => service.resetSession(session),
        throwsA(isA<SessionBusyException>()),
      );
      await first.drain<void>();
      expect(session.busy, isFalse);
      await service.send(session, 'three').drain<void>();
    });

    test('says why a turn was refused', () {
      expect(
        const SessionBusyException().toString(),
        equals('The session is still answering.'),
      );
    });

    test('frees the session when the client goes away', () async {
      final session = service.createSession(chatAgentId)!;
      final started = Completer<void>();
      final release = Completer<void>();
      when(
        () => model.generate(
          systemPrompt: any(named: 'systemPrompt'),
          history: any(named: 'history'),
        ),
      ).thenAnswer((_) async* {
        yield validChunks.first;
        started.complete();
        await release.future;
        yield validChunks[1];
      });
      final subscription = service.send(session, 'x').listen((_) {});
      await started.future;
      expect(session.busy, isTrue);
      // The turn ends when the model next produces something, not before.
      final cancelled = subscription.cancel();
      release.complete();
      await cancelled;
      expect(session.busy, isFalse);
    });
  });
}
