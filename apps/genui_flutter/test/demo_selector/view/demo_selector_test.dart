import 'package:flutter_test/flutter_test.dart';
import 'package:genui_codelab/a2ui_generator_canvass/a2ui_generator_canvass.dart';
import 'package:genui_codelab/a2ui_generator_chat/a2ui_generator_chat.dart';
import 'package:genui_codelab/demo_selector/demo_selector.dart';
import 'package:genui_codelab/hello_a2ui/hello_a2ui.dart';
import 'package:genui_codelab/travel_booking/travel_booking.dart';

import '../../helpers/fake_agent.dart';
import '../../helpers/helpers.dart';

void main() {
  final demos = <(String, Type)>[
    ('Hello A2UI', HelloA2ui),
    ('Generator: canvas', A2UIGeneratorCanvass),
    ('Generator: chat', A2UIGeneratorChat),
    ('Travel booking', TravelBooking),
  ];

  for (final (title, type) in demos) {
    testWidgets('opens the $title demo', (tester) async {
      await tester.pumpApp(DemoSelector(client: FakeAgent().client));
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();

      expect(find.byType(DemoSelector), findsNothing);
      expect(find.byType(type), findsOneWidget);
    });
  }
}
