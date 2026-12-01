import 'dart:io';

import 'package:api/api.dart';
import 'package:test/test.dart';

void main() {
  late Directory directory;

  setUp(() => directory = Directory.systemTemp.createTempSync('env_test'));
  tearDown(() => directory.deleteSync(recursive: true));

  String envFile(String content) {
    final file = File('${directory.path}/.env')..writeAsStringSync(content);
    return file.path;
  }

  group('loadEnvironment', () {
    test('reads the variables of the file', () {
      final env = loadEnvironment(
        path: envFile('GEMINI_API_KEY=from-file\n'),
        environment: {},
      );
      expect(env['GEMINI_API_KEY'], equals('from-file'));
    });

    test('ignores comments and unquotes values', () {
      final env = loadEnvironment(
        path: envFile('# a comment\nA="quoted value"\nB=plain\n'),
        environment: {},
      );
      expect(env['A'], equals('quoted value'));
      expect(env['B'], equals('plain'));
    });

    test('lets the real environment win over the file', () {
      final env = loadEnvironment(
        path: envFile('GEMINI_API_KEY=from-file\n'),
        environment: {'GEMINI_API_KEY': 'from-environment'},
      );
      expect(env['GEMINI_API_KEY'], equals('from-environment'));
    });

    test('works without a file', () {
      final env = loadEnvironment(
        path: '${directory.path}/missing.env',
        environment: {'GEMINI_API_KEY': 'from-environment'},
      );
      expect(env['GEMINI_API_KEY'], equals('from-environment'));
    });

    test('reads the process environment by default', () {
      final env = loadEnvironment(path: '${directory.path}/missing.env');
      expect(env['PATH'], equals(Platform.environment['PATH']));
    });
  });
}
