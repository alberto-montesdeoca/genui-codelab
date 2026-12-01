import 'package:api/api.dart';
import 'package:test/test.dart';

void main() {
  final registry = AgentRegistry.standard();

  group('SessionStore', () {
    test('creates sessions with unique 32 character hex ids', () {
      final store = SessionStore();
      final ids = {
        for (var i = 0; i < 20; i++) store.create(registry['chat']!).id,
      };
      expect(ids, hasLength(20));
      expect(ids.every((id) => RegExp(r'^[0-9a-f]{32}$').hasMatch(id)), isTrue);
    });

    test('finds a session by id and forgets a removed one', () {
      final store = SessionStore();
      final session = store.create(registry['chat']!);
      expect(store[session.id], same(session));
      store.remove(session.id);
      expect(store[session.id], isNull);
    });

    test('forgets the oldest session when it is full', () {
      final store = SessionStore(maxSessions: 2);
      final first = store.create(registry['chat']!);
      final second = store.create(registry['chat']!);
      final third = store.create(registry['chat']!);
      expect(store[first.id], isNull);
      expect(store[second.id], same(second));
      expect(store[third.id], same(third));
    });

    test('removing an unknown id does nothing', () {
      expect(() => SessionStore().remove('nope'), returnsNormally);
    });
  });

  group('Session', () {
    test('a canvas session holds a renderer state, a chat one does not', () {
      final store = SessionStore();
      expect(store.create(registry['ui-generator']!).canvasState, isNotNull);
      expect(store.create(registry['chat']!).canvasState, isNull);
    });

    test('reset clears a chat history', () {
      final session = SessionStore().create(registry['chat']!)
        ..history.add((fromUser: true, text: 'hi'))
        ..reset();
      expect(session.history, isEmpty);
      expect(session.canvasState, isNull);
    });

    test('reset gives a canvas session a new renderer state', () {
      final session = SessionStore().create(registry['ui-generator']!);
      final before = session.canvasState;
      session.reset();
      expect(session.canvasState, isNotNull);
      expect(session.canvasState, isNot(same(before)));
    });
  });
}
