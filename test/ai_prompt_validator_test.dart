import 'package:flutter_test/flutter_test.dart';
import 'package:fumble/utils/ai_prompt_validator.dart';

void main() {
  group('AiPromptValidator', () {
    test('rejects empty and too-short prompts', () {
      expect(AiPromptValidator.validate(''), AiPromptIssue.tooShort);
      expect(AiPromptValidator.validate('hi'), AiPromptIssue.tooShort);
      expect(AiPromptValidator.validate('1234567'), AiPromptIssue.tooShort);
    });

    test('rejects gibberish / keyboard mash', () {
      expect(
        AiPromptValidator.validate('8jsiqwds8128dij1i2'),
        AiPromptIssue.meaningless,
      );
      expect(
        AiPromptValidator.validate('asdfghjklqwerty'),
        AiPromptIssue.meaningless,
      );
      expect(
        AiPromptValidator.validate('zxcvwerjasc'),
        AiPromptIssue.meaningless,
      );
      expect(
        AiPromptValidator.validate('aaaaaaaaaaaa'),
        AiPromptIssue.meaningless,
      );
    });

    test('accepts real memory descriptions', () {
      expect(
        AiPromptValidator.validate(
          'Met at a coffee shop near the park for the first time.',
        ),
        isNull,
      );
      expect(
        AiPromptValidator.validate(
          "I'm in Italy on my trip, just me on screen, sightseeing.",
        ),
        isNull,
      );
      expect(
        AiPromptValidator.validate(
          'We talked outside the conference hall after lunch.',
        ),
        isNull,
      );
    });
  });
}
