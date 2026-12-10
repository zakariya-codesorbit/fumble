import 'package:flutter_test/flutter_test.dart';
import 'package:fumble/utils/wait2_story_prompt_validator.dart';

void main() {
  group('Wait2StoryPromptValidator', () {
    test('Example A – all checks passed', () {
      final r = Wait2StoryPromptValidator.validate(
        'Two friends are walking together on a beautiful beach during sunset.',
      );
      expect(r.whereDone, isTrue);
      expect(r.whoDone, isTrue);
      expect(r.whatDone, isTrue);
      expect(r.canGenerate, isTrue);
    });

    test('Example B – missing location', () {
      final r = Wait2StoryPromptValidator.validate(
        'Two friends are walking together and laughing.',
      );
      expect(r.whereDone, isFalse);
      expect(r.whoDone, isTrue);
      expect(r.whatDone, isTrue);
      expect(r.canGenerate, isFalse);
    });

    test('Example C – missing subjects', () {
      final r = Wait2StoryPromptValidator.validate(
        'At a beautiful beach during sunset, walking and enjoying the view.',
      );
      expect(r.whereDone, isTrue);
      expect(r.whoDone, isFalse);
      expect(r.whatDone, isTrue);
      expect(r.canGenerate, isFalse);
    });

    test('Example D – missing activity', () {
      final r = Wait2StoryPromptValidator.validate(
        'Two friends at a beautiful beach during sunset.',
      );
      expect(r.whereDone, isTrue);
      expect(r.whoDone, isTrue);
      expect(r.whatDone, isFalse);
      expect(r.canGenerate, isFalse);
    });

    test('Example E – too vague', () {
      final r = Wait2StoryPromptValidator.validate(
        'Beautiful memories together.',
      );
      expect(r.whereDone, isFalse);
      expect(r.whoDone, isFalse);
      expect(r.whatDone, isFalse);
      expect(r.canGenerate, isFalse);
    });

    test('Example F – different sentence structure', () {
      final r = Wait2StoryPromptValidator.validate(
        'A couple enjoys a romantic dinner inside a restaurant.',
      );
      expect(r.whereDone, isTrue);
      expect(r.whoDone, isTrue);
      expect(r.whatDone, isTrue);
      expect(r.canGenerate, isTrue);
    });

    test('empty / whitespace fails', () {
      expect(Wait2StoryPromptValidator.validate('').canGenerate, isFalse);
      expect(Wait2StoryPromptValidator.validate('   ').canGenerate, isFalse);
    });

    test('beach alone does not pass all checks', () {
      final r = Wait2StoryPromptValidator.validate('beach');
      expect(r.whereDone, isFalse);
      expect(r.canGenerate, isFalse);
    });

    test('gibberish fails', () {
      final r = Wait2StoryPromptValidator.validate('8jsiqwds8128dij1i2');
      expect(r.gibberish, isTrue);
      expect(r.canGenerate, isFalse);
    });
  });
}
