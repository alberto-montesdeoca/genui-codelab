import 'package:genui_codelab/app/app.dart';
import 'package:genui_codelab/bootstrap.dart';
import 'package:genui_codelab/config.dart';

Future<void> main() async {
  const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );
  await bootstrap(
    () => App(agentClient: agentClientFor(apiBaseUrl, allowInsecure: true)),
  );
}
