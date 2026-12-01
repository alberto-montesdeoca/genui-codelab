import 'package:flutter_test/flutter_test.dart';
import 'package:genui_api/genui_api.dart';
import 'package:genui_codelab/travel_booking/travel_booking.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_agent.dart';
import '../../helpers/helpers.dart';

void main() {
  testWidgets('chats with the travel agent', (tester) async {
    final agent = FakeAgent(
      answers: [
        [const TextEvent('Where to?'), const DoneEvent()],
      ],
    );
    await tester.pumpApp(TravelBooking(client: agent.client));
    expect(find.text('Travel booking'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Lisbon');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(agent.received.first.body, {'agentId': travelAgentId});
    expect(find.text('Where to?'), findsOneWidget);
  });
}
