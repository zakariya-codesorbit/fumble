import 'package:cloud_firestore/cloud_firestore.dart';

/// Fumble Playground adventure — loaded from Firestore `playground_presets`.
class PlaygroundAdventure {
  const PlaygroundAdventure({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    this.videoUrl,
    this.thumbnailUrl,
    this.place,
    this.note,
    this.mediaType = 'image',
    this.imageStoragePath,
    this.thumbnailStoragePath,
    this.sortOrder = 0,
    this.isActive = true,
  });

  final String id;
  final String title;
  final String description;
  final String imageUrl;
  final String? videoUrl;
  final String? thumbnailUrl;
  final String? place;
  final String? note;
  final String mediaType;
  final String? imageStoragePath;
  final String? thumbnailStoragePath;
  final int sortOrder;
  final bool isActive;

  /// Same adventure with asset URLs resolved from Storage.
  PlaygroundAdventure withResolvedUrls({
    required String imageUrl,
    required String thumbnailUrl,
  }) {
    return PlaygroundAdventure(
      id: id,
      title: title,
      description: description,
      imageUrl: imageUrl,
      videoUrl: videoUrl,
      thumbnailUrl: thumbnailUrl,
      place: place,
      note: note,
      mediaType: mediaType,
      imageStoragePath: imageStoragePath,
      thumbnailStoragePath: thumbnailStoragePath,
      sortOrder: sortOrder,
      isActive: isActive,
    );
  }

  String get displayImageUrl {
    final thumb = thumbnailUrl?.trim() ?? '';
    if (thumb.isNotEmpty) return thumb;
    return imageUrl;
  }

  factory PlaygroundAdventure.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return PlaygroundAdventure.fromMap(doc.id, data);
  }

  /// [id] is the Firestore document id. It is what the generation function
  /// resolves, so it wins over the human-readable `presetId` field.
  factory PlaygroundAdventure.fromMap(String id, Map<String, dynamic> data) {
    final description = (data['description'] as String?)?.trim() ?? '';
    final note = (data['note'] as String?)?.trim();
    return PlaygroundAdventure(
      id: id.trim(),
      title: (data['title'] as String?)?.trim() ?? '',
      description: description,
      imageUrl: (data['imageUrl'] as String?)?.trim() ?? '',
      videoUrl: (data['videoUrl'] as String?)?.trim(),
      thumbnailUrl: (data['thumbnailUrl'] as String?)?.trim(),
      place: (data['place'] as String?)?.trim(),
      note: (note != null && note.isNotEmpty) ? note : description,
      mediaType: 'image',
      imageStoragePath: (data['imageStoragePath'] as String?)?.trim(),
      thumbnailStoragePath: (data['thumbnailStoragePath'] as String?)?.trim(),
      sortOrder: (data['sortOrder'] as num?)?.toInt() ?? 0,
      isActive: data['isActive'] == true,
    );
  }
}
