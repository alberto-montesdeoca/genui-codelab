import 'package:genui_api/genui_api.dart';

/// The client for the backend at [baseUrl], which is empty when the build
/// was started without `--dart-define=API_BASE_URL=<server url>`.
AgentClient agentClientFor(String baseUrl) {
  if (baseUrl.isEmpty) {
    throw StateError('Missing --dart-define=API_BASE_URL=<server url>.');
  }
  return AgentClient(baseUrl: Uri.parse(baseUrl));
}
