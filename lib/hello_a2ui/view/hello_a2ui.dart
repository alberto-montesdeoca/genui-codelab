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

    // In an app, these messages come from an agent.
    processor.processMessages([
      {
        'version': '1.0',
        'createSurface': {
          'surfaceId': 'hello',
          'catalogId': BasicCatalog.v1_0Id,
        },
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
    ]);
  }

  @override
  void dispose() {
    processor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surface = this.surface;
    return Scaffold(
      body: surface == null
          ? null
          : Center(
              child: flutter.Material(child: A2uiSurface(surface: surface)),
            ),
    );
  }
}
