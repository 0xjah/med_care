import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Med-Care design tokens, following Apple's Human Interface Guidelines:
/// system font (San Francisco on iOS, Roboto on Android), iOS system colours,
/// the HIG type scale, and one brand tint ("Med-Care green") for interactive elements.
class AppTheme {
  /// Brand tint. Light: 5.2:1 on white. Dark: used with black text.
  static const brand = Color(0xFF0A7D5E);
  static const brandDark = Color(0xFF34C796);

  static const rControl = 12.0;
  static const rCard = 14.0;

  static ThemeData light = _build(Brightness.light);
  static ThemeData dark = _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final isDark = b == Brightness.dark;
    final tint = isDark ? brandDark : brand;
    // iOS semantic colours.
    final background = isDark
        ? const Color(0xFF000000)
        : const Color(0xFFF2F2F7); // systemGroupedBackground
    final cell = isDark
        ? const Color(0xFF1C1C1E)
        : const Color(0xFFFFFFFF); // secondarySystemGroupedBackground
    final cell2 = isDark
        ? const Color(0xFF2C2C2E)
        : const Color(0xFFE5E5EA); // tertiary / systemGray5
    final label = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    final secondaryLabel = isDark
        ? const Color(0x99EBEBF5)
        : const Color(0x993C3C43);
    final tertiaryLabel = isDark
        ? const Color(0x4DEBEBF5)
        : const Color(0x4D3C3C43);
    final separator = isDark
        ? const Color(0x99545458)
        : const Color(0x4A3C3C43);
    final red = isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);

    final cs = ColorScheme(
      brightness: b,
      primary: tint,
      onPrimary: isDark ? Colors.black : Colors.white,
      primaryContainer: tint.withValues(alpha: isDark ? 0.22 : 0.12),
      onPrimaryContainer: tint,
      secondary: label,
      onSecondary: isDark ? Colors.black : Colors.white,
      tertiary: isDark
          ? const Color(0xFF0D5A45)
          : brand, // the appointment pass
      onTertiary: Colors.white,
      error: red,
      onError: Colors.white,
      surface: cell,
      onSurface: label,
      onSurfaceVariant: secondaryLabel,
      outline: tertiaryLabel,
      outlineVariant: separator,
      surfaceContainerHighest: cell2,
      surfaceContainerLow: background,
    );

    // HIG text styles (pt): Large Title 34, Title 1 28, Title 2 22, Title 3 20,
    // Headline 17 semibold, Body 17, Subheadline 15, Footnote 13, Caption 12.
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      platform: TargetPlatform.iOS,
    );
    TextStyle? s(
      TextStyle? t,
      double size,
      FontWeight w,
      double tracking, [
      Color? c,
    ]) => t?.copyWith(
      fontSize: size,
      fontWeight: w,
      letterSpacing: tracking,
      height: 1.25,
      color: c ?? label,
    );
    final tt = base.textTheme;
    final text = tt.copyWith(
      displaySmall: s(tt.displaySmall, 34, FontWeight.w700, 0.37),
      headlineMedium: s(tt.headlineMedium, 28, FontWeight.w700, 0.36),
      headlineSmall: s(tt.headlineSmall, 22, FontWeight.w700, 0.35),
      titleLarge: s(tt.titleLarge, 20, FontWeight.w600, 0.38),
      titleMedium: s(tt.titleMedium, 17, FontWeight.w600, -0.41),
      titleSmall: s(tt.titleSmall, 15, FontWeight.w600, -0.24),
      bodyLarge: s(tt.bodyLarge, 17, FontWeight.w400, -0.41),
      bodyMedium: s(tt.bodyMedium, 15, FontWeight.w400, -0.24),
      bodySmall: s(tt.bodySmall, 13, FontWeight.w400, -0.08, secondaryLabel),
      labelLarge: s(tt.labelLarge, 17, FontWeight.w600, -0.41),
      labelMedium: s(tt.labelMedium, 12, FontWeight.w400, 0),
      labelSmall: s(tt.labelSmall, 11, FontWeight.w400, 0.07),
    );
    final control = BorderRadius.circular(rControl);

    return base.copyWith(
      scaffoldBackgroundColor: background,
      canvasColor: background,
      textTheme: text,
      splashFactory:
          NoSplash.splashFactory, // iOS dims on press instead of rippling
      highlightColor: label.withValues(alpha: 0.06),
      dividerColor: separator,
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: b,
        primaryColor: tint,
        scaffoldBackgroundColor: background,
        barBackgroundColor: background.withValues(alpha: 0.86),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: tint,
        titleTextStyle: text.titleMedium,
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) =>
            const Icon(CupertinoIcons.chevron_back, size: 26),
        drawerButtonIconBuilder: (_) =>
            const Icon(CupertinoIcons.line_horizontal_3, size: 24),
      ),
      iconTheme: IconThemeData(color: tint, size: 22),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cell,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        hintStyle: TextStyle(
          color: tertiaryLabel,
          fontSize: 17,
          letterSpacing: -0.41,
        ),
        prefixIconColor: secondaryLabel,
        suffixIconColor: secondaryLabel,
        errorStyle: TextStyle(color: red, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: control,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: control,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: control,
          borderSide: BorderSide(color: tint, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: control,
          borderSide: BorderSide(color: red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: control,
          borderSide: BorderSide(color: red, width: 1.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tint,
          minimumSize: const Size(44, 44),
          textStyle: text.bodyLarge,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cell,
        selectedColor: tint,
        side: BorderSide.none,
        showCheckmark: false,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        labelStyle: text.bodyMedium,
        secondaryLabelStyle: TextStyle(
          fontSize: 15,
          letterSpacing: -0.24,
          fontWeight: FontWeight.w600,
          color: cs.onPrimary,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: separator,
        thickness: 0.5,
        space: 0.5,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? const Color(0xFF2C2C2E)
            : const Color(0xF21C1C1E),
        contentTextStyle: const TextStyle(
          fontSize: 15,
          letterSpacing: -0.24,
          color: Colors.white,
        ),
        actionTextColor: brandDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(rCard),
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(iconColor: tint, textColor: label),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: tint),
    );
  }
}
