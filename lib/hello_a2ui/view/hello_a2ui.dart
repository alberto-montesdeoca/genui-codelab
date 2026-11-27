import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';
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
      if (action.name == 'greet') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hi user!')),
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
        'updateComponents': {
          'surfaceId': 'hello',
          'components': [
            {
              'id': 'root',
              'component': 'Column',
              'children': ['greeting', 'button'],
            },
            {'id': 'greeting', 'component': 'Text', 'text': 'Hello, A2UI!'},
            {
              'id': 'button',
              'component': 'Button',
              'child': 'label',
              'action': {
                'event': {'name': 'greet'},
              },
            },
            {'id': 'label', 'component': 'Text', 'text': 'Say hi'},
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
      body: surface == null ? null : A2uiSurface(surface: surface),
    );
  }
}
