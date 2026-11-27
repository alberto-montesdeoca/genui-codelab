import 'dart:convert';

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
  const new({
    required this.generate,
    this.catalog,
    this.role,
    this.title,
    this.hint = 'Ask for a UI',
    super.key,
  });

  final GenerateChat generate;

  /// What the model can draw. The basic catalog when null.
  final CatalogImplementation? catalog;

  /// What the model is told it is. A generic UI assistant when null.
  final String? role;

  /// Shown in an app bar when given.
  final String? title;
  final String hint;

  @override
  State<A2UIGeneratorChat> createState() => _A2UIGeneratorChatState();
}

/// One exchange: the user's prompt and the model's answer, which is a
/// sequence of text and surfaces in the order the model wrote them.
///
/// Chat mode: every answer shows new UI, so each turn has its own renderer
/// and a surface id never clashes with one from an earlier turn.
class _Turn {
  new(this.prompt, this.catalog, {this.hidden = false})
    : processor = MessageProcessor<ComponentImplementation>(
        catalogs: [catalog],
      );

  final String prompt;
  final CatalogImplementation catalog;

  /// A message the app sent on the user's behalf (an action): the model
  /// gets it, but it is not shown as a bubble.
  final bool hidden;
  MessageProcessor<ComponentImplementation> processor;
  final List<Object> parts = []; // String | SurfaceModel
  final StringBuffer raw = StringBuffer();
  String? error;

  /// How many times the request has been repeated after a failure.
  int retries = 0;

  /// Forgets the answer so far, to ask again. The surfaces already created
  /// go with the old renderer, so the new answer can reuse their ids.
  void reset() {
    processor.dispose();
    processor = MessageProcessor<ComponentImplementation>(catalogs: [catalog]);
    parts.clear();
    raw.clear();
  }
}

class _A2UIGeneratorChatState extends State<A2UIGeneratorChat> {
  final promptController = TextEditingController();
  final scrollController = ScrollController();
  final turns = <_Turn>[];
  late final CatalogImplementation catalog;
  late final A2uiGenerator generator;
  late final A2uiRequestProcessor requestProcessor;
  late final String systemPrompt;
  bool generating = false;

  @override
  void initState() {
    super.initState();
    catalog = widget.catalog ?? basicCatalog();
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
    systemPrompt =
        '${widget.role ?? _role}\n\n${requestProcessor.promptSnippet}';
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

  /// Scrolls to the end of the chat once the next frame has laid out the new
  /// content, so the latest answer is in view.
  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scrollController.hasClients) return;
      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  /// How many times a failed request is repeated before giving up.
  static const maxRetries = 3;

  /// Shows the surfaces the turn's renderer creates, and sends the actions
  /// of its components (a submitted form...) as the user's next message.
  void _bind(_Turn turn) {
    turn.processor.model.onSurfaceCreated.subscribe((surface) {
      setState(() => turn.parts.add(surface));
      _scrollToEnd();
    });
    turn.processor.model.onAction.subscribe(
      (action) => send(
        text:
            'Action "${action.name}" from surface ${action.surfaceId}: '
            '${jsonEncode(action.context)}',
        hidden: true,
      ),
    );
  }

  Future<void> send({String? text, bool hidden = false}) async {
    final prompt = (text ?? promptController.text).trim();
    if (prompt.isEmpty || generating) return;
    final turn = _Turn(prompt, catalog, hidden: hidden);
    _bind(turn);
    if (text == null) promptController.clear();
    setState(() {
      turns.add(turn);
      generating = true;
    });
    _scrollToEnd();
    // Messages that tell the model what went wrong in the last attempt.
    var feedback = <ChatMessage>[];
    while (mounted) {
      try {
        await _read(turn, feedback);
        break;
      } on Object catch (e) {
        final message = e is A2uiError ? '${e.code}: ${e.message}' : '$e';
        if (turn.retries >= maxRetries) {
          // Out of retries: keep what was valid and show the error.
          if (e is A2uiError) _render(turn, e.partialResults);
          turn.error = message;
          break;
        }
        // Ask again, showing the model its failed answer and the error.
        final failed = turn.raw.toString();
        feedback = [
          if (failed.isNotEmpty) (fromUser: false, text: failed),
          (
            fromUser: true,
            text:
                'That answer failed with: $message\n'
                'Answer again, fixing it.',
          ),
        ];
        setState(() {
          turn
            ..reset()
            ..retries += 1;
          _bind(turn);
        });
      }
    }
    if (mounted) setState(() => generating = false);
    _scrollToEnd();
  }

  /// Reads the answer chunk by chunk and renders each part as soon as it is
  /// ready, so the UI is painted while the answer arrives. Throws when the
  /// request or the answer fails.
  Future<void> _read(_Turn turn, List<ChatMessage> feedback) async {
    // No state: in chat mode each answer is checked on its own.
    final reader = requestProcessor.openStream();
    await for (final chunk in widget.generate(
      systemPrompt: systemPrompt,
      history: [...history, ...feedback],
    )) {
      turn.raw.write(chunk);
      _render(turn, reader.feed(chunk));
    }
    _render(turn, reader.close());
  }

  void _render(_Turn turn, List<ResponsePart> parts) {
    if (!mounted) return;
    setState(() {
      for (final part in parts) {
        switch (part) {
          case TextPart(:final text):
            // The stream splits text anywhere: join it into one paragraph.
            if (turn.parts.isNotEmpty && turn.parts.last is String) {
              turn.parts[turn.parts.length - 1] = '${turn.parts.last}$text';
            } else {
              turn.parts.add(text);
            }
          case A2uiPart(:final a2ui):
            // Creating a surface adds it to turn.parts (see send).
            turn.processor.processMessages(a2ui);
        }
      }
    });
    _scrollToEnd();
  }

  @override
  void dispose() {
    promptController.dispose();
    scrollController.dispose();
    for (final turn in turns) {
      turn.processor.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    return Scaffold(
      appBar: title == null ? null : AppBar(title: Text(title)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: scrollController,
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
                      decoration: InputDecoration(
                        hintText: widget.hint,
                        border: const OutlineInputBorder(),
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
          if (!turn.hidden)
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
          if (turn.retries > 0 && error == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Retried ${turn.retries}/${_A2UIGeneratorChatState.maxRetries}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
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
