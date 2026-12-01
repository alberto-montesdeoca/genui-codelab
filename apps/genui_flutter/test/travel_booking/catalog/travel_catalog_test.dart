import 'package:a2ui_core/a2ui_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:genui_codelab/travel_booking/catalog/travel_catalog.dart';
import 'package:travel_catalog_api/travel_catalog_api.dart';

void main() {
  group('travelCatalog', () {
    final api = travelCatalogApi();
    final catalog = travelCatalog();

    test('has the same id and instructions as the shared catalog', () {
      expect(catalog.id, equals(api.id));
      expect(catalog.instructions, equals(api.instructions));
      expect(catalog.protocolVersion, equals(api.protocolVersion));
    });

    test('has the same components as the shared catalog', () {
      expect(catalog.components.keys, unorderedEquals(api.components.keys));
    });

    test('uses the shared schema object for our own components', () {
      for (final own in [
        optionsCardApi,
        datePickerApi,
        bookingFormApi,
        bookingConfirmationApi,
      ]) {
        expect(catalog.components[own.name]!.schema, same(own.schema));
      }
    });

    test('has the same schema for every component', () {
      for (final name in api.components.keys) {
        expect(
          catalog.components[name]!.schema.value,
          equals(api.components[name]!.schema.value),
          reason: 'schema of $name',
        );
      }
    });

    test('has the basic catalog functions', () {
      final basic = BasicCatalog.v1_0();
      expect(catalog.functions.keys, unorderedEquals(basic.functions.keys));
      expect(api.functions.keys, unorderedEquals(basic.functions.keys));
    });
  });
}
