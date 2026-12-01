import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:a2ui_core/a2ui_core.dart';
import 'package:genui_api/genui_api.dart';
import 'package:travel_catalog_api/travel_catalog_api.dart';

/// How an agent treats a conversation.
enum AgentMode {
  /// One prompt at a time, no history and no retries. The session keeps the
  /// renderer state, so each turn updates the surfaces of earlier turns.
  canvas,

  /// Keeps the history, with the model's raw answers, and retries a failed
  /// answer.
  chat,
}

/// A named agent: a fixed role, mode and catalog, so a client only has to
/// send its id.
class AgentDefinition {
  /// Creates an agent that generates UI for [catalog].
  new({
    required this.id,
    required this.mode,
    required this.catalog,
    required this._role,
  }) : processor = A2uiRequestProcessor(
         activeCatalogs: [catalog],
         // Plain A2UI JSON messages instead of the compact express format.
         formatFactory: const DirectJsonFormatFactory(),
       );

  /// The id a client sends to pick this agent.
  final String id;

  /// How the agent treats a conversation.
  final AgentMode mode;

  /// What the agent can draw.
  final CatalogApi catalog;

  /// Parses the model's answers and creates the renderer state.
  final A2uiRequestProcessor processor;

  final String _role;

  /// Teaches the model its role, the A2UI format and the catalog.
  late final String systemPrompt = '$_role\n\n${processor.promptSnippet}';
}

/// The agents the server offers, by id.
class AgentRegistry {
  /// Creates a registry with [agents].
  new(Iterable<AgentDefinition> agents)
    : _agents = {for (final agent in agents) agent.id: agent};

  /// The registry with the three agents of the codelab.
  factory standard() {
    final basic = BasicCatalog.v1_0();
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
        catalog: travelCatalogApi(),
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

  /// The agent with [id], or null when there is none.
  AgentDefinition? operator [](String id) => _agents[id];
}
