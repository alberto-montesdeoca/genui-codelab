import 'package:flutter_test/flutter_test.dart';
import 'package:genui_codelab/app/app.dart';
import 'package:genui_codelab/demo_selector/demo_selector.dart';

import '../../helpers/fake_agent.dart';

void main() {
  group('App', () {
    testWidgets('renders DemoSelector', (tester) async {
      await tester.pumpWidget(App(agentClient: FakeAgent().client));
      expect(find.byType(DemoSelector), findsOneWidget);
    });
  });
}
