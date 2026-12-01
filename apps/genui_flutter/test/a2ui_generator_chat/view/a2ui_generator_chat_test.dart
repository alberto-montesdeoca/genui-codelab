import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:genui_api/genui_api.dart';
import 'package:genui_codelab/a2ui_generator_chat/a2ui_generator_chat.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_agent.dart';
import '../../helpers/helpers.dart';

void main() {
  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
  }

  group('A2UIGeneratorChat', () {
    testWidgets('shows the prompt, the text and the UI of the answer', (
      tester,
    ) async {
      final agent = FakeAgent(
        answers: [
          [
            const TextEvent('Sure, '),
            const TextEvent('here it is'),
            textSurface('s1', 'A surface'),
            const DoneEvent(),
          ],
        ],
      );
      await tester.pumpApp(A2UIGeneratorChat(client: agent.client));
      await send(tester, 'show me something');

      expect(find.text('show me something'), findsOneWidget);
      expect(find.text('Sure, here it is'), findsOneWidget);
      expect(find.text('A surface'), findsOneWidget);
      expect(agent.received.first.body, {'agentId': 'chat'});
      expect(agent.messages.single.body, {'text': 'show me something'});
    });

    testWidgets('does nothing for an empty message', (tester) async {
      final agent = FakeAgent();
      await tester.pumpApp(A2UIGeneratorChat(client: agent.client));
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();

      expect(agent.received, isEmpty);
    });

    testWidgets('drops the answer so far when the server retries', (
      tester,
    ) async {
      final agent = FakeAgent(
        answers: [
          [
            const TextEvent('First try'),
            textSurface('s1', 'Broken surface'),
            const ResetEvent(),
            const TextEvent('Second try'),
            textSurface('s1', 'Good surface'),
            const DoneEvent(),
          ],
        ],
      );
      await tester.pumpApp(A2UIGeneratorChat(client: agent.client));
      await send(tester, 'x');

      expect(find.text('First try'), findsNothing);
      expect(find.text('Broken surface'), findsNothing);
      expect(find.text('Second try'), findsOneWidget);
      expect(find.text('Good surface'), findsOneWidget);
      expect(find.text('Retried 1'), findsOneWidget);
    });

    testWidgets('shows the error and the UI that was valid before it', (
      tester,
    ) async {
      final agent = FakeAgent(
        answers: [
          [
            ErrorEvent(
              code: 'VALIDATION_FAILED',
              message: 'Unknown component',
              partial: [const TextEvent('Almost'), textSurface('s1', 'Kept')],
            ),
            const DoneEvent(),
          ],
        ],
      );
      await tester.pumpApp(A2UIGeneratorChat(client: agent.client));
      await send(tester, 'x');

      expect(find.text('VALIDATION_FAILED: Unknown component'), findsOneWidget);
      expect(find.text('Almost'), findsOneWidget);
      expect(find.text('Kept'), findsOneWidget);
      expect(find.textContaining('Retried'), findsNothing);
    });

    testWidgets('shows the error when the server cannot be reached', (
      tester,
    ) async {
      final agent = FakeAgent()
        ..override = () async => throw http.ClientException('offline');
      await tester.pumpApp(A2UIGeneratorChat(client: agent.client));
      await send(tester, 'x');

      expect(find.textContaining('offline'), findsOneWidget);
    });

    testWidgets('sends the action of a component and shows the answer', (
      tester,
    ) async {
      final agent = FakeAgent(
        answers: [
          [buttonSurface('s1', 'Pick one', 'pick'), const DoneEvent()],
          [const TextEvent('You picked one'), const DoneEvent()],
        ],
      );
      await tester.pumpApp(A2UIGeneratorChat(client: agent.client));
      await send(tester, 'x');
      await tester.tap(find.text('Pick one'));
      await tester.pumpAndSettle();

      final action = agent.actions.single.body! as Map;
      expect(action['version'], equals('1.0'));
      expect((action['action'] as Map)['name'], equals('pick'));
      expect((action['action'] as Map)['context'], {'picked': 'one'});
      expect(find.text('You picked one'), findsOneWidget);
      // Only the prompt is a bubble of the user: the action is not.
      expect(
        find.byWidgetPredicate(
          (w) => w is Align && w.alignment == Alignment.centerRight,
        ),
        findsOneWidget,
      );
    });

    testWidgets('removes the surface of a failed attempt from the screen', (
      tester,
    ) async {
      final agent = FakeAgent();
      final held = agent.hold();
      await tester.pumpApp(A2UIGeneratorChat(client: agent.client));
      await tester.enterText(find.byType(TextField), 'x');
      await tester.tap(find.byIcon(Icons.send));
      await tester.pump();
      held.emit([textSurface('s1', 'Broken surface')]);
      await tester.pump();
      expect(find.text('Broken surface'), findsOneWidget);

      held.emit([
        const ResetEvent(),
        textSurface('s1', 'Good surface'),
        const DoneEvent(),
      ]);
      await held.end();
      await tester.pumpAndSettle();

      expect(find.text('Broken surface'), findsNothing);
      expect(find.text('Good surface'), findsOneWidget);
      expect(find.byType(A2uiSurface), findsOneWidget);
    });

    testWidgets('ignores new messages while it is answering', (tester) async {
      final agent = FakeAgent();
      final held = agent.hold();
      await tester.pumpApp(A2UIGeneratorChat(client: agent.client));
      await tester.enterText(find.byType(TextField), 'first');
      await tester.tap(find.byIcon(Icons.send));
      await tester.pump();

      expect(
        tester.widget<IconButton>(find.byType(IconButton)).onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField), 'second');
      await tester.tap(find.byIcon(Icons.send));
      await tester.pump();
      expect(agent.messages, hasLength(1));

      held.emit([const DoneEvent()]);
      await held.end();
      await tester.pumpAndSettle();
      expect(
        tester.widget<IconButton>(find.byType(IconButton)).onPressed,
        isNotNull,
      );
    });

    testWidgets('keeps what arrived when the connection drops', (tester) async {
      final agent = FakeAgent();
      final held = agent.hold();
      await tester.pumpApp(A2UIGeneratorChat(client: agent.client));
      await tester.enterText(find.byType(TextField), 'x');
      await tester.tap(find.byIcon(Icons.send));
      await tester.pump();
      held.emit([const TextEvent('Half an answer')]);
      await tester.pump();
      held.fail(http.ClientException('dropped'));
      await tester.pumpAndSettle();

      expect(find.text('Half an answer'), findsOneWidget);
      expect(find.textContaining('dropped'), findsOneWidget);
    });

    testWidgets('starts a new session when the server forgot it', (
      tester,
    ) async {
      final agent = FakeAgent(
        answers: [
          [const TextEvent('First answer'), const DoneEvent()],
          [const TextEvent('Second answer'), const DoneEvent()],
        ],
      );
      await tester.pumpApp(A2UIGeneratorChat(client: agent.client));
      await send(tester, 'one');
      agent.forgetSession();
      await send(tester, 'two');

      expect(find.text('Second answer'), findsOneWidget);
      final sessions = agent.received.where((r) => r.path == '/v1/sessions');
      expect(sessions, hasLength(2));
    });

    testWidgets('shows the title and the hint when given', (tester) async {
      final agent = FakeAgent();
      await tester.pumpApp(
        A2UIGeneratorChat(
          client: agent.client,
          agentId: travelAgentId,
          title: 'Trips',
          hint: 'Where to?',
        ),
      );

      expect(find.text('Trips'), findsOneWidget);
      expect(find.text('Where to?'), findsOneWidget);
    });

    testWidgets('ends the server session when it is closed', (tester) async {
      final agent = FakeAgent(
        answers: [
          [const TextEvent('hi'), const DoneEvent()],
        ],
      );
      await tester.pumpApp(A2UIGeneratorChat(client: agent.client));
      await send(tester, 'x');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      expect(agent.received.last.method, equals('DELETE'));
    });
  });
}
