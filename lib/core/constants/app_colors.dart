import 'package:flutter/material.dart';

import '../design/design_tokens.dart';

class AppColors {
  AppColors._();

  // Morning Ivory canonical tokens
  static const Color canvas = BbColors.canvas;
  static const Color ink = BbColors.ink;
  static const Color muted = BbColors.muted;
  static const Color forest = BbColors.forest;
  static const Color forestLight = BbColors.forestLight;
  static const Color forestDeep = BbColors.forestDeep;
  static const Color sage = BbColors.sage;
  static const Color lime = BbColors.lime;
  static const Color lavender = BbColors.lavender;
  static const Color lavenderStrong = BbColors.lavenderStrong;
  static const Color peach = BbColors.peach;
  static const Color gold = BbColors.gold;
  static const Color terracotta = BbColors.terracotta;
  static const Color border = BbColors.border;

  // Backward-compatible semantic aliases used across existing domain/widgets/tests
  static const Color primary = BbColors.forest;
  static const Color primaryDark = BbColors.forestDeep;
  static const Color primaryLight = BbColors.sageSoft;
  static const Color background = BbColors.canvas;
  static const Color surface = BbColors.surface;
  static const Color error = BbColors.terracottaText;
  static const Color warning = Color(0xFFB36B1B);
  static const Color success = BbColors.forestLight;
  static const Color textPrimary = BbColors.ink;
  static const Color textSecondary = BbColors.muted;
  static const Color textHint = BbColors.placeholder;
  static const Color divider = BbColors.divider;
  static const Color cardShadow = Color(0x120C3644);
  static const Color nearLimitOrange = Color(0xFFB36B1B);
  static const Color exceededRed = BbColors.terracottaText;

  // Harmonized editorial category colors
  static const Color catFood = Color(0xFFC86D5B);
  static const Color catTransport = Color(0xFF4D8878);
  static const Color catShopping = Color(0xFF8C6FB5);
  static const Color catGroceries = Color(0xFF5A9267);
  static const Color catEntertainment = Color(0xFFD09545);
  static const Color catUtilities = Color(0xFF3E7B8C);
  static const Color catEducation = Color(0xFF5F6FA3);
  static const Color catHealthcare = Color(0xFFB8657A);
  static const Color catHousing = Color(0xFF7D6B5D);
  static const Color catOther = Color(0xFF617266);
}
