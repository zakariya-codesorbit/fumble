import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

/// Turns a preset's Storage path into a download URL.
///
/// The Storage path is the canonical reference: a preset added or re-uploaded
/// through the Firebase Console may have no stored URL, or a stale one. The
/// stored URL is only a fallback. Results are cached for the session, so each
/// asset costs one Storage lookup.
class PresetAssetResolver {
  PresetAssetResolver({FirebaseStorage? storage})
    : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;
  final _cache = <String, String>{};

  /// Drops cached URLs. Called on pull-to-refresh so an asset that was replaced
  /// in the Firebase Console (new download token) is picked up immediately.
  void clear() => _cache.clear();

  /// Returns '' when the asset is missing or unreadable; callers show the
  /// placeholder tile in that case.
  Future<String> resolve({String? storagePath, String? fallbackUrl}) async {
    final path = storagePath?.trim() ?? '';
    final fallback = fallbackUrl?.trim() ?? '';
    final usableFallback =
        fallback.startsWith('https://') || fallback.startsWith('http://')
        ? fallback
        : '';

    if (path.isEmpty) return usableFallback;

    final cached = _cache[path];
    if (cached != null) return cached;
    try {
      final url = await _storage.ref(path).getDownloadURL();
      _cache[path] = url;
      return url;
    } catch (e) {
      debugPrint('[PresetAssetResolver] could not resolve $path: $e');
      return usableFallback;
    }
  }
}
