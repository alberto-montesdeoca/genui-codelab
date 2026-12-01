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

    test('targets protocol v1.0 and carries the instructions', () {
      expect(catalog.protocolVersion, equals(A2uiProtocolVersion.v1_0));
      expect(catalog.instructions, equals(travelCatalogInstructions));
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

    test('each own component schema is keyed by its name', () {
      for (final api in [
        optionsCardApi,
        datePickerApi,
        bookingFormApi,
        bookingConfirmationApi,
      ]) {
        final properties = api.schema.value['properties']! as Map;
        expect(properties['component'], equals({'const': api.name}));
      }
    });

    test('builds a validation schema and writes its json', () {
      expect(() => catalog.validationSchema, returnsNormally);
      expect(catalog.toJson()['catalogId'], equals(travelCatalogId));
    });
  });
}
