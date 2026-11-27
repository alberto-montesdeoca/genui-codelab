import 'package:genui_codelab/a2ui_generator_canvass/a2ui_generator_canvass.dart';
import 'package:genui_codelab/a2ui_generator_canvass/gemini_generate.dart';
import 'package:genui_codelab/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class App extends StatelessWidget {
  const new({super.key});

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
      home: const A2UIGeneratorCanvass(generate: geminiGenerate),
    );
  }
}
