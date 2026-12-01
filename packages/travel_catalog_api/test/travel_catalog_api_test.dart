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
}
