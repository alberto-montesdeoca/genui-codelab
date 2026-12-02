import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:a2ui_core/a2ui_core.dart';
import 'package:genui_api/genui_api.dart';
import 'package:travel_catalog_api/travel_catalog_api.dart';

enum AgentMode {
  /// One prompt per turn, no retries; the session keeps the renderer state.
  canvas,

  /// Keeps the history and retries a failed answer.
  chat,
}

/// A fixed role, mode and catalog, picked by a client with its id.
class AgentDefinition {
  new({
    required this.id,
    required this.mode,
    required this.catalog,
    required this._role,
  }) : processor = A2uiRequestProcessor(
         activeCatalogs: [catalog],
         // Plain A2UI JSON instead of the compact express format.
         formatFactory: const DirectJsonFormatFactory(),
       );

  final String id;

  final AgentMode mode;

  final CatalogApi catalog;

  /// The protocol this agent speaks, the one of its catalog.
  A2uiProtocolVersion get protocol =>
      catalog.protocolVersion ?? A2uiProtocolVersion.v1_0;

  final A2uiRequestProcessor processor;

  final String _role;

  late final String systemPrompt = '$_role\n\n${processor.promptSnippet}';
}

/// The protocols a session can ask for, by the value clients send.
const Map<String, A2uiProtocolVersion> sessionProtocols = {
  '1.0': A2uiProtocolVersion.v1_0,
  '0.9': A2uiProtocolVersion.v0_9,
};

class AgentRegistry {
  new(Iterable<AgentDefinition> agents)
    : _agents = {for (final agent in agents) agent.id: agent};

  /// The three agents of the codelab, speaking [protocol]: v1.0 or v0.9.
  factory standard({A2uiProtocolVersion protocol = A2uiProtocolVersion.v1_0}) {
    final basic = protocol == A2uiProtocolVersion.v1_0
        ? BasicCatalog.v1_0()
        : BasicCatalog.v0_9();
    return AgentRegistry([
      AgentDefinition(
        id: uiGeneratorAgentId,
        mode: AgentMode.canvas,
        catalog: basic,
        role:
            'You are a UI generator. Answer every request by building a '
            'user interface with A2UI.',
      ),
      AgentDefinition(
        id: chatAgentId,
        mode: AgentMode.chat,
        catalog: basic,
        role:
            'You are a chat assistant that answers with user interfaces. '
            'Reply with a short text and build the UI with A2UI. Every '
            'answer builds new surfaces with new ids.',
      ),
      AgentDefinition(
        id: travelAgentId,
        mode: AgentMode.chat,
        catalog: travelCatalogApi(protocol: protocol),
        role:
            'You are a travel booking assistant. Guide the user one step at '
            'a time: destination, dates, passenger details, confirmation. '
            'Each answer is one short sentence plus the UI of ONLY the next '
            'step, then you wait. Every answer builds new surfaces with new '
            'ids. When you receive a user action, carry on from its data and '
            'show the next step, repeating what was already chosen in text.',
      ),
    ]);
  }

  final Map<String, AgentDefinition> _agents;

  AgentDefinition? operator [](String id) => _agents[id];
}
