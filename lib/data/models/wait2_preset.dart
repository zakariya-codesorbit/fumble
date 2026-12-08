/// Wait 2 Fumble preset scene — content matched to Base44 `/wait/:id`.
class Wait2Preset {
  const Wait2Preset({
    required this.id,
    required this.title,
    required this.category,
    required this.subtitle,
    required this.imageUrl,
    this.videoUrl,
    this.place,
    this.note,
  });

  final String id;
  final String title;
  final String category;
  final String subtitle;
  final String imageUrl;
  final String? videoUrl;
  final String? place;
  final String? note;
}

abstract final class Wait2Presets {
  Wait2Presets._();

  static const _media =
      'https://media.base44.com/images/public/6a789d07ec305ded14034c10';
  static const _files =
      'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10';

  static const List<Wait2Preset> all = [
    Wait2Preset(
      id: 'defiant-boxer',
      title: 'DEFIANT BOXER',
      category: 'ACTION',
      subtitle: 'Lights on, gloves up, one round left.',
      imageUrl: '$_media/b9ac945df_generated_image.png',
      videoUrl: '$_files/3a3205f9d_defiant-boxer.mp4',
      place: 'a smoky boxing ring',
      note: 'You take the hit, wipe your brow, and step back in.',
    ),
    Wait2Preset(
      id: 'puppy-attack',
      title: 'PUPPY ATTACK',
      category: 'COMEDY',
      subtitle: 'Buried alive in puppies.',
      imageUrl: '$_media/8a59b52bb_generated_image.png',
      place: 'a sunny park covered in puppies',
      note:
          'A whole litter of golden retrievers decided you were the best seat in the park.',
    ),
    Wait2Preset(
      id: 'lone-cowboy',
      title: 'THE LONE COWBOY',
      category: 'ADVENTURE',
      subtitle: 'Dust, spurs, and a long ride out.',
      imageUrl: '$_media/5385cb0df_generated_image.png',
      place: 'a dusty western town',
      note: 'You ride in at sundown with the whole street watching.',
    ),
    Wait2Preset(
      id: 'flamengo-dancer',
      title: 'FLAMENGO DANCER',
      category: 'CARNIVAL',
      subtitle: 'Feathers, drums, and a whole stadium on its feet.',
      imageUrl: '$_files/4038b7070_flamengo-carnival-dancer.png',
      place: 'a packed stadium carnival at night',
      note: 'You dance down the middle of the crowd while the drums go wild.',
    ),
  ];

  static Wait2Preset? byId(String id) {
    final key = id.trim().toLowerCase();
    for (final preset in all) {
      if (preset.id == key) return preset;
    }
    return null;
  }
}
