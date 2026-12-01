import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';
// The A2UI basic catalog widgets need Flutter's own Material ancestor.
import 'package:flutter/material.dart' as flutter show Material;
import 'package:genui_api/genui_api.dart';
import 'package:material_ui/material_ui.dart';

class A2UIGeneratorChat extends StatefulWidget {
  const new({
    required this.client,
    this.agentId = chatAgentId,
    this.catalog,
    this.title,
    this.hint = 'Ask for a UI',
    super.key,
  });

  final AgentClient client;

  /// The server agent to talk to. It must draw with [catalog].
  final String agentId;

  /// What the agent can draw. The basic catalog when null.
  final CatalogImplementation? catalog;

  /// Shown in an app bar when given.
  final String? title;
  final String hint;

  @override
  State<A2UIGeneratorChat> createState() => _A2UIGeneratorChatState();
}

/// One exchange: the user's prompt and the agent's answer, which is a
/// sequence of text and surfaces in the order it wrote them.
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

  /// An action the app sent on the user's behalf: not shown as a bubble.
  final bool hidden;
  MessageProcessor<ComponentImplementation> processor;
  final List<Object> parts = []; // String | SurfaceModel
  String? error;

  /// How many times the server retried the answer.
  int retries = 0;

  /// Forgets the answer so far. The surfaces already created go with the old
  /// renderer, so the new answer can reuse their ids.
  void reset() {
    processor.dispose();
    processor = MessageProcessor<ComponentImplementation>(catalogs: [catalog]);
    parts.clear();
  }
}

class _A2UIGeneratorChatState extends State<A2UIGeneratorChat> {
  final promptController = TextEditingController();
  final scrollController = ScrollController();
  final turns = <_Turn>[];
  late final CatalogImplementation catalog;
  late final AgentSession session;
  bool generating = false;

  @override
  void initState() {
    super.initState();
    catalog = widget.catalog ?? basicCatalog();
    session = AgentSession(client: widget.client, agentId: widget.agentId);
  }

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

  /// Shows the surfaces the turn's renderer creates, and sends the actions
  /// of its components (a submitted form...) to the agent.
  void _bind(_Turn turn) {
    turn.processor.model.onSurfaceCreated.subscribe((surface) {
      setState(() => turn.parts.add(surface));
      _scrollToEnd();
    });
    turn.processor.model.onAction.subscribe(_sendAction);
  }

  Future<void> send() {
    final prompt = promptController.text.trim();
    if (prompt.isEmpty || generating) return Future.value();
    promptController.clear();
    return _ask(_Turn(prompt, catalog), () => session.send(prompt));
  }

  Future<void> _sendAction(A2uiRendererAction action) {
    if (generating) return Future.value();
    final message = ActionMessage(
      version: A2uiProtocolVersion.v1_0.jsonValue,
      action: action,
    );
    return _ask(
      _Turn('', catalog, hidden: true),
      () => session.sendAction(message.toJson().cast<String, Object?>()),
    );
  }

  Future<void> _ask(_Turn turn, Stream<AgentEvent> Function() events) async {
    _bind(turn);
    setState(() {
      turns.add(turn);
      generating = true;
    });
    _scrollToEnd();
    try {
      await for (final event in events()) {
        if (!mounted) return;
        _apply(turn, event);
      }
    } on Object catch (e) {
      if (mounted) setState(() => turn.error = '$e');
    }
    if (mounted) setState(() => generating = false);
    _scrollToEnd();
  }

  void _apply(_Turn turn, AgentEvent event) {
    switch (event) {
      case TextEvent(:final text):
        setState(() {
          // The stream splits text anywhere: join it into one paragraph.
          if (turn.parts.isNotEmpty && turn.parts.last is String) {
            turn.parts[turn.parts.length - 1] = '${turn.parts.last}$text';
          } else {
            turn.parts.add(text);
          }
        });
      case A2uiEvent(:final message):
        // Creating a surface adds it to turn.parts (see _bind).
        turn.processor.processMessages(message);
      case ResetEvent():
        setState(() {
          turn
            ..reset()
            ..retries += 1;
          _bind(turn);
        });
      case ErrorEvent(:final code, :final message, :final partial):
        for (final event in partial) {
          _apply(turn, event);
        }
        setState(() => turn.error = '$code: $message');
      case DoneEvent():
        break;
    }
    _scrollToEnd();
  }

  @override
  void dispose() {
    promptController.dispose();
    scrollController.dispose();
    for (final turn in turns) {
      turn.processor.dispose();
    }
    unawaited(session.close());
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
                'Retried ${turn.retries}',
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
