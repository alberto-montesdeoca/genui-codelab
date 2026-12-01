import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';
// The A2UI basic catalog widgets need Flutter's own Material ancestor.
import 'package:flutter/material.dart' as flutter show Material;
import 'package:genui_api/genui_api.dart';
import 'package:material_ui/material_ui.dart';

class A2UIGeneratorCanvass extends StatefulWidget {
  const new({required this.client, super.key});

  final AgentClient client;

  @override
  State<A2UIGeneratorCanvass> createState() => _A2UIGeneratorCanvassState();
}

class _A2UIGeneratorCanvassState extends State<A2UIGeneratorCanvass> {
  final promptController = TextEditingController();
  late final AgentSession session;
  late final MessageProcessor<ComponentImplementation> processor;
  // Bumped on Back, so an answer still streaming stops painting.
  int turn = 0;
  SurfaceModel<ComponentImplementation>? surface;
  bool showingResult = false;
  String? error;

  @override
  void initState() {
    super.initState();
    session = AgentSession(client: widget.client, agentId: uiGeneratorAgentId);
    processor = MessageProcessor<ComponentImplementation>(
      catalogs: [basicCatalog()],
    );
    processor.model.onSurfaceCreated.subscribe(
      (created) => setState(() => surface = created),
    );
    processor.model.onSurfaceDeleted.subscribe((id) {
      if (surface?.id == id) setState(() => surface = null);
    });
  }

  Future<void> send() async {
    final prompt = promptController.text.trim();
    if (prompt.isEmpty) return;
    setState(() {
      showingResult = true;
      error = null;
    });
    final current = turn;
    try {
      await for (final event in session.send(prompt)) {
        if (current != turn) return;
        _apply(event);
      }
    } on Object catch (e) {
      if (current == turn && mounted) setState(() => error = '$e');
    }
  }

  void _apply(AgentEvent event) {
    switch (event) {
      case A2uiEvent(:final message):
        processor.processMessages(message);
      case ErrorEvent(:final code, :final message, :final partial):
        // The events that were valid before the failure still draw.
        partial.forEach(_apply);
        if (mounted) setState(() => error = '$code: $message');
      // The canvas never retries, so the server sends no `reset`.
      case TextEvent() || ResetEvent() || DoneEvent():
        break;
    }
  }

  /// Clears the generated UI so the next prompt starts from scratch: a new
  /// `createSurface` for an existing surface would be rejected.
  void back() {
    turn++;
    [for (final s in processor.model.allSurfaces) s.id]
        .forEach(processor.model.deleteSurface);
    unawaited(session.reset());
    setState(() => showingResult = false);
  }

  @override
  void dispose() {
    // Stops an answer still streaming from painting.
    turn++;
    promptController.dispose();
    processor.dispose();
    unawaited(session.close());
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
                ? Center(
                    child: error == null
                        ? const CircularProgressIndicator()
                        : null,
                  )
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
