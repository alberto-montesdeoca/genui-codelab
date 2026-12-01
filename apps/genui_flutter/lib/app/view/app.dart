import 'package:genui_api/genui_api.dart';
import 'package:genui_codelab/demo_selector/demo_selector.dart';
import 'package:genui_codelab/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class App extends StatelessWidget {
  const new({required this.agentClient, super.key});

  final AgentClient agentClient;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(
        appBarTheme: AppBarTheme(
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        ),
        useMaterial3: true,
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: DemoSelector(client: agentClient),
    );
  }
}
