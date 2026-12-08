import 'package:flutter/services.dart';

/// fumble design tokens — dark theme only.
///
/// Matched to live Base44 (`fumble-scan-go.base44.app`) CSS variables / samples.
/// Use semantic names in UI: `textPrimary`, `surface`, `primary`, …
abstract final class AppColors {
  AppColors._();

  // ── Surfaces ──────────────────────────────────────────────────────
  static const Color clear = Color(0x00000000);

  /// Page / scaffold background (`--background` → #000000).
  static const Color background = Color(0xFF000000);

  /// Bottom nav + app chrome.
  static const Color navBar = Color(0xFF000000);

  /// Card fill (`--card` → #171512).
  static const Color surface = Color(0xFF171512);

  /// Raised sheets / dialogs / muted blocks (`--muted` / `--secondary` → #22201B).
  static const Color surfaceElevated = Color(0xFF22201B);

  /// Popovers / low containers (`--popover` → #11100D).
  static const Color surfaceLow = Color(0xFF11100D);

  /// Accent surface (`--accent` → #2B261D).
  static const Color surfaceAccent = Color(0xFF2B261D);

  /// Inset fields — pure black against warm cards.
  static const Color inputFill = Color(0xFF000000);

  /// Warm bronze border (`--border` / `--input` → #3B3321).
  static const Color border = Color(0xFF3B3321);

  /// Bottom-nav top hairline.
  static const Color navDivider = Color(0xFF2A2A2A);

  // ── Brand / accent ────────────────────────────────────────────────
  /// Primary brand gold (`--primary` → #C59534 / live rgb(197,148,53)).
  static const Color primary = Color(0xFFC59435);

  /// Brighter gold for outlines / secondary accents (`#D9A52A`).
  static const Color primaryMuted = Color(0xFFD9A52A);

  /// Soft highlight gold used in Base44 accents (`#E3B85A`).
  static const Color primarySoft = Color(0xFFE3B85A);

  /// Ink on primary fills (`--primary-foreground` → #14110B).
  static const Color onPrimary = Color(0xFF14110B);

  /// Soft gold script / brand flourish (`#FBE0A0`).
  static const Color brandScript = Color(0xFFFBE0A0);

  // ── Text ─────────────────────────────────────────────────────────
  /// Cream foreground (`--foreground` / `--card-foreground` → #F4F2EB).
  static const Color textPrimary = Color(0xFFF4F2EB);

  /// Muted body copy (`--muted-foreground` → #A19987).
  static const Color textSecondary = Color(0xFFA19987);

  /// Warm tertiary (slightly dimmer muted).
  static const Color textTertiary = Color(0xFF8F8479);

  /// Disabled / inactive grey (live Base44 inactive nav → #808080).
  static const Color textDisabled = Color(0xFF808080);

  /// Cream numerals on the AI coins badge.
  static const Color textOnCoin = Color(0xFFFBE0A0);

  // ── Status ────────────────────────────────────────────────────────
  /// Destructive (`--destructive` → #BA2C2C).
  static const Color error = Color(0xFFBA2C2C);
  static const Color success = Color(0xFF3DDC97);
  static const Color onError = textPrimary;

  // ── Feature-specific ──────────────────────────────────────────────
  static const Color whatsApp = Color(0xFF25D366);
  static const Color whatsAppMuted = Color(0xFF1E9E4F);
  static const Color qrBackground = Color(0xFF000000);
  static const Color qrGround = primary;
  static const Color qrModule = background;

  static const SystemUiOverlayStyle statusBar = SystemUiOverlayStyle(
    statusBarColor: background,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: navBar,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarDividerColor: navBar,
  );

  static const SystemUiOverlayStyle statusBarDark = statusBar;

  static const SystemUiOverlayStyle statusBarTransparent = SystemUiOverlayStyle(
    statusBarColor: clear,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: navBar,
    systemNavigationBarIconBrightness: Brightness.light,
  );
}
