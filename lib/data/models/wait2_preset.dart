import 'package:cloud_firestore/cloud_firestore.dart';

/// Wait 2 Fumble preset scene — loaded from Firestore `wait2_presets`.
class Wait2Preset {
  const Wait2Preset({
    required this.id,
    required this.title,
    required this.category,
    required this.subtitle,
    required this.imageUrl,
    this.videoUrl,
    this.thumbnailUrl,
    this.place,
    this.note,
    this.mediaType = 'image',
    this.imageStoragePath,
    this.videoStoragePath,
    this.thumbnailStoragePath,
    this.sortOrder = 0,
    this.isActive = true,
  });

  final String id;
  final String title;
  final String category;
  final String subtitle;
  final String imageUrl;
  final String? videoUrl;
  final String? thumbnailUrl;
  final String? place;
  final String? note;
  final String mediaType;
  final String? imageStoragePath;
  final String? videoStoragePath;
  final String? thumbnailStoragePath;
  final int sortOrder;
  final bool isActive;

  bool get isImagePreset => mediaType != 'video';
  bool get isVideoPreset => mediaType == 'video';

  /// Same preset with asset URLs resolved from Storage.
  Wait2Preset withResolvedUrls({
    required String imageUrl,
    required String thumbnailUrl,
    String? videoUrl,
  }) {
    return Wait2Preset(
      id: id,
      title: title,
      category: category,
      subtitle: subtitle,
      imageUrl: imageUrl,
      videoUrl: videoUrl ?? this.videoUrl,
      thumbnailUrl: thumbnailUrl,
      place: place,
      note: note,
      mediaType: mediaType,
      imageStoragePath: imageStoragePath,
      videoStoragePath: videoStoragePath,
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

  factory Wait2Preset.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return Wait2Preset.fromMap(doc.id, data);
  }

  /// [id] is the Firestore document id. It is what the generation function
  /// resolves, so it wins over the human-readable `presetId` field.
  factory Wait2Preset.fromMap(String id, Map<String, dynamic> data) {
    return Wait2Preset(
      id: id.trim(),
      title: (data['title'] as String?)?.trim() ?? '',
      category: (data['category'] as String?)?.trim() ?? '',
      subtitle: (data['subtitle'] as String?)?.trim() ?? '',
      imageUrl: (data['imageUrl'] as String?)?.trim() ?? '',
      videoUrl: (data['videoUrl'] as String?)?.trim(),
      thumbnailUrl: (data['thumbnailUrl'] as String?)?.trim(),
      place: (data['place'] as String?)?.trim(),
      note: (data['note'] as String?)?.trim(),
      mediaType:
          ((data['mediaType'] as String?)?.trim().toLowerCase() == 'video')
          ? 'video'
          : 'image',
      imageStoragePath: (data['imageStoragePath'] as String?)?.trim(),
      videoStoragePath: (data['videoStoragePath'] as String?)?.trim(),
      thumbnailStoragePath: (data['thumbnailStoragePath'] as String?)?.trim(),
      sortOrder: (data['sortOrder'] as num?)?.toInt() ?? 0,
      isActive: data['isActive'] == true,
    );
  }
}
