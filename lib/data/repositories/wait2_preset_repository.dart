import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:fumble/data/models/preset_page.dart';
import 'package:fumble/data/models/wait2_preset.dart';
import 'package:fumble/services/storage/preset_asset_resolver.dart';

/// Reads the Firebase-managed Wait 2 preset catalog (`wait2_presets`).
///
/// Only `isActive == true` documents are readable (see firestore.rules), listed
/// by `sortOrder` with cursor pagination.
class Wait2PresetRepository {
  Wait2PresetRepository({
    FirebaseFirestore? firestore,
    PresetAssetResolver? assets,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _assets = assets ?? PresetAssetResolver();

  final FirebaseFirestore _db;
  final PresetAssetResolver _assets;

  static const int pageSize = 12;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('wait2_presets');

  Future<PresetPage<Wait2Preset>> fetchActivePage({
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    int limit = pageSize,
  }) async {
    Query<Map<String, dynamic>> query = _col
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .limit(limit);

    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final snap = await query.get();
    final items = await Future.wait(
      snap.docs.map((doc) => _withAssets(Wait2Preset.fromDoc(doc))),
    );
    return PresetPage(
      items: items,
      lastDoc: snap.docs.isEmpty ? null : snap.docs.last,
      hasMore: snap.docs.length >= limit,
    );
  }

  /// Null when the preset is deleted, deactivated, or unreadable. Security
  /// rules only expose active presets, so a deactivated or missing preset
  /// surfaces as `permission-denied`; that is "unavailable", not an error.
  Future<Wait2Preset?> getById(String id, {bool activeOnly = true}) async {
    final key = id.trim();
    if (key.isEmpty || key.contains('/')) return null;
    try {
      final snap = await _col.doc(key).get();
      if (!snap.exists) return null;
      final preset = Wait2Preset.fromDoc(snap);
      if (activeOnly && !preset.isActive) return null;
      return await _withAssets(preset);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  Future<Wait2Preset> _withAssets(Wait2Preset preset) async {
    // Sequential so a thumbnail that reuses the image path hits the cache.
    final imageUrl = await _assets.resolve(
      storagePath: preset.imageStoragePath,
      fallbackUrl: preset.imageUrl,
    );
    final thumbnailUrl = await _assets.resolve(
      storagePath: preset.thumbnailStoragePath,
      fallbackUrl: preset.thumbnailUrl,
    );
    final videoUrl = preset.isVideoPreset
        ? await _assets.resolve(
            storagePath: preset.videoStoragePath,
            fallbackUrl: preset.videoUrl,
          )
        : null;
    return preset.withResolvedUrls(
      imageUrl: imageUrl,
      thumbnailUrl: thumbnailUrl,
      videoUrl: videoUrl,
    );
  }
}
