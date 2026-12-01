import 'package:a2ui_core/a2ui_core.dart';
import 'package:api/api.dart';
import 'package:genui_api/genui_api.dart';
import 'package:test/test.dart';
import 'package:travel_catalog_api/travel_catalog_api.dart';

void main() {
  final registry = AgentRegistry.standard();

  test('offers the three agents of the codelab', () {
    expect(registry[uiGeneratorAgentId]!.mode, equals(AgentMode.canvas));
    expect(registry[chatAgentId]!.mode, equals(AgentMode.chat));
    expect(registry[travelAgentId]!.mode, equals(AgentMode.chat));
  });

  test('has no agent for an unknown id', () {
    expect(registry['nope'], isNull);
  });

  test('the travel agent uses the travel catalog the app shares', () {
    expect(registry[travelAgentId]!.catalog.id, equals(travelCatalogId));
  });

  test('the system prompt holds the role and teaches the A2UI format', () {
    final prompt = registry[travelAgentId]!.systemPrompt;
    expect(prompt, startsWith('You are a travel booking assistant.'));
    expect(prompt, contains('<a2ui-json>'));
    expect(prompt, contains('OptionsCard'));
  });

  group('standard(protocol: v0_9)', () {
    final v09 = AgentRegistry.standard(protocol: A2uiProtocolVersion.v0_9);

    test('offers the same agents and modes', () {
      for (final id in [uiGeneratorAgentId, chatAgentId, travelAgentId]) {
        expect(v09[id]!.mode, equals(registry[id]!.mode), reason: id);
      }
    });

    test('gives the basic agents the v0.9 basic catalog', () {
      for (final id in [uiGeneratorAgentId, chatAgentId]) {
        expect(v09[id]!.catalog.id, equals(BasicCatalog.v0_9Id));
        expect(v09[id]!.protocol, equals(A2uiProtocolVersion.v0_9));
      }
    });

    test('gives the travel agent the v0.9 travel catalog', () {
      final catalog = v09[travelAgentId]!.catalog;
      expect(catalog.id, equals(travelCatalogId));
      expect(catalog.protocolVersion, equals(A2uiProtocolVersion.v0_9));
    });

    test('keeps v1.0 as the default', () {
      expect(registry[chatAgentId]!.protocol, equals(A2uiProtocolVersion.v1_0));
      expect(registry[chatAgentId]!.catalog.id, equals(BasicCatalog.v1_0Id));
    });

    test('the system prompt teaches the v0.9 format, not the v1.0 one', () {
      final prompt = v09[travelAgentId]!.systemPrompt;
      expect(prompt, contains('<a2ui-json'));
      expect(prompt, contains('v0.9'));
      expect(prompt, isNot(contains('@path')));
      expect(registry[travelAgentId]!.systemPrompt, contains('@path'));
    });
  });
}
