import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';
// The A2UI basic catalog widgets need Flutter's own Material ancestor.
import 'package:flutter/material.dart' as flutter show Material;
import 'package:genui_codelab/gemini/gemini_generate.dart';
import 'package:material_ui/material_ui.dart';

/// Streams the model's answer to the conversation [history], in chunks,
/// given the [systemPrompt] that teaches it A2UI.
typedef GenerateChat = Stream<String> Function({
  required String systemPrompt,
  required List<ChatMessage> history,
});

class A2UIGeneratorChat extends StatefulWidget {
  const new({required this.generate, super.key});

  final GenerateChat generate;

  @override
  State<A2UIGeneratorChat> createState() => _A2UIGeneratorChatState();
}

/// One exchange: the user's prompt and the model's answer, which is a
/// sequence of text and surfaces in the order the model wrote them.
///
/// Chat mode: every answer shows new UI, so each turn has its own renderer
/// and a surface id never clashes with one from an earlier turn.
class _Turn {
  new(this.prompt, CatalogImplementation catalog)
    : processor = MessageProcessor<ComponentImplementation>(
        catalogs: [catalog],
      );

  final String prompt;
  final MessageProcessor<ComponentImplementation> processor;
  final List<Object> parts = []; // String | SurfaceModel
  final StringBuffer raw = StringBuffer();
  String? error;
}

class _A2UIGeneratorChatState extends State<A2UIGeneratorChat> {
  final promptController = TextEditingController();
  final turns = <_Turn>[];
  late final CatalogImplementation catalog;
  late final A2uiGenerator generator;
  late final A2uiRequestProcessor requestProcessor;
  late final String systemPrompt;
  bool generating = false;

  @override
  void initState() {
    super.initState();
    catalog = basicCatalog();
    generator = A2uiGenerator(
      catalogs: [CatalogConfig(catalog)],
      inferenceFormatFactory: const DirectJsonFormatFactory(),
    );
    // Negotiates with what the renderer can draw. Every turn's renderer has
    // the same catalog, so the capabilities of a throwaway one are enough.
    final probe = MessageProcessor<ComponentImplementation>(
      catalogs: [catalog],
    );
    requestProcessor = generator.createProcessor(
      probe.getRendererCapabilities(
        const CapabilitiesOptions(versions: [A2uiProtocolVersion.v1_0]),
      ),
    );
    probe.dispose();
    systemPrompt = '$_role\n\n${requestProcessor.promptSnippet}';
  }

  static const _role =
      'You are a chat assistant that answers with user interfaces. Reply '
      'with a short text and build the UI with A2UI. Every answer builds new '
      'surfaces with new ids.';

  List<ChatMessage> get history => [
    for (final turn in turns) ...[
      (fromUser: true, text: turn.prompt),
      if (turn.raw.isNotEmpty) (fromUser: false, text: turn.raw.toString()),
    ],
  ];

  Future<void> send() async {
    final prompt = promptController.text.trim();
    if (prompt.isEmpty || generating) return;
    final turn = _Turn(prompt, catalog);
    turn.processor.model.onSurfaceCreated.subscribe(
      (surface) => setState(() => turn.parts.add(surface)),
    );
    promptController.clear();
    setState(() {
      turns.add(turn);
      generating = true;
    });
    try {
      await _read(turn);
    } on Object catch (e) {
      turn.error = '$e';
    }
    if (mounted) setState(() => generating = false);
  }

  /// Reads the answer chunk by chunk and renders each part as soon as it is
  /// ready, so the UI is painted while the answer arrives.
  Future<void> _read(_Turn turn) async {
    // No state: in chat mode each answer is checked on its own.
    final reader = requestProcessor.openStream();
    try {
      await for (final chunk in widget.generate(
        systemPrompt: systemPrompt,
        history: history,
      )) {
        turn.raw.write(chunk);
        _render(turn, reader.feed(chunk));
      }
      _render(turn, reader.close());
    } on A2uiError catch (e) {
      // Parts made ready before the failure are still valid.
      _render(turn, e.partialResults);
      turn.error = '${e.code}: ${e.message}';
    }
  }

  void _render(_Turn turn, List<ResponsePart> parts) {
    if (!mounted) return;
    setState(() {
      for (final part in parts) {
        switch (part) {
          case TextPart(:final text):
            turn.parts.add(text);
          case A2uiPart(:final a2ui):
            // Creating a surface adds it to turn.parts (see send).
            turn.processor.processMessages(a2ui);
        }
      }
    });
  }

  @override
  void dispose() {
    promptController.dispose();
    for (final turn in turns) {
      turn.processor.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final turn in turns) _TurnView(turn: turn),
                  if (generating)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: LinearProgressIndicator(),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: promptController,
                      minLines: 1,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        hintText: 'Ask for a UI',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: generating ? null : send,
                    icon: const Icon(Icons.send),
                    tooltip: 'Send',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TurnView extends StatelessWidget {
  const new({required this.turn});

  final _Turn turn;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final error = turn.error;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(turn.prompt),
              ),
            ),
          ),
          for (final part in turn.parts)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: switch (part) {
                final String text => Text(text),
                final SurfaceModel<ComponentImplementation> surface =>
                  flutter.Material(child: A2uiSurface(surface: surface)),
                _ => const SizedBox.shrink(),
              },
            ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(error, style: TextStyle(color: colors.error)),
            ),
        ],
      ),
    );
  }
}
