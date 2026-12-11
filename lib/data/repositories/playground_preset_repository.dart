import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:fumble/data/models/playground_adventure.dart';
import 'package:fumble/data/models/preset_page.dart';
import 'package:fumble/services/storage/preset_asset_resolver.dart';

/// Reads the Firebase-managed Playground catalog (`playground_presets`).
///
/// Only `isActive == true` documents are readable (see firestore.rules), listed
/// by `sortOrder` with cursor pagination.
class PlaygroundPresetRepository {
  PlaygroundPresetRepository({
    FirebaseFirestore? firestore,
    PresetAssetResolver? assets,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _assets = assets ?? PresetAssetResolver();

  final FirebaseFirestore _db;
  final PresetAssetResolver _assets;

  static const int pageSize = 12;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('playground_presets');

  Future<PresetPage<PlaygroundAdventure>> fetchActivePage({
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
      snap.docs.map((doc) => _withAssets(PlaygroundAdventure.fromDoc(doc))),
    );
    return PresetPage(
      items: items,
      lastDoc: snap.docs.isEmpty ? null : snap.docs.last,
      hasMore: snap.docs.length >= limit,
    );
  }

  /// Null when the adventure is deleted, deactivated, or unreadable. Security
  /// rules only expose active presets, so a deactivated or missing adventure
  /// surfaces as `permission-denied`; that is "unavailable", not an error.
  Future<PlaygroundAdventure?> getById(
    String id, {
    bool activeOnly = true,
  }) async {
    final key = id.trim();
    if (key.isEmpty || key.contains('/')) return null;
    try {
      final snap = await _col.doc(key).get();
      if (!snap.exists) return null;
      final adventure = PlaygroundAdventure.fromDoc(snap);
      if (activeOnly && !adventure.isActive) return null;
      return await _withAssets(adventure);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  Future<PlaygroundAdventure> _withAssets(PlaygroundAdventure adventure) async {
    // Sequential so a thumbnail that reuses the image path hits the cache.
    final imageUrl = await _assets.resolve(
      storagePath: adventure.imageStoragePath,
      fallbackUrl: adventure.imageUrl,
    );
    final thumbnailUrl = await _assets.resolve(
      storagePath: adventure.thumbnailStoragePath,
      fallbackUrl: adventure.thumbnailUrl,
    );
    return adventure.withResolvedUrls(
      imageUrl: imageUrl,
      thumbnailUrl: thumbnailUrl,
    );
  }
}
