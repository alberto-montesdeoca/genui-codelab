import 'dart:io';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:api/api.dart';
import 'package:genui_api/genui_api.dart';
import 'package:test/test.dart';

import '../helpers.dart';

void main() {
  test(
    'the v0.9 transcript the Android tests read is what the server sends',
    () async {
      final model = MockModelClient();
      answerWith(model, [validChunksV09]);
      final service = AgentService(model: model);
      final session = service.createSession(
        uiGeneratorAgentId,
        protocol: A2uiProtocolVersion.v0_9,
      )!;
      final events = await service.send(session, 'a form').toList();
      final expected = events.map(encodeNdjsonLine).join();

      final file = File(
        '../apps/genui_android/app/src/test/resources/a2ui/v0_9/transcript.ndjson',
      );
      if (Platform.environment['UPDATE_ANDROID_FIXTURES'] == '1') {
        file
          ..createSync(recursive: true)
          ..writeAsStringSync(expected);
      }
      expect(
        file.readAsStringSync(),
        equals(expected),
        reason: 'Regenerate it with UPDATE_ANDROID_FIXTURES=1 and the tests.',
      );
    },
  );
}
