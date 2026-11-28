import 'package:flutter/material.dart';

import '../design/app_typography.dart';
import '../design/design_tokens.dart';

class AppTextStyles {
  AppTextStyles._();

  static TextStyle get h1 => BbTypography.pageDisplay(size: 32);
  static TextStyle get h2 => BbTypography.sectionTitle(size: 24);
  static TextStyle get h3 => BbTypography.sectionTitle(size: 20);
  static TextStyle get h4 => BbTypography.label(size: 16);

  static TextStyle get body1 => BbTypography.body(size: 15);
  static TextStyle get body2 =>
      BbTypography.body(size: 13, color: BbColors.muted);
  static TextStyle get caption => BbTypography.metadata(size: 12);

  static TextStyle get button => BbTypography.label(
    size: 15,
    color: BbColors.white,
    weight: FontWeight.w600,
  );

  static TextStyle get amount => BbTypography.secondaryAmount(size: 24);
  static TextStyle get amountSmall => BbTypography.uiAmount(size: 16);
}
