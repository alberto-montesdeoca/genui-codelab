import 'package:flutter_test/flutter_test.dart';
import 'package:genui_api/genui_api.dart';
import 'package:genui_codelab/travel_booking/travel_booking.dart';
import 'package:material_ui/material_ui.dart';
import 'package:travel_catalog_api/travel_catalog_api.dart';

import '../../helpers/fake_agent.dart';
import '../../helpers/helpers.dart';

void main() {
  testWidgets('chats with the travel agent', (tester) async {
    final agent = FakeAgent(
      answers: [
        [
          const TextEvent('Where to?'),
          const A2uiEvent({
            'version': '1.0',
            'createSurface': {
              'surfaceId': 's1',
              'catalogId': travelCatalogId,
              'dataModel': {
                'booking': {'flight': ''},
              },
              'components': [
                {
                  'id': 'root',
                  'component': 'OptionsCard',
                  'title': 'Flights to Lisbon',
                  'selected': {'@path': '/booking/flight'},
                  'options': [
                    {'value': 'tap', 'title': 'TAP', 'price': '150 EUR'},
                  ],
                },
              ],
            },
          }),
          const DoneEvent(),
        ],
      ],
    );
    await tester.pumpApp(TravelBooking(client: agent.client));
    expect(find.text('Travel booking'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Lisbon');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(agent.received.first.body, {'agentId': travelAgentId});
    expect(agent.messages.single.body, {'text': 'Lisbon'});
    expect(find.text('Where to?'), findsOneWidget);
    // The travel catalog draws its own component.
    expect(find.text('Flights to Lisbon'), findsOneWidget);
    expect(find.text('TAP'), findsOneWidget);
  });
}
