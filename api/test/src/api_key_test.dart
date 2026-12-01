import 'package:api/api.dart';
import 'package:dotenv/dotenv.dart';
import 'package:test/test.dart';

void main() {
  DotEnv environment(Map<String, String> values) =>
      DotEnv(quiet: true)..addAll(values);

  group('requireGeminiApiKey', () {
    test('returns the key', () {
      expect(
        requireGeminiApiKey(environment({'GEMINI_API_KEY': 'abc'})),
        equals('abc'),
      );
    });

    test('stops the server when the key is missing', () {
      expect(
        () => requireGeminiApiKey(environment({})),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('GEMINI_API_KEY'),
          ),
        ),
      );
    });

    test('stops the server when the key is empty', () {
      expect(
        () => requireGeminiApiKey(environment({'GEMINI_API_KEY': ''})),
        throwsStateError,
      );
    });
  });
}
