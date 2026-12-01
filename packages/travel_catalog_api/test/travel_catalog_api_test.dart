import 'dart:convert';
import 'dart:io';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:test/test.dart';
import 'package:travel_catalog_api/travel_catalog_api.dart';

void main() {
  group('travelCatalogApi', () {
    final catalog = travelCatalogApi();

    test('uses the shared catalog id', () {
      expect(catalog.id, equals(travelCatalogId));
      expect(travelCatalogId, equals('travel-booking/v1'));
    });

    test('targets protocol v1.0', () {
      expect(catalog.protocolVersion, equals(A2uiProtocolVersion.v1_0));
    });

    test('has the basic layout components and our own', () {
      expect(
        catalog.components.keys,
        unorderedEquals([
          'Column',
          'Row',
          'Text',
          'Button',
          'OptionsCard',
          'DatePicker',
          'BookingForm',
          'BookingConfirmation',
        ]),
      );
    });

    test('uses the basic catalog schemas for the basic components', () {
      final basic = BasicCatalog.v1_0();
      for (final name in ['Column', 'Row', 'Text', 'Button']) {
        expect(
          catalog.components[name]!.schema.value,
          equals(basic.components[name]!.schema.value),
          reason: 'schema of $name',
        );
      }
    });

    group('own component schemas', () {
      Map<String, Object?> properties(ComponentApi api) =>
          (api.schema.value['properties']! as Map).cast<String, Object?>();

      List<Object?> required(ComponentApi api) =>
          api.schema.value['required']! as List<Object?>;

      test('are keyed by the component name', () {
        for (final api in [
          optionsCardApi,
          datePickerApi,
          bookingFormApi,
          bookingConfirmationApi,
        ]) {
          expect(properties(api)['component'], equals({'const': api.name}));
        }
      });

      test('OptionsCard requires a title, options and a bound selection', () {
        expect(
          required(optionsCardApi),
          unorderedEquals(['component', 'title', 'options', 'selected']),
        );
        expect(
          properties(optionsCardApi).keys,
          containsAll(['title', 'options', 'selected', 'action', 'weight']),
        );
      });

      test('DatePicker requires a label and a bound value', () {
        expect(
          required(datePickerApi),
          unorderedEquals(['component', 'label', 'value']),
        );
        expect(
          properties(datePickerApi).keys,
          containsAll(['min', 'max', 'action', 'weight']),
        );
      });

      test('BookingForm requires the passenger fields and an action', () {
        expect(
          required(bookingFormApi),
          unorderedEquals([
            'component',
            'title',
            'submitLabel',
            'name',
            'email',
            'travelers',
            'action',
          ]),
        );
      });

      test('BookingConfirmation requires a title and details', () {
        expect(
          required(bookingConfirmationApi),
          unorderedEquals(['component', 'title', 'details']),
        );
        expect(properties(bookingConfirmationApi).keys, contains('reference'));
      });
    });

    test('instructions mention every own component', () {
      for (final name in [
        'OptionsCard',
        'DatePicker',
        'BookingForm',
        'BookingConfirmation',
      ]) {
        expect(catalog.instructions, contains(name));
      }
    });

    test('writes its json with every component and the catalog id', () {
      final json = catalog.toJson();
      expect(json['catalogId'], equals(travelCatalogId));
      expect(
        (json['components']! as Map).keys,
        unorderedEquals(catalog.components.keys),
      );
    });
  });

  group('travelCatalogApi(protocol: v0_9)', () {
    final v1 = travelCatalogApi();
    final v09 = travelCatalogApi(protocol: A2uiProtocolVersion.v0_9);

    Map<String, Object?> ownSchema(
      Catalog<ComponentApi, FunctionApi> catalog,
      String name,
    ) => catalog.components[name]!.schema.value;

    const ownNames = [
      'OptionsCard',
      'DatePicker',
      'BookingForm',
      'BookingConfirmation',
    ];

    test('keeps the id and targets protocol v0.9', () {
      expect(v09.id, equals(travelCatalogId));
      expect(v09.protocolVersion, equals(A2uiProtocolVersion.v0_9));
    });

    test('has the same component names as v1.0', () {
      expect(v09.components.keys, unorderedEquals(v1.components.keys));
    });

    test('uses the v0.9 basic schemas for the basic components', () {
      final basic = BasicCatalog.v0_9();
      for (final name in ['Column', 'Row', 'Text', 'Button']) {
        expect(
          ownSchema(v09, name),
          equals(basic.components[name]!.schema.value),
          reason: 'schema of $name',
        );
      }
    });

    test('own components are assembled the way v0.9 writes them', () {
      for (final name in ownNames) {
        final schema = ownSchema(v09, name);
        expect(schema['unevaluatedProperties'], isFalse, reason: name);
        final allOf = (schema['allOf']! as List).cast<Map<String, Object?>>();
        expect(
          allOf.first[r'$ref'],
          equals(
            'https://a2ui.org/specification/v0_9/common_types.json'
            r'#/$defs/ComponentCommon',
          ),
          reason: name,
        );
        expect(
          allOf[1][r'$ref'],
          equals(r'#/$defs/CatalogComponentCommon'),
          reason: name,
        );
      }
    });

    test('own components keep the properties and requirements of v1.0', () {
      for (final name in ownNames) {
        final own09 = (ownSchema(v09, name)['allOf']! as List).last as Map;
        final v1Schema = ownSchema(v1, name);
        final v1Properties = {...(v1Schema['properties']! as Map)}
          ..remove('weight');
        expect(
          (own09['properties']! as Map).keys,
          unorderedEquals(v1Properties.keys),
          reason: name,
        );
        expect(own09['required'], equals(v1Schema['required']), reason: name);
      }
    });

    test('the wording says path, never @path or @call', () {
      final json = jsonEncode(v09.toJson());
      expect(json, isNot(contains('@path')));
      expect(json, isNot(contains('@call')));
      final properties =
          ((ownSchema(v09, 'OptionsCard')['allOf']! as List).last
                  as Map)['properties']!
              as Map;
      expect(
        (properties['selected']! as Map)['description'],
        contains('{"path": "/booking/flight"}'),
      );
    });

    test('rejects v0.9.1, which shares the v0.9 schemas', () {
      expect(
        () => travelCatalogApi(protocol: A2uiProtocolVersion.v0_9_1),
        throwsArgumentError,
      );
    });

    test('v1.0 is the default and keeps its @path wording', () {
      expect(v1.protocolVersion, equals(A2uiProtocolVersion.v1_0));
      expect(jsonEncode(v1.toJson()), contains('@path'));
    });

    test('equals the catalog the Android tests read', () {
      final file = File(
        '../../apps/genui_android/travel-catalog/src/test/resources/'
        'travel_catalog_v0_9.json',
      );
      final json = const JsonEncoder.withIndent('  ').convert(v09.toJson());
      final expected = '$json\n';
      if (Platform.environment['UPDATE_ANDROID_FIXTURES'] == '1') {
        file
          ..createSync(recursive: true)
          ..writeAsStringSync(expected);
      }
      expect(
        file.readAsStringSync(),
        equals(expected),
        reason: 'Regenerate it with UPDATE_ANDROID_FIXTURES=1 and the tests.',
      );
    });
  });
}
