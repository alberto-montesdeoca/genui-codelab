import 'package:api/api.dart';
import 'package:test/test.dart';

void main() {
  group('requireGeminiApiKey', () {
    test('returns the key', () {
      expect(requireGeminiApiKey({'GEMINI_API_KEY': 'abc'}), equals('abc'));
    });

    test('stops the server when the key is missing', () {
      expect(
        () => requireGeminiApiKey({}),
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
        () => requireGeminiApiKey({'GEMINI_API_KEY': ''}),
        throwsStateError,
      );
    });
  });
}
