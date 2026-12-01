import 'package:genui_api/genui_api.dart';

/// Prompts and actions travel over [baseUrl], so it must be https unless
/// [allowInsecure] is set, as in development.
AgentClient agentClientFor(String baseUrl, {bool allowInsecure = false}) {
  if (baseUrl.isEmpty) {
    throw StateError('Missing --dart-define=API_BASE_URL=<server url>.');
  }
  final uri = Uri.parse(baseUrl);
  if (!allowInsecure && uri.scheme != 'https') {
    throw StateError('API_BASE_URL must be https, got $baseUrl.');
  }
  return AgentClient(baseUrl: uri);
}
