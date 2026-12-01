import 'package:flutter_test/flutter_test.dart';
import 'package:genui_api/genui_api.dart';
import 'package:genui_codelab/a2ui_generator_canvass/a2ui_generator_canvass.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_agent.dart';
import '../../helpers/helpers.dart';

void main() {
  Future<void> send(WidgetTester tester, String prompt) async {
    await tester.enterText(find.byType(TextField), prompt);
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
  }

  group('A2UIGeneratorCanvass', () {
    testWidgets('sends the prompt and draws the UI the agent builds', (
      tester,
    ) async {
      final agent = FakeAgent(
        answers: [
          [
            const TextEvent('Here you go'),
            textSurface('s1', 'Hello canvas'),
            const DoneEvent(),
          ],
        ],
      );
      await tester.pumpApp(A2UIGeneratorCanvass(client: agent.client));
      await send(tester, 'a greeting');

      expect(find.text('Hello canvas'), findsOneWidget);
      expect(agent.received.first.body, {'agentId': 'ui-generator'});
      expect(agent.messages.single.body, {'text': 'a greeting'});
    });

    testWidgets('does nothing for an empty prompt', (tester) async {
      final agent = FakeAgent();
      await tester.pumpApp(A2UIGeneratorCanvass(client: agent.client));
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();

      expect(agent.received, isEmpty);
      expect(find.text('Generated UI'), findsNothing);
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
              partial: [textSurface('s1', 'Partial UI')],
            ),
            const DoneEvent(),
          ],
        ],
      );
      await tester.pumpApp(A2UIGeneratorCanvass(client: agent.client));
      await send(tester, 'x');

      expect(find.text('VALIDATION_FAILED: Unknown component'), findsOneWidget);
      expect(find.text('Partial UI'), findsOneWidget);
    });

    testWidgets('shows the error when the server cannot be reached', (
      tester,
    ) async {
      final agent = FakeAgent()
        ..override = () async => throw http.ClientException('offline');
      await tester.pumpApp(A2UIGeneratorCanvass(client: agent.client));
      await send(tester, 'x');

      expect(find.textContaining('offline'), findsOneWidget);
    });

    testWidgets('Back clears the UI, resets the session and starts over', (
      tester,
    ) async {
      final agent = FakeAgent(
        answers: [
          [textSurface('s1', 'First')],
          [textSurface('s1', 'Second')],
        ],
      );
      await tester.pumpApp(A2UIGeneratorCanvass(client: agent.client));
      await send(tester, 'one');
      expect(find.text('First'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('First'), findsNothing);
      expect(agent.received.last.path, endsWith('/reset'));

      await send(tester, 'two');
      expect(find.text('Second'), findsOneWidget);
    });

    testWidgets('ignores what arrives after Back', (tester) async {
      final agent = FakeAgent(
        answers: [
          [textSurface('s2', 'Next answer')],
        ],
      );
      final held = agent.hold();
      await tester.pumpApp(A2UIGeneratorCanvass(client: agent.client));
      await tester.enterText(find.byType(TextField), 'one');
      await tester.tap(find.text('Send'));
      await tester.pump();
      held.emit([textSurface('s1', 'Early')]);
      await tester.pump();
      expect(find.text('Early'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pump();
      held
        ..emit([textSurface('s1', 'Late')])
        ..emit([const DoneEvent()]);
      await held.end();
      await tester.pumpAndSettle();
      expect(find.text('Late'), findsNothing);

      await send(tester, 'two');
      expect(find.text('Next answer'), findsOneWidget);
    });

    testWidgets('stops painting when it is closed mid-answer', (tester) async {
      final agent = FakeAgent();
      final held = agent.hold();
      await tester.pumpApp(A2UIGeneratorCanvass(client: agent.client));
      await tester.enterText(find.byType(TextField), 'one');
      await tester.tap(find.text('Send'));
      await tester.pump();

      await tester.pumpWidget(const SizedBox());
      held.emit([textSurface('s1', 'Too late')]);
      await held.end();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('ends the server session when it is closed', (tester) async {
      final agent = FakeAgent(
        answers: [
          [textSurface('s1', 'First')],
        ],
      );
      await tester.pumpApp(A2UIGeneratorCanvass(client: agent.client));
      await send(tester, 'one');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      expect(agent.received.last.method, equals('DELETE'));
    });
  });
}
