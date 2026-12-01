// Ignore for testing purposes
// ignore_for_file: prefer_const_constructors

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:genui_codelab/hello_a2ui/hello_a2ui.dart';

import '../../helpers/helpers.dart';

void main() {
  group('HelloA2ui', () {
    testWidgets('renders', (tester) async {
      await tester.pumpApp(HelloA2ui());
      expect(find.byType(HelloA2ui), findsOneWidget);
    });

    testWidgets('renders the form', (tester) async {
      await tester.pumpApp(HelloA2ui());
      await tester.pumpAndSettle();

      expect(find.text('Hello, A2UI!'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byType(Checkbox), findsOneWidget);
      expect(find.text('Submit'), findsOneWidget);
    });

    testWidgets('shows a SnackBar with the form data on submit', (
      tester,
    ) async {
      await tester.pumpApp(HelloA2ui());
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Ada');
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.text('Submit'));
      await tester.pump();

      expect(find.text('Hi Ada! Accepted: true'), findsOneWidget);
    });
  });
}
