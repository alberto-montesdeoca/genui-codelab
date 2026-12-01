import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';
// The A2UI basic catalog widgets need Flutter's own Material ancestor.
import 'package:flutter/material.dart' as flutter show Material;
import 'package:material_ui/material_ui.dart';

class HelloA2ui extends StatefulWidget {
  const new({super.key});

  @override
  State<HelloA2ui> createState() => _HelloA2uiState();
}

class _HelloA2uiState extends State<HelloA2ui> {
  final processor = MessageProcessor<ComponentImplementation>(
    catalogs: [basicCatalog()],
  );
  SurfaceModel<ComponentImplementation>? surface;
  String? error;

  @override
  void initState() {
    super.initState();
    processor.model.onSurfaceCreated.subscribe(
      (created) => setState(() => surface = created),
    );
    processor.model.onSurfaceDeleted.subscribe((id) {
      if (surface?.id == id) setState(() => surface = null);
    });
    processor.model.onAction.subscribe((action) {
      if (action.name == 'submit') {
        final name = action.context['name'];
        final accepted = action.context['accepted'];
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hi $name! Accepted: $accepted')),
        );
      }
    });
    // Errors found while rendering (unknown type, cycle...).
    processor.model.onError.subscribe(
      (e) => setState(() => error = '${e.code}: ${e.message}'),
    );

    // In an app, these messages come from an agent.
    try {
      processor.processMessages(
        _messages,
        validationConfig: ValidationConfig.strict,
      );
    } on A2uiError catch (e) {
      // Errors thrown while processing (only with a ValidationConfig).
      error = '${e.code}: ${e.message}';
    }
  }

  static const _messages = <Map<String, Object?>>[
    {
      'version': '1.0',
      'createSurface': {'surfaceId': 'hello', 'catalogId': BasicCatalog.v1_0Id},
    },
    {
      'version': '1.0',
      'updateDataModel': {
        'surfaceId': 'hello',
        'path': '/form',
        'value': {'name': '', 'accepted': false},
      },
    },
    {
      'version': '1.0',
      'updateComponents': {
        'surfaceId': 'hello',
        'components': [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['greeting', 'name', 'accepted', 'submit'],
          },
          {'id': 'greeting', 'component': 'Text', 'text': 'Hello, A2UI!'},
          {
            'id': 'name',
            'component': 'TextField',
            'label': 'Name',
            'value': {'@path': '/form/name'},
          },
          {
            'id': 'accepted',
            'component': 'CheckBox',
            'label': 'I accept',
            'value': {'@path': '/form/accepted'},
          },
          {
            'id': 'submit',
            'component': 'Button',
            'child': 'submit_label',
            'variant': 'primary',
            'action': {
              'event': {
                'name': 'submit',
                'context': {
                  'name': {'@path': '/form/name'},
                  'accepted': {'@path': '/form/accepted'},
                },
              },
            },
          },
          {'id': 'submit_label', 'component': 'Text', 'text': 'Submit'},
        ],
      },
    },
  ];

  @override
  void dispose() {
    processor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surface = this.surface;
    final error = this.error;
    return Scaffold(
      body: Column(
        children: [
          if (error != null) _ErrorBanner(message: error),
          Expanded(
            child: surface == null
                ? const SizedBox.shrink()
                : Center(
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
    return SafeArea(
      bottom: false,
      child: ColoredBox(
        color: colors.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.error_outline, color: colors.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(color: colors.onErrorContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
