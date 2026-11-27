// Ignore for testing purposes
// ignore_for_file: prefer_const_constructors

import 'package:flutter_test/flutter_test.dart';
import 'package:genui_codelab/app/app.dart';
import 'package:genui_codelab/hello_a2ui/hello_a2ui.dart';

void main() {
  group('App', () {
    testWidgets('renders HelloA2ui', (tester) async {
      await tester.pumpWidget(App());
      expect(find.byType(HelloA2ui), findsOneWidget);
    });
  });
}
