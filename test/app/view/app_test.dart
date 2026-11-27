// Ignore for testing purposes
// ignore_for_file: prefer_const_constructors

import 'package:flutter_test/flutter_test.dart';
import 'package:genui_codelab/a2ui_generator_canvass/a2ui_generator_canvass.dart';
import 'package:genui_codelab/app/app.dart';

void main() {
  group('App', () {
    testWidgets('renders A2UIGeneratorCanvass', (tester) async {
      await tester.pumpWidget(App());
      expect(find.byType(A2UIGeneratorCanvass), findsOneWidget);
    });
  });
}
