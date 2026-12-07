import 'app_urls.dart';

/// Branding and app-wide configuration for Fumble.
abstract final class AppConfig {
  static const String displayName = 'Fumble';
  static const String brandUpper = 'FUMBLE';

  /// App Version 1 (not published / not live). Keep in sync with pubspec
  /// (`version: name+build`). `scripts/bump_build.sh` updates both.
  static const String appVersionName = '1.0.0';
  static const int appBuildNumber = 3;

  static const String androidApplicationId = 'com.olivermann.fumble';
  static const String iosBundleId = 'com.olivermann.fumble';

  static const String supportEmail = AppUrls.supportEmail;
  static const String privacyPolicyUrl = AppUrls.privacyPolicyUrl;
  static const String termsOfServiceUrl = AppUrls.termsOfServiceUrl;

  static const String databaseFileName = 'fumble.db';
  /// Local SQLite schema. Fresh start at v1 (app not published yet).
  /// Bump when adding connection columns / migrations.
  static const int databaseSchemaVersion = 1;

  /// Prefix for encrypted QR wire format: `fumble:1.<ciphertext>`.
  static const String qrPrefix = 'fumble:';

  /// 32-byte AES key shared by every Fumble build. Generic scanners only
  /// see ciphertext; only this app decrypts the contact payload.
  static const String qrSecret = 'FumbleQrAesKey2026Secret!!32byte';

  static const int maxProfilePhotoBytes = 5 * 1024 * 1024;
  static const int profilePhotoQuality = 80;
  static const int profilePhotoMaxWidth = 1024;

  static const Duration splashMinDuration = Duration(milliseconds: 1200);
  static const Duration sessionExpiry = Duration(minutes: 10);
}
