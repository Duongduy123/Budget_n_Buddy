import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// Budget&Buddy Typography System calibrated to `VISUAL_COMPOSITION_GUIDELINES.md`.
///
/// - Georgia / Times-style serif reserved strictly for the `Budget&Buddy` wordmark.
/// - Platform system sans (`-apple-system, BlinkMacSystemFont, SF Pro Text, Segoe UI, Roboto`)
///   for all UI headings, controls, body copy, metadata, and tabular financial numerals.
class BbTypography {
  BbTypography._();

  static const String wordmarkFamily = 'Georgia';
  static const List<String> wordmarkFallback = [
    'Times New Roman',
    'CormorantGaramond',
    'serif',
  ];

  static const List<String> uiFallback = [
    'SF Pro Text',
    'Segoe UI',
    'Roboto',
    // Bundled (assets/fonts/Inter-Variable.ttf) and covers Vietnamese: on Flutter Web
    // system fonts are not reachable and Roboto/Noto are fetched at runtime, so without a
    // bundled fallback Vietnamese text breaks when those downloads are slow or offline.
    'Inter',
    'Helvetica Neue',
    'Arial',
    'sans-serif',
  ];

  static const List<FontFeature> financialFeatures = [
    FontFeature.liningFigures(),
    FontFeature.tabularFigures(),
  ];

  static TextStyle brand({
    double size = 19.5,
    Color color = BbColors.brand,
    bool italic = false,
  }) => TextStyle(
    fontFamily: wordmarkFamily,
    fontFamilyFallback: wordmarkFallback,
    fontSize: size,
    fontWeight: FontWeight.w700,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    color: color,
    height: 1.15,
    letterSpacing: -0.35,
  );

  static TextStyle pageDisplay({
    double size = 26,
    Color color = BbColors.ink,
    bool italic = false,
    FontWeight weight = FontWeight.w700,
  }) => TextStyle(
    fontFamilyFallback: uiFallback,
    fontSize: size,
    fontWeight: weight,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    color: color,
    height: 1.18,
    letterSpacing: -0.65,
  );

  static TextStyle sectionTitle({
    double size = 20,
    Color color = BbColors.ink,
    FontWeight weight = FontWeight.w700,
  }) => TextStyle(
    fontFamilyFallback: uiFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.2,
    letterSpacing: -0.35,
  );

  static TextStyle eventTitle({
    double size = 22,
    Color color = BbColors.ink,
    FontWeight weight = FontWeight.w700,
  }) => TextStyle(
    fontFamilyFallback: uiFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.15,
    letterSpacing: -0.3,
  );

  /// Primary focal financial amount with strict tabular lining numerals.
  static TextStyle heroAmount({
    double size = 30,
    Color color = BbColors.brand,
    FontWeight weight = FontWeight.w700,
  }) => TextStyle(
    fontFamilyFallback: uiFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.12,
    letterSpacing: -0.9,
    fontFeatures: financialFeatures,
  );

  /// Secondary metric financial amount with tabular numerals.
  static TextStyle secondaryAmount({
    double size = 17.5,
    Color color = BbColors.ink,
    FontWeight weight = FontWeight.w600,
  }) => TextStyle(
    fontFamilyFallback: uiFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.2,
    fontFeatures: financialFeatures,
  );

  static TextStyle navLabel({
    double size = 11.5,
    Color color = BbColors.white,
    FontWeight weight = FontWeight.w500,
  }) => TextStyle(
    fontFamilyFallback: uiFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.15,
  );

  static TextStyle body({
    double size = 14,
    Color color = BbColors.ink,
    FontWeight weight = FontWeight.w400,
    double height = 1.45,
  }) => TextStyle(
    fontFamilyFallback: uiFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
  );

  static TextStyle label({
    double size = 13.5,
    Color color = BbColors.ink,
    FontWeight weight = FontWeight.w600,
  }) => TextStyle(
    fontFamilyFallback: uiFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.25,
  );

  static TextStyle metadata({
    double size = 12,
    Color color = BbColors.muted,
    FontWeight weight = FontWeight.w500,
  }) => TextStyle(
    fontFamilyFallback: uiFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.35,
  );

  static TextStyle subtitle({double size = 13, Color color = BbColors.muted}) =>
      TextStyle(
        fontFamilyFallback: uiFallback,
        fontSize: size,
        fontWeight: FontWeight.w400,
        color: color,
        height: 1.45,
      );

  /// Tabular lining numerals for transaction rows, percentages, and forms.
  static TextStyle uiAmount({
    double size = 13.5,
    Color color = BbColors.ink,
    FontWeight weight = FontWeight.w600,
  }) => TextStyle(
    fontFamilyFallback: uiFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.25,
    fontFeatures: financialFeatures,
  );
}
