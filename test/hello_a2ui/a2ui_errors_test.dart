import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';
import 'package:flutter/material.dart' as flutter;
import 'package:flutter_test/flutter_test.dart';

const Map<String, Object?> _createSurface = {
  'version': '1.0',
  'createSurface': {
    'surfaceId': 'test',
    'catalogId':
        'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
  },
};

Map<String, Object?> _update(List<Map<String, Object?>> components) => {
  'version': '1.0',
  'updateComponents': {'surfaceId': 'test', 'components': components},
};

final List<Map<String, Object?>> _unknownType = [
  {
    'id': 'root',
    'component': 'Column',
    'children': ['greeting'],
  },
  {'id': 'greeting', 'component': 'Foo', 'text': 'Hello'},
];

final List<Map<String, Object?>> _missingChild = [
  {
    'id': 'root',
    'component': 'Column',
    'children': ['nadie'],
  },
];

final List<Map<String, Object?>> _cycle = [
  {
    'id': 'root',
    'component': 'Column',
    'children': ['a'],
  },
  {
    'id': 'a',
    'component': 'Column',
    'children': ['b'],
  },
  {
    'id': 'b',
    'component': 'Column',
    'children': ['a'],
  },
];

MessageProcessor<ComponentImplementation> _processor({
  ValidationConfig? validationConfig,
}) => MessageProcessor<ComponentImplementation>(
  catalogs: [basicCatalog()],
  validationConfig: validationConfig,
);

/// Processes the messages and renders the surface, returning the codes
/// received through `processor.model.onError`.
Future<List<String>> _renderAndCollectErrorCodes(
  WidgetTester tester,
  List<Map<String, Object?>> components,
) async {
  final processor = _processor();
  addTearDown(processor.dispose);
  final codes = <String>[];
  SurfaceModel<ComponentImplementation>? surface;
  processor.model
    ..onError.subscribe((error) => codes.add(error.code))
    ..onSurfaceCreated.subscribe((created) => surface = created);

  processor.processMessages([_createSurface, _update(components)]);

  await tester.pumpWidget(
    flutter.MaterialApp(
      home: flutter.Material(child: A2uiSurface(surface: surface!)),
    ),
  );
  await tester.pump();
  return codes;
}

void main() {
  group('without ValidationConfig', () {
    testWidgets('unknown type is reported through onError', (tester) async {
      final codes = await _renderAndCollectErrorCodes(tester, _unknownType);
      expect(codes, ['UNKNOWN_COMPONENT_TYPE']);
    });

    testWidgets('missing child is not reported at all', (tester) async {
      final codes = await _renderAndCollectErrorCodes(tester, _missingChild);
      expect(codes, isEmpty);
    });

    testWidgets('cycle is reported through onError', (tester) async {
      final codes = await _renderAndCollectErrorCodes(tester, _cycle);
      expect(codes, ['CYCLIC_REFERENCE']);
    });
  });

  group('with ValidationConfig', () {
    void expectThrows(List<Map<String, Object?>> components, Matcher matcher) {
      final processor = _processor(validationConfig: ValidationConfig.strict);
      addTearDown(processor.dispose);
      expect(
        () => processor.processMessages([_createSurface, _update(components)]),
        throwsA(matcher),
      );
    }

    test('unknown type throws A2uiValidationError', () {
      expectThrows(_unknownType, isA<A2uiValidationError>());
    });

    test('missing child throws A2uiIntegrityError', () {
      expectThrows(_missingChild, isA<A2uiIntegrityError>());
    });

    test('cycle throws A2uiIntegrityError', () {
      expectThrows(_cycle, isA<A2uiIntegrityError>());
    });
  });
}
