import 'package:flutter/material.dart';

import '../design/app_typography.dart';
import '../design/design_tokens.dart';

class AppTheme {
  AppTheme._();

  static TextTheme _buildTextTheme(Color primary, Color secondary) {
    return TextTheme(
      displayLarge: BbTypography.pageDisplay(size: 32, color: primary),
      displayMedium: BbTypography.pageDisplay(size: 26, color: primary),
      headlineMedium: BbTypography.sectionTitle(size: 20, color: primary),
      titleLarge: BbTypography.sectionTitle(size: 18, color: primary),
      titleMedium: BbTypography.label(size: 15, color: primary),
      bodyLarge: BbTypography.body(size: 14.5, color: primary),
      bodyMedium: BbTypography.body(size: 14, color: primary),
      bodySmall: BbTypography.metadata(size: 12, color: secondary),
      labelLarge: BbTypography.label(size: 13.5, color: primary),
    );
  }

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: BbColors.brand,
      brightness: Brightness.light,
      surface: BbColors.popupBg,
      primary: BbColors.emeraldActive,
      onPrimary: BbColors.white,
      secondary: BbColors.incomeAccent,
      onSecondary: BbColors.ink,
      tertiary: BbColors.expenseAccent,
      error: BbColors.negative,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: BbColors.canvasMid,
      focusColor: BbColors.focusRing.withValues(alpha: 0.16),
      textTheme: _buildTextTheme(BbColors.ink, BbColors.muted),
      appBarTheme: AppBarTheme(
        backgroundColor: BbColors.canvasTop,
        foregroundColor: BbColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: BbTypography.sectionTitle(size: 20),
        iconTheme: const IconThemeData(color: BbColors.inkControl, size: 22),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: BbColors.popupBg,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BbRadii.popup),
          side: const BorderSide(color: BbColors.popupBorder),
        ),
        textStyle: BbTypography.body(size: 13.5, color: BbColors.ink),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: BbColors.popupBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BbRadii.popup),
          side: const BorderSide(color: BbColors.popupBorder),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: BbColors.popupBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      cardTheme: CardThemeData(
        color: BbColors.glassUiStrong,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BbRadii.card),
          side: const BorderSide(color: BbColors.glassBorder),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: BbColors.glassSearch,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        labelStyle: BbTypography.metadata(size: 13, color: BbColors.muted),
        hintStyle: BbTypography.body(size: 13.5, color: BbColors.placeholder),
        prefixIconColor: BbColors.muted,
        suffixIconColor: BbColors.emeraldActive,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BbRadii.input),
          borderSide: const BorderSide(color: BbColors.glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BbRadii.input),
          borderSide: const BorderSide(color: BbColors.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BbRadii.input),
          borderSide: const BorderSide(color: BbColors.focusRing, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BbRadii.input),
          borderSide: const BorderSide(color: BbColors.negative, width: 1.3),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BbRadii.input),
          borderSide: const BorderSide(color: BbColors.negative, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: BbColors.emeraldActive,
          foregroundColor: BbColors.white,
          elevation: 0,
          minimumSize: const Size(48, 46),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BbRadii.pill),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: BbColors.emeraldActive,
          foregroundColor: BbColors.white,
          minimumSize: const Size(48, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BbRadii.pill),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: BbColors.inkControl,
          backgroundColor: BbColors.glassUi,
          minimumSize: const Size(44, 40),
          side: const BorderSide(color: BbColors.glassBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BbRadii.pill),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: BbColors.emeraldActive,
          minimumSize: const Size(44, 40),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: BbColors.divider,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: BbColors.brand,
        contentTextStyle: BbTypography.body(size: 13.5, color: BbColors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: BbColors.incomeAccent,
      brightness: Brightness.dark,
      surface: BbColors.darkSurface,
      primary: BbColors.incomeAccent,
      onPrimary: BbColors.forestDeep,
      secondary: BbColors.emeraldActive,
      onSecondary: BbColors.white,
      error: const Color(0xFFE08B79),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: BbColors.darkCanvas,
      textTheme: _buildTextTheme(BbColors.darkInk, BbColors.darkMuted),
      appBarTheme: AppBarTheme(
        backgroundColor: BbColors.darkCanvas,
        foregroundColor: BbColors.darkInk,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: BbTypography.sectionTitle(
          size: 20,
          color: BbColors.darkInk,
        ),
      ),
      cardTheme: CardThemeData(
        color: BbColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BbRadii.card),
          side: const BorderSide(color: BbColors.darkBorder),
        ),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: BbColors.incomeAccent,
          foregroundColor: BbColors.forestDeep,
          elevation: 0,
          minimumSize: const Size(48, 46),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BbRadii.pill),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: BbColors.incomeAccent,
          foregroundColor: BbColors.forestDeep,
          minimumSize: const Size(48, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BbRadii.pill),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: BbColors.incomeAccent,
          backgroundColor: BbColors.darkSurface,
          minimumSize: const Size(44, 40),
          side: const BorderSide(color: BbColors.darkBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BbRadii.pill),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: BbColors.incomeAccent,
          minimumSize: const Size(44, 40),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: BbColors.darkSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BbRadii.input),
          borderSide: const BorderSide(color: BbColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BbRadii.input),
          borderSide: const BorderSide(color: BbColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BbRadii.input),
          borderSide: const BorderSide(
            color: BbColors.incomeAccent,
            width: 1.5,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: BbColors.darkBorder,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: BbColors.darkSurface,
        contentTextStyle: BbTypography.body(
          size: 13.5,
          color: BbColors.darkInk,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
