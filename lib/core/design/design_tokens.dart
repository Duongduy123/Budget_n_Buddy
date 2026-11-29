import 'package:flutter/material.dart';

/// Design tokens for Budget&Buddy — Cool Luminous Premium Soft Glass.
///
/// Single source of truth for semantic colors, glass/lighting recipes,
/// calibrated mobile dimensions (360 / 390 / 430), radii, motion, and shadows.
/// Derived from `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`,
/// and `BudgetBuddy-Activity-Calibrated-LuminousCard-v2.html`.
class BbColors {
  BbColors._();

  // Outer desktop-preview surround & Cool Luminous Canvas stops
  static const Color bgOuterTop = Color(0xFFE2EEF6);
  static const Color bgOuter = Color(0xFFDDE9F2);
  static const Color canvasTop = Color(0xFFF1F7FC);
  static const Color canvasMid = Color(0xFFECF4FA);
  static const Color canvasBot = Color(0xFFE7F1F7);
  static const Color canvasBloom = Color(0xDBFFFFFF); // white @ 0.86

  // Typography & Foreground Hierarchy
  static const Color brand = Color(0xFF064536);
  static const Color ink = Color(0xFF101B18);
  static const Color inkControl = Color(0xFF1E363D);
  static const Color muted = Color(0xFF5D6B7B);
  static const Color mutedStrong = Color(0xFF465B66);
  static const Color placeholder = Color(0xFF617282);

  // Accents & Semantic Status
  static const Color emeraldActive = Color(0xFF0A5D4B);
  static const Color emeraldPositive = Color(0xFF096650);
  static const Color incomeAccent = Color(0xFF76BFB4);
  static const Color incomeIcon = Color(0xFF228476);
  static const Color expenseAccent = Color(0xFFC594D9);
  static const Color expenseStroke = Color(0xFFB17AC9);
  static const Color expenseIcon = Color(0xFF965CB0);
  static const Color expenseBarStart = Color(0xFFCFA1E2);
  static const Color expenseBarEnd = Color(0xFFB880CF);
  static const Color chartMarkerFill = Color(0xFFBD96D0);
  static const Color chartLine = Color(0xFFB58ACB);
  static const Color chartMarkerStroke = Color(0xFFF6FDFD);
  static const Color negative = Color(0xFF963443);
  static const Color negativeBar = Color(0xFFC77684);
  static const Color starAccent = Color(0xFFC79234);
  static const Color notifyDot = Color(0xFFDF6B77);
  static const Color focusRing = Color(0xFF0C7A64);

  // Surfaces, Glass & Borders (No BackdropFilter required)
  static const Color glassUi = Color(0xC7FFFFFF); // 0.78
  static const Color glassUiSoft = Color(0x8FFFFFFF); // 0.56
  static const Color glassUiStrong = Color(0xE0FFFFFF); // 0.88
  static const Color glassSearch = Color(0xD6FFFFFF); // 0.84
  static const Color glassBorder = Color(0xADBAD2E1); // rgba(186,210,225,0.68)
  static const Color glassBorderHover = Color(
    0xD9A4C4D6,
  ); // rgba(164,196,214,0.85)
  static const Color glassBorderSubtle = Color(
    0x85C2D8E6,
  ); // rgba(194,216,230,0.52)
  static const Color divider = Color(0x5CB8CFDE); // rgba(184,207,222,0.36)
  static const Color stickyRailBg = Color(0xF5EFF6FB); // 0.96
  static const Color stickyRailScrolledBg = Color(0xFFEDF5FB);
  static const Color popupBg = Color(0xFFF9FCFE);
  static const Color popupBorder = Color(0xD9B8D2E2); // 0.85
  static const Color utilityIcon = Color(0xFF174B42);
  static const Color cardLabelInk = Color(0xFF3A5A63);
  static const Color cardBadgeInk = Color(0xFF0B5747);
  static const Color cardMetricLabelInk = Color(0xFF415E67);
  static const Color cardRatioInk = Color(0xFF2E4A53);
  static const Color groupCalInk = Color(0xFF166B5B);
  static const Color groupLabelInk = Color(0xFF556675);
  static const Color groupMoneyNegInk = Color(0xFF3E505C);
  static const Color groupChevronInk = Color(0xFF778A99);
  static const Color txSubInk = Color(0xFF546373);
  static const Color modalBarrierCool = Color(0x280C3644);
  static const Color detailDividerCool = Color(0x40BAD0DE);
  static const Color countShadowCool = Color(0x0A0E4A58);

  // Signature Luminous Glass stops (L1a 132deg + L1b depth + L2 bloom + L3 ribbons + L5 edge)
  static const Color signatureFallback = Color(0xFFD5E9ED);
  static const Color sigStop0 = Color(0xFFE5F2F3);
  static const Color sigStop1 = Color(0xFFE0EFF0);
  static const Color sigStop2 = Color(0xFFD8EBED);
  static const Color sigStop3 = Color(0xFFCDE4E9);
  static const Color sigStop4 = Color(0xFFC3DFE5);
  static const Color sigBloomEdge = Color(0x96FAFFFF);
  static const Color sigBloomMid = Color(0x45F7FFFF);
  static const Color sigBloomOuter = Color(0x13F5FFFF);
  static const Color sigDepthCool = Color(0x1C81B9C2);
  static const Color sigRibbonPrimary = Color(0xFFF8FFFF);
  static const Color sigRibbonSecondary = Color(0xFFEDFBFF);
  static const Color sigEdgeTopLeft = Color(0xECFFFFFF);
  static const Color sigEdgeMid = Color(0x91F5FFFF);
  static const Color sigEdgeBottomRight = Color(0x9CF3FFFF);
  static const Color sigEdgeInnerTop = Color(0x78FFFFFF);
  static const Color sigEdgeInnerBottom = Color(0x1590BAC1);

  // Supporting & Insight tonal stops (card-s0 .. card-s3)
  static const Color cardS0 = Color(0xFFEAF6F6);
  static const Color cardS1 = Color(0xFFDFEFF2);
  static const Color cardS2 = Color(0xFFD3E8ED);
  static const Color cardS3 = Color(0xFFC2DFE5);
  static const Color insightLavenderStart = Color(0xFFF6F1FB);
  static const Color insightLavenderEnd = Color(0xFFEBE0F6);

  // Filter / Selection tags & Drawer actions
  static const Color tagFill = Color(0xFFD9EFEA);
  static const Color tagInk = Color(0xFF0B5546);
  static const Color sourceTagFill = Color(0xFFEFE4F6);
  static const Color sourceTagInk = Color(0xFF6A3C86);
  static const Color selectedOptionFill = Color(0xFFDDF1ED);
  static const Color selectedHeaderFill = Color(0xFFE6F3F3);
  static const Color hoverOptionFill = Color(0xFFEDF5FA);
  static const Color detailActionFill = Color(0xFFF4FAFC);

  // Localized Warm History Surface ONLY
  static const Color historyBg = Color(0xFFEEECE6);
  static const Color historyHoverBg = Color(0xFFE8E5DD);
  static const Color historyBadge = Color(0xFFE3DFD5);
  static const Color historyBorder = Color(0xA8CEC8BC); // 0.66
  static const Color historyInk = Color(0xFF666055);

  static const Color white = Color(0xFFFFFFFF);

  // Backward-compatible semantic aliases retained during incremental page migration.
  static const Color canvas = canvasMid;
  static const Color surface = popupBg;
  static const Color forest = brand;
  static const Color forestLight = emeraldActive;
  static const Color forestDeep = Color(0xFF043227);
  static const Color sage = incomeAccent;
  static const Color sageSoft = tagFill;
  static const Color lavender = sourceTagFill;
  static const Color lavenderSoft = Color(0xFFF5EEFC);
  static const Color lavenderStrong = expenseAccent;
  static const Color border = glassBorder;
  static const Color terracotta = negativeBar;
  static const Color terracottaText = negative;

  // Legacy accent markers pending full removal in Phase 4 page migrations.
  static const Color lime = Color(0xFFD9FA73);
  static const Color peach = Color(0xFFFFD9AD);
  static const Color peachSoft = Color(0xFFFFF1E0);
  static const Color gold = Color(0xFFFAD18B);

  // Surface-aware foreground tokens for dark & light financial cards
  static const Color onDarkPrimary = Color(0xFFFFFFFF);
  static const Color onDarkSecondary = Color(0xE6FFFFFF); // 0.90
  static const Color onDarkMuted = Color(0xD6FFFFFF); // 0.84
  static const Color onDarkNegative = Color(0xFFFFD6DC);

  static Color primaryTextOn(bool isDarkSurface) =>
      isDarkSurface ? onDarkPrimary : ink;

  static Color heroAmountOn(bool isDarkSurface) =>
      isDarkSurface ? onDarkPrimary : brand;

  static Color secondaryTextOn(bool isDarkSurface) =>
      isDarkSurface ? onDarkSecondary : inkControl;

  static Color mutedTextOn(bool isDarkSurface) =>
      isDarkSurface ? onDarkMuted : muted;

  static Color negativeTextOn(bool isDarkSurface) =>
      isDarkSurface ? onDarkNegative : negative;

  // Dark palette preserved until dedicated dark-mode specification
  static const Color darkCanvas = Color(0xFF0F1915);
  static const Color darkSurface = Color(0xFF16241E);
  static const Color darkInk = Color(0xFFF4EFE8);
  static const Color darkMuted = Color(0xFFA2B3A7);
  static const Color darkBorder = Color(0xFF263B32);
}

/// Centralized lighting, gradient, and material recipes for Cool Luminous Soft Glass.
class BbMaterials {
  BbMaterials._();

  static const LinearGradient outerPreviewGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [BbColors.bgOuterTop, BbColors.bgOuter],
  );

  static const LinearGradient appCanvasGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [BbColors.canvasTop, BbColors.canvasMid, BbColors.canvasBot],
    stops: [0.0, 0.46, 1.0],
  );

  /// 132deg CSS direction vector: `(sin(132deg), -cos(132deg)) = (0.743, 0.669)`.
  static const LinearGradient signatureBaseGradient = LinearGradient(
    begin: Alignment(-0.743, -0.669),
    end: Alignment(0.743, 0.669),
    colors: [
      BbColors.sigStop0,
      BbColors.sigStop1,
      BbColors.sigStop2,
      BbColors.sigStop3,
      BbColors.sigStop4,
    ],
    stops: [0.0, 0.23, 0.51, 0.77, 1.0],
  );

  static const LinearGradient insightAquaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [BbColors.cardS0, BbColors.cardS1],
  );

  static const LinearGradient insightLavenderGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [BbColors.insightLavenderStart, BbColors.insightLavenderEnd],
  );

  static const LinearGradient signatureEdgeGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      BbColors.sigEdgeTopLeft,
      BbColors.sigEdgeMid,
      BbColors.sigEdgeBottomRight,
    ],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient ratioProgressGradient = LinearGradient(
    colors: [BbColors.expenseBarStart, BbColors.expenseBarEnd],
  );

  static const LinearGradient ratioExceededGradient = LinearGradient(
    colors: [BbColors.negativeBar, BbColors.negativeBar],
  );
}

/// Semantic category badge styling from `PREMIUM_SOFT_GLASS_UI.md`.
class BbCategoryBadgeStyle {
  final Color fill;
  final Color iconColor;
  final IconData icon;

  const BbCategoryBadgeStyle({
    required this.fill,
    required this.iconColor,
    required this.icon,
  });

  static BbCategoryBadgeStyle resolve(String? categoryName, {String? title}) {
    final normalized = (categoryName ?? '').trim().toLowerCase();
    final titleLower = (title ?? '').trim().toLowerCase();

    if (normalized.contains('thu nhập') || normalized.contains('lương')) {
      return const BbCategoryBadgeStyle(
        fill: Color(0xFFD6F1EA),
        iconColor: Color(0xFF0A6852),
        icon: Icons.south_west_rounded,
      );
    }
    if (normalized.contains('chuyển') || normalized.contains('ví')) {
      return const BbCategoryBadgeStyle(
        fill: Color(0xFFDDEEF5),
        iconColor: Color(0xFF216780),
        icon: Icons.swap_horiz_rounded,
      );
    }
    if (normalized.contains('thực phẩm') ||
        normalized.contains('ăn') ||
        normalized.contains('uống')) {
      final isCoffee =
          titleLower.contains('cà phê') || titleLower.contains('coffee');
      final isMarket =
          titleLower.contains('siêu thị') || titleLower.contains('chợ');
      return BbCategoryBadgeStyle(
        fill: const Color(0xFFDCF2EE),
        iconColor: const Color(0xFF116B5A),
        icon: isCoffee
            ? Icons.coffee_outlined
            : isMarket
            ? Icons.shopping_cart_outlined
            : Icons.restaurant_outlined,
      );
    }
    if (normalized.contains('mua sắm') || normalized.contains('shopping')) {
      return const BbCategoryBadgeStyle(
        fill: Color(0xFFF2E7F5),
        iconColor: Color(0xFF884FA3),
        icon: Icons.shopping_bag_outlined,
      );
    }
    if (normalized.contains('di chuyển') ||
        normalized.contains('xe') ||
        normalized.contains('giao thông')) {
      return const BbCategoryBadgeStyle(
        fill: Color(0xFFDCECF8),
        iconColor: Color(0xFF23648E),
        icon: Icons.directions_car_outlined,
      );
    }
    if (normalized.contains('giải trí')) {
      return const BbCategoryBadgeStyle(
        fill: Color(0xFFEAE3F7),
        iconColor: Color(0xFF6C4B9E),
        icon: Icons.sports_esports_outlined,
      );
    }
    if (normalized.contains('tiện ích') || normalized.contains('hóa đơn')) {
      return const BbCategoryBadgeStyle(
        fill: Color(0xFFE3EFF6),
        iconColor: Color(0xFF2D6B82),
        icon: Icons.bolt_outlined,
      );
    }
    if (normalized.contains('giáo dục') || normalized.contains('học')) {
      return const BbCategoryBadgeStyle(
        fill: Color(0xFFDDF0F0),
        iconColor: Color(0xFF1C6E70),
        icon: Icons.menu_book_outlined,
      );
    }
    return const BbCategoryBadgeStyle(
      fill: Color(0xFFE6EEF3),
      iconColor: Color(0xFF4F6373),
      icon: Icons.category_outlined,
    );
  }
}

class BbSpacing {
  BbSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;

  static const double compactBreakpoint = 374;
  static const double expandedBreakpoint = 414;
  static const double mobilePreviewMaxWidth = 430;

  static double pageGutterForWidth(double width) =>
      width <= compactBreakpoint ? 14 : 16;

  static const double pagePadding = 16;
  static const double sectionGap = 18;
  static const double cardPadding = 18;
  static const double gridGap = 10;

  static const double dockHeight = 68;
  static const double dockBottomMargin = 10;
  static const double maxContentWidth = 520;
}

/// Calibrated responsive layout measurements across 360, 390, and 430 viewports.
class BbLayoutMetrics {
  final bool isCompact;
  final bool isExpanded;
  final double gutter;
  final double bottomPad;
  final double brandSize;
  final double pageTitleSize;
  final double heroAmountSize;
  final double metricAmountSize;
  final double chartHeight;
  final double chartHorizontalInset;
  final double chartBottomInset;
  final EdgeInsets signatureCardPadding;

  const BbLayoutMetrics({
    required this.isCompact,
    required this.isExpanded,
    required this.gutter,
    required this.bottomPad,
    required this.brandSize,
    required this.pageTitleSize,
    required this.heroAmountSize,
    required this.metricAmountSize,
    required this.chartHeight,
    required this.chartHorizontalInset,
    required this.chartBottomInset,
    required this.signatureCardPadding,
  });

  factory BbLayoutMetrics.fromWidth(double viewportWidth) {
    final w = viewportWidth.clamp(0.0, BbSpacing.mobilePreviewMaxWidth);
    final compact = w <= BbSpacing.compactBreakpoint;
    final expanded = w >= BbSpacing.expandedBreakpoint;
    final heroScaled = (w * 0.076).clamp(27.0, 32.0);

    return BbLayoutMetrics(
      isCompact: compact,
      isExpanded: expanded,
      gutter: compact ? 14 : 16,
      bottomPad: compact ? 32 : 36,
      brandSize: compact ? 18.5 : 19.5,
      pageTitleSize: compact ? 24 : 26,
      heroAmountSize: heroScaled,
      metricAmountSize: compact ? 16.5 : 17.5,
      chartHeight: compact ? 70 : (expanded ? 82 : 76),
      chartHorizontalInset: compact ? 12 : (expanded ? 16 : 14),
      chartBottomInset: compact ? 9 : (expanded ? 11 : 10),
      signatureCardPadding: compact
          ? const EdgeInsets.fromLTRB(15, 15, 15, 72)
          : (expanded
                ? const EdgeInsets.fromLTRB(20, 18, 20, 84)
                : const EdgeInsets.fromLTRB(18, 17, 18, 76)),
    );
  }
}

class BbRadii {
  BbRadii._();

  static const double groupHeader = 12;
  static const double tile = 12;
  static const double input = 14;
  static const double historyHeader = 14;
  static const double card = 18;
  static const double popup = 18;
  static const double signatureCard = 22;
  static const double hero = 22;
  static const double cta = 999;
  static const double scene = 28;
  static const double pill = 999;
}

class BbMotion {
  BbMotion._();

  static const Duration press = Duration(milliseconds: 150);
  static const Duration control = Duration(milliseconds: 220);
  static const Duration pageTransition = Duration(milliseconds: 340);
  static const Duration bloomForward = Duration(milliseconds: 850);
  static const Duration bloomReverse = Duration(milliseconds: 550);
  static const Duration floatCycle = Duration(milliseconds: 6500);
  static const Duration landscapeCycle = Duration(milliseconds: 16000);
  static const Duration glowCycle = Duration(milliseconds: 8000);

  static const Curve easeCurve = Cubic(0.2, 0.7, 0.2, 1.0);
  static const Curve defaultCurve = easeCurve;
  static const Curve expansionCurve = Curves.easeOutCubic;
}

class BbShadows {
  BbShadows._();

  static List<BoxShadow> get card => const [
    BoxShadow(
      color: Color(0x26477D94),
      blurRadius: 21,
      spreadRadius: -5,
      offset: Offset(0, 9),
    ),
    BoxShadow(color: Color(0x10527D93), blurRadius: 5, offset: Offset(0, 2)),
  ];

  static List<BoxShadow> get supporting => const [
    BoxShadow(color: Color(0x0D0E3A48), blurRadius: 14, offset: Offset(0, 4)),
  ];

  static List<BoxShadow> get ui => const [
    BoxShadow(color: Color(0x0B0E3E4C), blurRadius: 3, offset: Offset(0, 1)),
  ];

  static List<BoxShadow> get search => const [
    BoxShadow(color: Color(0x0A0E3C4C), blurRadius: 8, offset: Offset(0, 2)),
  ];

  static List<BoxShadow> get stickyScrolled => const [
    BoxShadow(
      color: Color(0x210C3C4C),
      blurRadius: 20,
      spreadRadius: -10,
      offset: Offset(0, 8),
    ),
  ];

  static List<BoxShadow> get popup => const [
    BoxShadow(
      color: Color(0x290C3644),
      blurRadius: 36,
      spreadRadius: -6,
      offset: Offset(0, 16),
    ),
    BoxShadow(color: Color(0x0F0C3644), blurRadius: 12, offset: Offset(0, 4)),
  ];

  static List<BoxShadow> get previewShell => const [
    BoxShadow(
      color: Color(0x240C3848),
      blurRadius: 64,
      spreadRadius: -16,
      offset: Offset(0, 24),
    ),
  ];

  static List<BoxShadow> get activeCapsule => const [
    BoxShadow(
      color: Color(0x3D064536),
      blurRadius: 12,
      spreadRadius: -2,
      offset: Offset(0, 4),
    ),
  ];

  static List<BoxShadow> get dock => const [
    BoxShadow(color: Color(0x2D064536), blurRadius: 22, offset: Offset(0, 10)),
  ];

  static List<BoxShadow> get floatingCard => const [
    BoxShadow(color: Color(0x1F0C3848), blurRadius: 18, offset: Offset(0, 8)),
  ];
}

/// Inherited surface polarity scope allowing shared text and progress widgets
/// to adapt foreground contrast automatically on dark vs light card materials.
class BbSurfaceTheme extends InheritedWidget {
  final bool isDarkSurface;

  const BbSurfaceTheme({
    super.key,
    required this.isDarkSurface,
    required super.child,
  });

  static bool isDark(BuildContext context) {
    final scoped = context.dependOnInheritedWidgetOfExactType<BbSurfaceTheme>();
    if (scoped != null) return scoped.isDarkSurface;
    return Theme.of(context).brightness == Brightness.dark;
  }

  @override
  bool updateShouldNotify(covariant BbSurfaceTheme oldWidget) =>
      oldWidget.isDarkSurface != isDarkSurface;
}

/// Restrained chromatic ambient lighting accents (P3.1).
///
/// Designed as localized lighting and edge-depth accents rather than
/// full-page background paints.
enum BbAmbientAccent { aqua, lavender, pearl, aurora }

/// Immutable lighting specification for each [BbAmbientAccent].
class BbAmbientSpec {
  final BbAmbientAccent accent;
  final String label;
  final Color primaryBloom;
  final Color secondaryBloom;
  final Color veilTint;
  final Color edgeTint;
  final Color borderTint;
  final Color shadowTint;

  const BbAmbientSpec({
    required this.accent,
    required this.label,
    required this.primaryBloom,
    required this.secondaryBloom,
    required this.veilTint,
    required this.edgeTint,
    required this.borderTint,
    required this.shadowTint,
  });

  static BbAmbientSpec resolve(BbAmbientAccent accent) {
    return switch (accent) {
      BbAmbientAccent.aqua => const BbAmbientSpec(
        accent: BbAmbientAccent.aqua,
        label: 'Aqua',
        primaryBloom: Color(0x5CD4F1ED),
        secondaryBloom: Color(0x249BD6CE),
        veilTint: Color(0x52EAF6F6),
        edgeTint: Color(0x73D4F1ED),
        borderTint: BbColors.glassBorder,
        shadowTint: Color(0x140E4B5C),
      ),
      BbAmbientAccent.lavender => const BbAmbientSpec(
        accent: BbAmbientAccent.lavender,
        label: 'Lavender',
        primaryBloom: Color(0x6BEDE2F8),
        secondaryBloom: Color(0x26C594D9),
        veilTint: Color(0x5CF4EEFC),
        edgeTint: Color(0x7AE5D4F6),
        borderTint: Color(0x9ED6C2E8),
        shadowTint: Color(0x16392359),
      ),
      BbAmbientAccent.pearl => const BbAmbientSpec(
        accent: BbAmbientAccent.pearl,
        label: 'Pearl',
        primaryBloom: Color(0xADFFFFFF),
        secondaryBloom: Color(0x42F7F1E8),
        veilTint: Color(0x6BF7FAFC),
        edgeTint: Color(0xC7FFFFFF),
        borderTint: Color(0xADD4E1EA),
        shadowTint: Color(0x12163844),
      ),
      BbAmbientAccent.aurora => const BbAmbientSpec(
        accent: BbAmbientAccent.aurora,
        label: 'Aurora',
        primaryBloom: Color(0x57BEEAE4),
        secondaryBloom: Color(0x42DEC9F2),
        veilTint: Color(0x59EEF6FA),
        edgeTint: Color(0xA3E6F5F7),
        borderTint: Color(0xADC1D7E7),
        shadowTint: Color(0x161E3C54),
      ),
    };
  }
}

/// Premium directional financial card material recipes (P3.1).
enum BbCardMaterial {
  emeraldObsidian,
  lavenderTitanium,
  glacierPlatinum,
  savingsPearl,
}

/// Canonical 6 shared surface variants in the Budget&Buddy design system (P3.1).
enum BbSurfaceVariant {
  signatureLuminous,
  supportingGlass,
  insightGlass,
  contextualAuroraGlass,
  financialCardSurface,
  emeraldAction,
}

/// Complete layered material specification for [FinancialCardSurface].
class BbFinancialCardSpec {
  final BbCardMaterial material;
  final String displayName;
  final bool isDarkSurface;
  final List<Color> baseColors;
  final List<double> baseStops;
  final Color fallbackColor;
  final Color specularHighlight;
  final Color secondaryDepth;
  final Color sweepCore;
  final Color ribbonSheen;
  final Color secondaryRibbon;
  final Color pocketTint;
  final Color lineworkColor;
  final Color watermarkColor;
  final List<Color> outerEdgeColors;
  final Color innerTopHairline;
  final Color innerBottomHairline;
  final Color primaryInk;
  final Color secondaryInk;
  final Color mutedInk;
  final Color badgeBg;
  final Color badgeFg;
  final Color chipFill;
  final List<BoxShadow> shadow;

  const BbFinancialCardSpec({
    required this.material,
    required this.displayName,
    required this.isDarkSurface,
    required this.baseColors,
    required this.baseStops,
    required this.fallbackColor,
    required this.specularHighlight,
    required this.secondaryDepth,
    required this.sweepCore,
    required this.ribbonSheen,
    required this.secondaryRibbon,
    required this.pocketTint,
    required this.lineworkColor,
    required this.watermarkColor,
    required this.outerEdgeColors,
    required this.innerTopHairline,
    required this.innerBottomHairline,
    required this.primaryInk,
    required this.secondaryInk,
    required this.mutedInk,
    required this.badgeBg,
    required this.badgeFg,
    required this.chipFill,
    required this.shadow,
  });

  static BbFinancialCardSpec resolve(BbCardMaterial material) {
    return switch (material) {
      BbCardMaterial.emeraldObsidian => const BbFinancialCardSpec(
        material: BbCardMaterial.emeraldObsidian,
        displayName: 'Emerald Obsidian',
        isDarkSurface: true,
        baseColors: [
          Color(0xFF539284),
          Color(0xFF286C5D),
          Color(0xFF0E4A3C),
          Color(0xFF04261E),
        ],
        baseStops: [0.0, 0.30, 0.66, 1.0],
        fallbackColor: Color(0xFF0A4034),
        specularHighlight: Color(0x52A4ECE0),
        secondaryDepth: Color(0x6E021B14),
        sweepCore: Color(0x5CE6FFF9),
        ribbonSheen: Color(0x2C9CEAD9),
        secondaryRibbon: Color(0x18FFFFFF),
        pocketTint: Color(0x4D03211A),
        lineworkColor: Color(0x248CE2CF),
        watermarkColor: Color(0xFFDDE7E4),
        outerEdgeColors: [
          Color(0x8CC4F5EA),
          Color(0x402D7465),
          Color(0x667CCBBC),
        ],
        innerTopHairline: Color(0x52FFFFFF),
        innerBottomHairline: Color(0x18000000),
        primaryInk: BbColors.onDarkPrimary,
        secondaryInk: Color(0xFFE8F5F1),
        mutedInk: Color(0xD4CFE7E0),
        badgeBg: Color(0x2EFFFFFF),
        badgeFg: BbColors.onDarkPrimary,
        chipFill: Color(0xFFE5C787),
        shadow: [
          BoxShadow(
            color: Color(0x3B03231C),
            blurRadius: 22,
            spreadRadius: -4,
            offset: Offset(0, 10),
          ),
        ],
      ),
      BbCardMaterial.lavenderTitanium => const BbFinancialCardSpec(
        material: BbCardMaterial.lavenderTitanium,
        displayName: 'Lavender Titanium',
        isDarkSurface: false,
        baseColors: [
          Color(0xFFFEFCFF),
          Color(0xFFF3ECFB),
          Color(0xFFE1D3F2),
          Color(0xFFCEBBE5),
        ],
        baseStops: [0.0, 0.30, 0.68, 1.0],
        fallbackColor: Color(0xFFE1D3F2),
        specularHighlight: Color(0xD9FFFFFF),
        secondaryDepth: Color(0x47AF96D2),
        sweepCore: Color(0xA3FFFFFF),
        ribbonSheen: Color(0x6BFFFFFF),
        secondaryRibbon: Color(0x3DF3EBFC),
        pocketTint: Color(0x36BCA6DB),
        lineworkColor: Color(0x38FFFFFF),
        watermarkColor: Color(0xFF42315E),
        outerEdgeColors: [
          Color(0xF5FFFFFF),
          Color(0x7AD5C3EC),
          Color(0xB8F2EAFB),
        ],
        innerTopHairline: Color(0x99FFFFFF),
        innerBottomHairline: Color(0x218F76B4),
        primaryInk: Color(0xFF231636),
        secondaryInk: Color(0xFF392954),
        mutedInk: Color(0xFF5D4C78),
        badgeBg: Color(0xFF472C6E),
        badgeFg: BbColors.onDarkPrimary,
        chipFill: Color(0xFFE5C787),
        shadow: [
          BoxShadow(
            color: Color(0x243B275C),
            blurRadius: 20,
            spreadRadius: -4,
            offset: Offset(0, 9),
          ),
        ],
      ),
      BbCardMaterial.glacierPlatinum => const BbFinancialCardSpec(
        material: BbCardMaterial.glacierPlatinum,
        displayName: 'Glacier Platinum',
        isDarkSurface: false,
        baseColors: [
          Color(0xFFFCFDFE),
          Color(0xFFEFF6FA),
          Color(0xFFDCEBF2),
          Color(0xFFC8DEE9),
        ],
        baseStops: [0.0, 0.30, 0.68, 1.0],
        fallbackColor: Color(0xFFDCEBF2),
        specularHighlight: Color(0xE0FFFFFF),
        secondaryDepth: Color(0x368EB4C8),
        sweepCore: Color(0xABFFFFFF),
        ribbonSheen: Color(0x75FFFFFF),
        secondaryRibbon: Color(0x3DE8F5FA),
        pocketTint: Color(0x2CA9CADB),
        lineworkColor: Color(0x40FFFFFF),
        watermarkColor: Color(0xFF28515C),
        outerEdgeColors: [
          Color(0xF5FFFFFF),
          Color(0x85BED7E5),
          Color(0xC2ECF6FA),
        ],
        innerTopHairline: Color(0xA3FFFFFF),
        innerBottomHairline: Color(0x1E6993AC),
        primaryInk: Color(0xFF0F3640),
        secondaryInk: Color(0xFF214A56),
        mutedInk: Color(0xFF4E6B76),
        badgeBg: BbColors.tagFill,
        badgeFg: BbColors.tagInk,
        chipFill: Color(0xFFE5C787),
        shadow: [
          BoxShadow(
            color: Color(0x1F0C3848),
            blurRadius: 20,
            spreadRadius: -4,
            offset: Offset(0, 9),
          ),
        ],
      ),
      BbCardMaterial.savingsPearl => const BbFinancialCardSpec(
        material: BbCardMaterial.savingsPearl,
        displayName: 'Savings Pearl',
        isDarkSurface: false,
        baseColors: [
          Color(0xFFFEFEF9),
          Color(0xFFF5F6EF),
          Color(0xFFE6ECE2),
          Color(0xFFD8E2D4),
        ],
        baseStops: [0.0, 0.30, 0.68, 1.0],
        fallbackColor: Color(0xFFE6ECE2),
        specularHighlight: Color(0xE0FFFFFA),
        secondaryDepth: Color(0x36B7C7B2),
        sweepCore: Color(0x9EFFFDF5),
        ribbonSheen: Color(0x70FFFFFA),
        secondaryRibbon: Color(0x3CF7F2E6),
        pocketTint: Color(0x2CC1CFBC),
        lineworkColor: Color(0x3BFFFFFF),
        watermarkColor: Color(0xFF2E5C4E),
        outerEdgeColors: [
          Color(0xF5FFFFFF),
          Color(0x7DC6D2C1),
          Color(0xC2F4F7F0),
        ],
        innerTopHairline: Color(0xA6FFFFFF),
        innerBottomHairline: Color(0x1A7C9BA8),
        primaryInk: Color(0xFF134235),
        secondaryInk: Color(0xFF275447),
        mutedInk: Color(0xFF566E63),
        badgeBg: Color(0xFFDCE8DC),
        badgeFg: Color(0xFF134235),
        chipFill: Color(0xFFE5C787),
        shadow: [
          BoxShadow(
            color: Color(0x1A163844),
            blurRadius: 18,
            spreadRadius: -4,
            offset: Offset(0, 8),
          ),
        ],
      ),
    };
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// P3-FINAL-01 — Page atmosphere recipes (docs/design/PAGE_ATMOSPHERE_RECIPES.md)
// Page-scoped, light-mode only configuration. Not a theme. Default callers
// (recipe == null) keep the existing cool canvas / surfaces unchanged.
// Colors below are CSS RRGGBBAA converted to Flutter 0xAARRGGBB.
// ─────────────────────────────────────────────────────────────────────────────

/// The six approved page atmospheres.
enum BbPageRecipe { home, activity, wallet, profile, event, finance }

/// Static radial light. [cx]/[cy] are canvas fractions; [fade] is the stop
/// (0..1) of the CSS farthest-corner ellipse at which the light is transparent.
class BbRadialLight {
  final double cx;
  final double cy;
  final Color color;
  final double fade;
  const BbRadialLight(this.cx, this.cy, this.color, this.fade);
}

/// Static decorative canvas ribbon (stroked rotated ellipse), white at [opacity].
class BbRibbonSpec {
  final double widthFactor;
  final double leftFactor;
  final double topFactor;
  final double height;
  final double borderWidth;
  final double rotationDeg;
  final double opacity;
  const BbRibbonSpec({
    this.widthFactor = 1.60,
    this.leftFactor = -0.37,
    required this.topFactor,
    required this.height,
    required this.borderWidth,
    this.rotationDeg = -26,
    required this.opacity,
  });
}

/// Optional per-component overrides (Profile / Finance review tokens).
class BbSurfaceOverrides {
  final Color hero1, hero2, insight1, insight2, support, utility, icon;
  final Color kpi1, kpi2, kpiIcon;
  final double heroBloomFade;
  const BbSurfaceOverrides({
    required this.hero1,
    required this.hero2,
    required this.insight1,
    required this.insight2,
    required this.support,
    required this.utility,
    required this.icon,
    required this.kpi1,
    required this.kpi2,
    required this.kpiIcon,
    this.heroBloomFade = 0.74,
  });
}

/// Complete atmosphere for one page recipe.
class BbPageAtmosphere {
  final BbPageRecipe recipe;
  final String label;
  final Color canvasTop, canvasMid, canvasBottom;
  final Color ambientA, ambientB, ambientC;
  final Color surface1, surface2, surface3;

  /// CSS order: first entry is frontmost.
  final List<BbRadialLight> lights;
  final BbRibbonSpec? ribbon;
  final BbSurfaceOverrides? overrides;

  /// Signature optical arc border widths / opacity multipliers.
  final double arc1Border, arc1Opacity, arc2Border, arc2Opacity;

  /// Wallet-only stage glow for P3-FINAL-02 (not painted on the page canvas).
  final BbRadialLight? stageGlow;

  const BbPageAtmosphere({
    required this.recipe,
    required this.label,
    required this.canvasTop,
    required this.canvasMid,
    required this.canvasBottom,
    required this.ambientA,
    required this.ambientB,
    required this.ambientC,
    required this.surface1,
    required this.surface2,
    required this.surface3,
    required this.lights,
    this.ribbon,
    this.overrides,
    this.arc1Border = 20,
    this.arc1Opacity = 1.0,
    this.arc2Border = 11,
    this.arc2Opacity = 0.7,
    this.stageGlow,
  });

  /// 160deg canvas gradient, stops 0 / 54% / 100%.
  LinearGradient get canvasGradient => LinearGradient(
    // CSS 160deg direction: (sin, -cos) = (0.342, 0.940)
    begin: const Alignment(-0.342, -0.940),
    end: const Alignment(0.342, 0.940),
    colors: [canvasTop, canvasMid, canvasBottom],
    stops: const [0.0, 0.54, 1.0],
  );

  /// Bottom white veil from the reference `.atmos:after` (50% 96%, fade 35%).
  static const BbRadialLight bottomVeil = BbRadialLight(
    0.5,
    0.96,
    Color(0xA0FFFFFF),
    0.35,
  );

  /// Null recipe returns null: callers keep their existing default behavior.
  static BbPageAtmosphere? of(BbPageRecipe? recipe) =>
      recipe == null ? null : _byRecipe[recipe];

  static const BbRibbonSpec _sharedRibbon = BbRibbonSpec(
    topFactor: 0.07,
    height: 250,
    borderWidth: 24,
    opacity: 0.15,
  );

  static const BbRadialLight _profileWhite = BbRadialLight(
    0.55,
    0.0,
    Color(0xB8FFFFFF),
    0.48,
  );

  static const Map<BbPageRecipe, BbPageAtmosphere> _byRecipe = {
    BbPageRecipe.home: BbPageAtmosphere(
      recipe: BbPageRecipe.home,
      label: 'Serene Aurora',
      canvasTop: Color(0xFFF1F8FA),
      canvasMid: Color(0xFFE6F1F3),
      canvasBottom: Color(0xFFE7EFF6),
      ambientA: Color(0xFFA6D6CD),
      ambientB: Color(0xFFC8AFE2),
      ambientC: Color(0xFFF9FFFF),
      surface1: Color(0xFFF2FAFB),
      surface2: Color(0xFFCBE3E7),
      surface3: Color(0xFFDED4ED),
      lights: [
        BbRadialLight(0.95, 0.08, Color(0x6BD5C1ED), 0.52),
        BbRadialLight(0.05, 0.30, Color(0x5CB0DBD3), 0.46),
        BbRadialLight(0.44, 0.0, Color(0xFFFFFFFF), 0.45),
      ],
      ribbon: _sharedRibbon,
    ),
    BbPageRecipe.activity: BbPageAtmosphere(
      recipe: BbPageRecipe.activity,
      label: 'Aqua Pearl',
      canvasTop: Color(0xFFF7FBFC),
      canvasMid: Color(0xFFE8F3F1),
      canvasBottom: Color(0xFFE7F1F7),
      ambientA: Color(0xFFA6D6CC),
      ambientB: Color(0xFFE6E7DB),
      ambientC: Color(0xFFFFFDF4),
      surface1: Color(0xFFF7FCFB),
      surface2: Color(0xFFBEDFDF),
      surface3: Color(0xFFE6E7DB),
      lights: [
        BbRadialLight(0.96, 0.38, Color(0x55E9DFBE), 0.47),
        BbRadialLight(0.05, 0.10, Color(0xBEFFFFFF), 0.52),
      ],
      ribbon: _sharedRibbon,
    ),
    BbPageRecipe.wallet: BbPageAtmosphere(
      recipe: BbPageRecipe.wallet,
      label: 'Aurora Aqua',
      canvasTop: Color(0xFFEDF7F7),
      canvasMid: Color(0xFFE7F0F7),
      canvasBottom: Color(0xFFF1ECF5),
      ambientA: Color(0xFF8FCFC2),
      ambientB: Color(0xFFC5A7E0),
      ambientC: Color(0xFFFFF8E7),
      surface1: Color(0xFFF7FBFB),
      surface2: Color(0xFFD0E7E8),
      surface3: Color(0xFFE3D8EF),
      lights: [
        BbRadialLight(0.13, 0.43, Color(0x7D8FCFC2), 0.51),
        BbRadialLight(1.00, 0.35, Color(0x7DC5A7E0), 0.53),
        BbRadialLight(0.55, 0.05, Color(0xFFFFF8E7), 0.45),
      ],
      ribbon: BbRibbonSpec(
        topFactor: 0.14,
        height: 230,
        borderWidth: 35,
        opacity: 0.32,
      ),
      stageGlow: BbRadialLight(0.45, 0.75, Color(0x5C8FCFC2), 0.70),
    ),
    BbPageRecipe.profile: BbPageAtmosphere(
      recipe: BbPageRecipe.profile,
      label: 'Sage Porcelain',
      canvasTop: Color(0xFFF7FAF9),
      canvasMid: Color(0xFFEDF4F1),
      canvasBottom: Color(0xFFE7F1F3),
      ambientA: Color(0xFFB5D9CB),
      ambientB: Color(0xFFE8E8D9),
      ambientC: Color(0xFFFFFDF6),
      surface1: Color(0xFFF8FCFA),
      surface2: Color(0xFFD9EBE4),
      surface3: Color(0xFFE9EDE3),
      lights: [
        BbRadialLight(0.0, 0.18, Color(0x33A9D2C5), 0.52),
        BbRadialLight(1.0, 0.28, Color(0x46E5DFC7), 0.53),
        _profileWhite,
      ],
      overrides: BbSurfaceOverrides(
        hero1: Color(0xFFF8FCFA),
        hero2: Color(0xFFE0EEE7),
        insight1: Color(0xFFF6FAF3),
        insight2: Color(0xFFDCE9DF),
        support: Color(0xFFEDF5F1),
        utility: Color(0xFFF2F8F6),
        icon: Color(0xFFD6EBE3),
        kpi1: Color(0xFFF4FAF8),
        kpi2: Color(0xFFE5EFEC),
        kpiIcon: Color(0xFFD8EBE4),
      ),
    ),
    BbPageRecipe.event: BbPageAtmosphere(
      recipe: BbPageRecipe.event,
      label: 'Golden Horizon',
      canvasTop: Color(0xFFFAF8F1),
      canvasMid: Color(0xFFEAF2EB),
      canvasBottom: Color(0xFFE7F1F3),
      ambientA: Color(0xFFCBE3DE),
      ambientB: Color(0xFFD9BC83),
      ambientC: Color(0xFFFFF9E9),
      surface1: Color(0xFFF9FAF4),
      surface2: Color(0xFFCBE3DE),
      surface3: Color(0xFFEFE0C5),
      lights: [
        BbRadialLight(0.90, 0.13, Color(0x8CF5DFAE), 0.49),
        BbRadialLight(0.08, 0.35, Color(0x60BDDFD3), 0.48),
      ],
      ribbon: _sharedRibbon,
    ),
    BbPageRecipe.finance: BbPageAtmosphere(
      recipe: BbPageRecipe.finance,
      label: 'Glacier Teal',
      canvasTop: Color(0xFFF4F9FC),
      canvasMid: Color(0xFFE7F2F5),
      canvasBottom: Color(0xFFE7F1F7),
      ambientA: Color(0xFFA9D3D9),
      ambientB: Color(0xFFC7DEDC),
      ambientC: Color(0xFFFFFFFF),
      surface1: Color(0xFFF6FCFC),
      surface2: Color(0xFFC5E1E5),
      surface3: Color(0xFFE0EFEF),
      lights: [
        BbRadialLight(0.0, 0.18, Color(0x4DB4DCE1), 0.52),
        BbRadialLight(1.0, 0.28, Color(0x44C6E1DC), 0.53),
        _profileWhite,
      ],
      ribbon: _sharedRibbon,
      arc1Border: 15,
      arc1Opacity: 0.65,
      arc2Opacity: 0.4,
      overrides: BbSurfaceOverrides(
        hero1: Color(0xFFF9FCFC),
        hero2: Color(0xFFE1EFF0),
        insight1: Color(0xFFF7FBFC),
        insight2: Color(0xFFE0EDF2),
        support: Color(0xFFEDF5F7),
        utility: Color(0xFFF5FAFB),
        icon: Color(0xFFD4E9E6),
        kpi1: Color(0xFFF5FAFC),
        kpi2: Color(0xFFDBE7EF),
        kpiIcon: Color(0xFFDBE9EF),
      ),
    ),
  };
}
