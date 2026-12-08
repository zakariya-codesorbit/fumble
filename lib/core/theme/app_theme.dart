import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/style.dart';

abstract final class AppTheme {
  AppTheme._();

  /// Full warm ColorScheme so Material 3 surface containers stay on-brand
  /// (defaults are blue-grey and fight the Base44 gold/black look).
  static const ColorScheme _scheme = ColorScheme.dark(
    brightness: Brightness.dark,
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.surfaceAccent,
    onPrimaryContainer: AppColors.brandScript,
    secondary: AppColors.surfaceElevated,
    onSecondary: AppColors.textPrimary,
    secondaryContainer: AppColors.surfaceLow,
    onSecondaryContainer: AppColors.textPrimary,
    tertiary: AppColors.primaryMuted,
    onTertiary: AppColors.onPrimary,
    tertiaryContainer: AppColors.surfaceAccent,
    onTertiaryContainer: AppColors.brandScript,
    error: AppColors.error,
    onError: AppColors.textPrimary,
    errorContainer: AppColors.surfaceAccent,
    onErrorContainer: AppColors.textPrimary,
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    onSurfaceVariant: AppColors.textSecondary,
    outline: AppColors.border,
    outlineVariant: AppColors.navDivider,
    shadow: AppColors.background,
    scrim: AppColors.background,
    inverseSurface: AppColors.textPrimary,
    onInverseSurface: AppColors.background,
    inversePrimary: AppColors.primaryMuted,
    surfaceTint: AppColors.clear,
    surfaceContainerLowest: AppColors.background,
    surfaceContainerLow: AppColors.surfaceLow,
    surfaceContainer: AppColors.surface,
    surfaceContainerHigh: AppColors.surfaceElevated,
    surfaceContainerHighest: AppColors.surfaceAccent,
  );

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: AppStyle.fontFamily,
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.background,
    primaryColor: AppColors.primary,
    colorScheme: _scheme,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: AppColors.clear,
      shadowColor: AppColors.clear,
      centerTitle: true,
      systemOverlayStyle: AppColors.statusBar,
      titleTextStyle: AppStyle.appbarTextStyle,
    ),
    dividerColor: AppColors.border,
    splashColor: AppColors.primary.withValues(alpha: 0.08),
    highlightColor: AppColors.clear,
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.surfaceElevated,
      surfaceTintColor: AppColors.clear,
      elevation: 0,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surfaceElevated,
      surfaceTintColor: AppColors.clear,
      elevation: 0,
      modalElevation: 0,
    ),
    cardTheme: const CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: AppColors.clear,
      elevation: 0,
      shadowColor: AppColors.clear,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: AppColors.navBar,
      indicatorColor: AppColors.surfaceAccent,
      surfaceTintColor: AppColors.clear,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.inputFill,
      hintStyle: TextStyle(
        fontSize: 14,
        fontWeight: AppStyle.w400,
        color: AppColors.textSecondary,
        fontFamily: AppStyle.fontFamily,
        fontFamilyFallback: AppStyle.fontFamilyFallback,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppStyle.radiusMd),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppStyle.radiusMd),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppStyle.radiusMd),
        borderSide: const BorderSide(color: AppColors.primary),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppStyle.radiusMd),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppStyle.radiusMd),
        borderSide: const BorderSide(color: AppColors.error),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}
