import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Firebase App Check — required for callable Cloud Functions when
/// `enforceAppCheck: true` is set on the backend.
///
/// Debug builds use the debug provider. Register the printed debug token in
/// Firebase Console → App Check → Manage debug tokens.
class AppCheckService {
  AppCheckService._();
  static final AppCheckService instance = AppCheckService._();

  /// Temporarily off so local/dev builds are not blocked by App Check.
  /// Re-enable before production and re-set `enforceAppCheck: true` on callables.
  static const bool enabled = false;

  Future<void> initialize() async {
    if (!enabled) {
      debugPrint('[AppCheck] skipped (not enabled for this environment)');
      return;
    }
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
      if (kDebugMode) {
        // Forces a token fetch so the native debug token is logged for Console registration.
        final token = await FirebaseAppCheck.instance.getToken(true);
        debugPrint(
          '[AppCheck] debug token ready '
          '(len=${token?.length ?? 0}). Also check native logs for the UUID to register.',
        );
      }
    } catch (e) {
      debugPrint('[AppCheck] init failed: $e');
    }
  }
}
