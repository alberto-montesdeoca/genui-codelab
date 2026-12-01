import 'package:flutter_test/flutter_test.dart';
import 'package:genui_codelab/config.dart';

void main() {
  group('agentClientFor', () {
    test('refuses a plain http url unless it is allowed', () {
      expect(() => agentClientFor('http://api.example.com'), throwsStateError);
      expect(
        agentClientFor('http://localhost:8080', allowInsecure: true).baseUrl,
        Uri.parse('http://localhost:8080'),
      );
      expect(
        agentClientFor('https://api.example.com').baseUrl,
        Uri.parse('https://api.example.com'),
      );
    });

    test('refuses a build without the server url', () {
      expect(() => agentClientFor(''), throwsStateError);
    });
  });
}
