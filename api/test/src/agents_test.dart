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
}
