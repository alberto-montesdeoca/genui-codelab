// Ignore for testing purposes
// ignore_for_file: prefer_const_constructors

import 'package:flutter_test/flutter_test.dart';
import 'package:genui_codelab/hello_a2ui/hello_a2ui.dart';

import '../../helpers/helpers.dart';

void main() {
  group('HelloA2ui', () {
    testWidgets('renders', (tester) async {
      await tester.pumpApp(HelloA2ui());
      expect(find.byType(HelloA2ui), findsOneWidget);
    });
  });
}
