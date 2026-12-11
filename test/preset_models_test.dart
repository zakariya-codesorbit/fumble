import 'package:flutter_test/flutter_test.dart';
import 'package:fumble/data/models/playground_adventure.dart';
import 'package:fumble/data/models/wait2_preset.dart';

void main() {
  group('Wait2Preset.fromMap', () {
    final data = <String, dynamic>{
      'presetId': 'typo-in-field',
      'title': '  Defiant Boxer ',
      'subtitle': 'Take the hit',
      'category': 'ACTION',
      'place': 'A boxing gym',
      'note': 'Throws a punch',
      'mediaType': 'image',
      'imageStoragePath': 'wait2_presets/defiant-boxer/image.png',
      'imageUrl': 'https://example.com/image.png',
      'sortOrder': 2,
      'isActive': true,
    };

    test('uses the document id, not the presetId field', () {
      final preset = Wait2Preset.fromMap('defiant-boxer', data);
      expect(preset.id, 'defiant-boxer');
      expect(preset.title, 'Defiant Boxer');
      expect(preset.sortOrder, 2);
      expect(preset.isActive, isTrue);
      expect(preset.isImagePreset, isTrue);
      expect(preset.isVideoPreset, isFalse);
    });

    test('keeps the case of Console-created ids', () {
      expect(Wait2Preset.fromMap('MyNewPreset', data).id, 'MyNewPreset');
    });

    test('isActive is strict: a missing flag is not active', () {
      final withoutFlag = Map<String, dynamic>.from(data)..remove('isActive');
      expect(Wait2Preset.fromMap('x', withoutFlag).isActive, isFalse);
    });

    test('mediaType normalises; anything but "video" is an image', () {
      Wait2Preset withType(Object? type) =>
          Wait2Preset.fromMap('x', {...data, 'mediaType': type});
      expect(withType('VIDEO').isVideoPreset, isTrue);
      expect(withType('video').mediaType, 'video');
      expect(withType('gif').isImagePreset, isTrue);
      expect(withType(null).isImagePreset, isTrue);
    });

    test('tolerates a minimal Console-created document', () {
      final preset = Wait2Preset.fromMap('bare', {'isActive': true});
      expect(preset.title, '');
      expect(preset.category, '');
      expect(preset.imageUrl, '');
      expect(preset.displayImageUrl, '');
      expect(preset.sortOrder, 0);
    });

    test('displayImageUrl prefers the thumbnail, then the image', () {
      final base = Wait2Preset.fromMap('x', data);
      expect(base.displayImageUrl, 'https://example.com/image.png');

      final resolved = base.withResolvedUrls(
        imageUrl: 'https://cdn/full.png',
        thumbnailUrl: 'https://cdn/thumb.png',
      );
      expect(resolved.displayImageUrl, 'https://cdn/thumb.png');

      final noThumb = base.withResolvedUrls(
        imageUrl: 'https://cdn/full.png',
        thumbnailUrl: '',
      );
      expect(noThumb.displayImageUrl, 'https://cdn/full.png');
    });

    test('withResolvedUrls keeps an existing video URL unless replaced', () {
      final preset = Wait2Preset.fromMap('v', {
        ...data,
        'mediaType': 'video',
        'videoUrl': 'https://example.com/old.mp4',
      });
      expect(
        preset
            .withResolvedUrls(imageUrl: '', thumbnailUrl: '')
            .videoUrl,
        'https://example.com/old.mp4',
      );
      expect(
        preset
            .withResolvedUrls(
              imageUrl: '',
              thumbnailUrl: '',
              videoUrl: 'https://cdn/new.mp4',
            )
            .videoUrl,
        'https://cdn/new.mp4',
      );
    });
  });

  group('PlaygroundAdventure.fromMap', () {
    test('maps the schema and uses the document id', () {
      final adventure = PlaygroundAdventure.fromMap('moon_landing', {
        'presetId': 'something-else',
        'title': 'Moon Landing',
        'description': 'One small step',
        'place': 'The Moon',
        'note': 'Plant the flag',
        'imageStoragePath': 'playground_presets/moon_landing/image.png',
        'sortOrder': 1,
        'isActive': true,
      });
      expect(adventure.id, 'moon_landing');
      expect(adventure.title, 'Moon Landing');
      expect(adventure.note, 'Plant the flag');
      expect(adventure.mediaType, 'image');
      expect(adventure.isActive, isTrue);
    });

    test('note falls back to the description', () {
      final adventure = PlaygroundAdventure.fromMap('x', {
        'title': 'T',
        'description': 'Only a description',
        'isActive': true,
      });
      expect(adventure.note, 'Only a description');
    });

    test('isActive is strict and sortOrder defaults to 0', () {
      final adventure = PlaygroundAdventure.fromMap('x', {'title': 'T'});
      expect(adventure.isActive, isFalse);
      expect(adventure.sortOrder, 0);
      expect(adventure.displayImageUrl, '');
    });

    test('displayImageUrl prefers the thumbnail', () {
      final adventure = PlaygroundAdventure.fromMap('x', {
        'title': 'T',
        'isActive': true,
        'imageUrl': 'https://example.com/full.png',
      }).withResolvedUrls(
        imageUrl: 'https://cdn/full.png',
        thumbnailUrl: 'https://cdn/thumb.png',
      );
      expect(adventure.displayImageUrl, 'https://cdn/thumb.png');
    });
  });
}
