/// Fumble Playground adventure — content matched to Base44.
class PlaygroundAdventure {
  const PlaygroundAdventure({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    this.videoUrl,
  });

  final String id;
  final String title;
  final String description;
  final String imageUrl;
  final String? videoUrl;
}

abstract final class PlaygroundAdventures {
  PlaygroundAdventures._();

  static const _media =
      'https://media.base44.com/images/public/6a789d07ec305ded14034c10';
  static const _files =
      'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10';

  static const List<PlaygroundAdventure> all = [
    PlaygroundAdventure(
      id: 'moon_landing',
      title: 'MOON LANDING',
      description: 'One giant leap for the two of you.',
      imageUrl: '$_media/5f1484104_generated_image.png',
      videoUrl: '$_files/cb5f2fbcc_moon-landing.mp4',
    ),
    PlaygroundAdventure(
      id: 'rollercoaster',
      title: 'ROLLERCOASTER',
      description: 'You two take the ride of your lives.',
      imageUrl: '$_media/c54bd8fb3_generated_image.png',
      videoUrl: '$_files/ec8d8d390_fumble-adventure.mp4',
    ),
    PlaygroundAdventure(
      id: 'bank_robbery',
      title: 'BANK ROBBERY',
      description:
          'You and your partner pull off a daring heist and make your getaway.',
      imageUrl: '$_media/9abda915e_generated_image.png',
      videoUrl: '$_files/2948aa16efbe363e0676810cedc6780f_bank-robbery.mp4',
    ),
    PlaygroundAdventure(
      id: 'skydiving',
      title: 'SKYDIVING',
      description: 'Jump out of a plane together.',
      imageUrl: '$_media/185ed8143_generated_image.png',
      videoUrl: '$_files/f3afd3bf0798ea8db2987a9e4798b4ec_skydiving.mp4',
    ),
    PlaygroundAdventure(
      id: 'dinosaur_attack',
      title: 'DINOSAUR ATTACK',
      description: "You're running for your lives!",
      imageUrl: '$_media/6024428b8945baf319e985064da0c054_generated_image.png',
      videoUrl: '$_files/fcd8a03228fe2ba623f4c204dbc94396_dinosaur-attack.mp4',
    ),
    PlaygroundAdventure(
      id: 'emotional_movie',
      title: 'EMOTIONAL MOVIE',
      description: 'One tearjerker, two boxes of tissues.',
      imageUrl: '$_files/f0673c2eafc3e00457ea3a01e0577178_emotional-movie.png',
      videoUrl: '$_files/ec8d8d390_fumble-adventure.mp4',
    ),
    PlaygroundAdventure(
      id: 'disco_fever',
      title: 'DISCO FEVER',
      description: 'You two own the dance floor.',
      imageUrl: '$_files/8562ce4302ca4ed4c37b6538c1148080_disco-fever.png',
      videoUrl: '$_files/ec8d8d390_fumble-adventure.mp4',
    ),
    PlaygroundAdventure(
      id: 'big_wave',
      title: 'BIG WAVE',
      description: 'You take on a monster wave together.',
      imageUrl: '$_media/ad9d10e74_generated_image.png',
      videoUrl: '$_files/ec8d8d390_fumble-adventure.mp4',
    ),
  ];

  static PlaygroundAdventure? byId(String id) {
    for (final adventure in all) {
      if (adventure.id == id) return adventure;
    }
    return null;
  }
}
