import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';
// The A2UI basic catalog widgets need Flutter's own Material ancestor.
import 'package:flutter/material.dart' as flutter show Material;
import 'package:material_ui/material_ui.dart';

/// Streams the model's response to [prompt], in chunks, given the
/// [systemPrompt] that teaches it A2UI.
typedef GenerateResponse = Stream<String> Function({
  required String systemPrompt,
  required String prompt,
});

class A2UIGeneratorCanvass extends StatefulWidget {
  const new({required this.generate, super.key});

  final GenerateResponse generate;

  @override
  State<A2UIGeneratorCanvass> createState() => _A2UIGeneratorCanvassState();
}

class _A2UIGeneratorCanvassState extends State<A2UIGeneratorCanvass> {
  final promptController = TextEditingController();
  late final CatalogImplementation catalog;
  late final MessageProcessor<ComponentImplementation> processor;
  late final A2uiGenerator generator;
  late final A2uiRequestProcessor requestProcessor;
  late final String systemPrompt;
  // Canvas mode: one state for the whole conversation, so each turn updates
  // the surfaces the earlier turns built.
  late RendererState canvasState;
  // Bumped on Back, so a response still streaming stops painting.
  int turn = 0;
  SurfaceModel<ComponentImplementation>? surface;
  bool showingResult = false;
  String? error;

  @override
  void initState() {
    super.initState();
    catalog = basicCatalog();
    // Renders what the agent generates.
    processor = MessageProcessor<ComponentImplementation>(catalogs: [catalog]);
    processor.model.onSurfaceCreated.subscribe(
      (created) => setState(() => surface = created),
    );
    processor.model.onSurfaceDeleted.subscribe((id) {
      if (surface?.id == id) setState(() => surface = null);
    });
    // The agent side: knows the catalogs it can generate UI for. It writes
    // plain A2UI JSON messages instead of the compact express format.
    generator = A2uiGenerator(
      catalogs: [CatalogConfig(catalog)],
      inferenceFormatFactory: const DirectJsonFormatFactory(),
    );
    // Negotiates with what the renderer can draw.
    requestProcessor = generator.createProcessor(
      processor.getRendererCapabilities(
        const CapabilitiesOptions(versions: [A2uiProtocolVersion.v1_0]),
      ),
    );
    canvasState = requestProcessor.createState();
    // The snippet teaches the model the format and the catalog; the agent
    // adds its own role around it.
    systemPrompt = '$_role\n\n${requestProcessor.promptSnippet}';
  }

  static const _role =
      'You are a UI generator. Answer every request by building a user '
      'interface with A2UI.';

  Future<void> send() async {
    final prompt = promptController.text.trim();
    if (prompt.isEmpty) return;
    setState(() {
      showingResult = true;
      error = null;
    });
    try {
      await renderResponse(
        widget.generate(systemPrompt: systemPrompt, prompt: prompt),
      );
    } on Object catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  /// Reads the model's response chunk by chunk and renders each message as
  /// soon as it is ready, so the UI is painted while the response arrives.
  Future<void> renderResponse(Stream<String> chunks) async {
    final current = turn;
    final reader = requestProcessor.openStream(state: canvasState);
    try {
      await for (final chunk in chunks) {
        if (current != turn) return;
        _render(reader.feed(chunk));
      }
      if (current != turn) return;
      _render(reader.close());
    } on A2uiError catch (e) {
      if (current != turn) return;
      // Parts made ready before the failure are still valid.
      _render(e.partialResults);
      if (mounted) setState(() => error = '${e.code}: ${e.message}');
    }
  }

  void _render(List<ResponsePart> parts) {
    for (final part in parts) {
      // Text parts are the model's prose; only A2UI messages draw UI.
      if (part is A2uiPart) processor.processMessages(part.a2ui);
    }
  }

  /// Clears the generated UI so the next prompt starts from scratch: a new
  /// `createSurface` for an existing surface would be rejected.
  void back() {
    turn++;
    [for (final s in processor.model.allSurfaces) s.id]
        .forEach(processor.model.deleteSurface);
    canvasState = requestProcessor.createState();
    setState(() => showingResult = false);
  }

  @override
  void dispose() {
    promptController.dispose();
    processor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!showingResult) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: TextField(
                    controller: promptController,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    decoration: const InputDecoration(
                      hintText: 'Describe the UI you want',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: send, child: const Text('Send')),
              ],
            ),
          ),
        ),
      );
    }
    final surface = this.surface;
    final error = this.error;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: back),
        title: const Text('Generated UI'),
      ),
      body: Column(
        children: [
          if (error != null) _ErrorBanner(message: error),
          Expanded(
            child: surface == null
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    child: flutter.Material(
                      child: A2uiSurface(surface: surface),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const new({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(message, style: TextStyle(color: colors.onErrorContainer)),
      ),
    );
  }
}
