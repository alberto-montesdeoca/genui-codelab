// Ignore for testing purposes
// ignore_for_file: prefer_const_constructors

import 'package:flutter_test/flutter_test.dart';
import 'package:genui_codelab/app/app.dart';
import 'package:genui_codelab/demo_selector/demo_selector.dart';

void main() {
  group('App', () {
    testWidgets('renders DemoSelector', (tester) async {
      await tester.pumpWidget(App());
      expect(find.byType(DemoSelector), findsOneWidget);
    });
  });
}
