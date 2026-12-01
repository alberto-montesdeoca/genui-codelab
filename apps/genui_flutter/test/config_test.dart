import 'package:flutter_test/flutter_test.dart';
import 'package:genui_codelab/config.dart';

void main() {
  group('agentClientFor', () {
    test('builds a client for the server url', () {
      final client = agentClientFor('http://localhost:8080');
      expect(client.baseUrl, Uri.parse('http://localhost:8080'));
    });

    test('refuses a build without the server url', () {
      expect(() => agentClientFor(''), throwsStateError);
    });
  });
}
