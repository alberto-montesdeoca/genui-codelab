import 'package:a2ui_core/a2ui_core.dart';
import 'package:api/api.dart';
import 'package:mocktail/mocktail.dart';

class MockModelClient extends Mock implements ModelClient;

/// A valid answer: prose plus one A2UI block, split in three chunks the way a
/// model streams it.
final validChunks = [
  'Hi\n<a2ui-json>\n[{"version":"1.0","createSurface":',
  '{"surfaceId":"s1","catalogId":"${BasicCatalog.v1_0Id}"}}]\n',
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

/// Makes [model] answer each call with the next of [answers], and then keep
/// repeating the last one.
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

/// The histories the model was asked with, in order.
List<List<ChatMessage>> historiesOf(MockModelClient model) {
  final captured = verify(
    () => model.generate(
      systemPrompt: any(named: 'systemPrompt'),
      history: captureAny(named: 'history'),
    ),
  ).captured;
  return [for (final history in captured) (history as List).cast()];
}
