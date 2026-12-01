import 'package:flutter_test/flutter_test.dart';
import 'package:genui_codelab/travel_booking/catalog/travel_catalog.dart';
import 'package:travel_catalog_api/travel_catalog_api.dart';

void main() {
  group('travelCatalog', () {
    final api = travelCatalogApi();
    final catalog = travelCatalog();

    test('has the same id and instructions as the shared catalog', () {
      expect(catalog.id, equals(api.id));
      expect(catalog.id, equals(travelCatalogId));
      expect(catalog.instructions, equals(api.instructions));
      expect(catalog.protocolVersion, equals(api.protocolVersion));
    });

    test('has the same components as the shared catalog', () {
      expect(catalog.components.keys, unorderedEquals(api.components.keys));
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

    test('has the same definitions and functions', () {
      expect(catalog.definitions, equals(api.definitions));
      expect(catalog.functions.keys, unorderedEquals(api.functions.keys));
    });
  });
}
