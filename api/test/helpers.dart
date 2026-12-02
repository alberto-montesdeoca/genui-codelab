import 'package:a2ui_core/a2ui_core.dart';
import 'package:api/api.dart';
import 'package:mocktail/mocktail.dart';

class MockModelClient extends Mock implements ModelClient;

/// A valid answer, prose plus one A2UI block, in three chunks.
final validChunks = [
  'Hi\n<a2ui-json>\n[{"version":"1.0","createSurface":',
  '{"surfaceId":"s1","catalogId":"${BasicCatalog.v1_0Id}"}}]\n',
  '</a2ui-json>',
];

/// A valid answer for a v0.9 session: a small form, in three chunks.
final List<String> validChunksV09 = [
  'Here is a form.\n<a2ui-json>\n[{"version":"v0.9","createSurface":',
  [
    '{"surfaceId":"hello","catalogId":"${BasicCatalog.v0_9Id}"}},',
    '{"version":"v0.9","updateDataModel":{"surfaceId":"hello",',
    '"path":"/form","value":{"name":"","accepted":false}}},',
    '{"version":"v0.9","updateComponents":{"surfaceId":"hello",',
    '"components":[{"id":"root","component":"Column",',
    '"children":["greeting","name","accepted","submit"]},',
    '{"id":"greeting","component":"Text","text":"Hello, A2UI!"},',
    '{"id":"name","component":"TextField","label":"Name",',
    '"value":{"path":"/form/name"}},',
    '{"id":"accepted","component":"CheckBox","label":"I accept",',
    '"value":{"path":"/form/accepted"}},',
    '{"id":"submit","component":"Button","child":"submit_label",',
    '"variant":"primary","action":{"event":{"name":"submit",',
    '"context":{"name":{"path":"/form/name"},',
    '"accepted":{"path":"/form/accepted"}}}}},',
    '{"id":"submit_label","component":"Text","text":"Submit"}]}}]\n',
  ].join(),
  '</a2ui-json>',
];

/// An answer the A2UI parser rejects.
const bogusChunks = [
  '<a2ui-json>\n[{"version":"1.0","bogus":1}]\n</a2ui-json>',
];

/// Another answer the A2UI parser rejects, with a different error.
const otherBogusChunks = [
  '<a2ui-json>\n[{"version":"1.0","other":1}]\n</a2ui-json>',
];

/// A valid block followed by one the parser rejects, in the same chunk.
final List<String> partiallyValidChunks = [
  [
    'Hi\n<a2ui-json>\n',
    '[{"version":"1.0","createSurface":',
    '{"surfaceId":"s1","catalogId":"${BasicCatalog.v1_0Id}"}}]\n',
    '</a2ui-json>\n',
    bogusChunks.single,
  ].join(),
];

/// Makes [model] answer each call with the next of [answers], then repeat the
/// last one.
void answerWith(MockModelClient model, List<Object> answers) {
  var call = 0;
  when(
    () => model.generate(
      systemPrompt: any(named: 'systemPrompt'),
      history: any(named: 'history'),
    ),
  ).thenAnswer((_) {
    final answer = answers[call < answers.length ? call : answers.length - 1];
    call += 1;
    if (answer is List<String>) return Stream.fromIterable(answer);
    return Stream<String>.error(answer);
  });
}

List<List<ChatMessage>> historiesOf(MockModelClient model) {
  final captured = verify(
    () => model.generate(
      systemPrompt: any(named: 'systemPrompt'),
      history: captureAny(named: 'history'),
    ),
  ).captured;
  return [for (final history in captured) (history as List).cast()];
}
