import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../design/app_typography.dart';
import '../design/design_tokens.dart';
import 'user_avatar.dart';

class _BbCanvasShellScope extends InheritedWidget {
  const _BbCanvasShellScope({required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BbCanvasShellScope>() != null;

  @override
  bool updateShouldNotify(covariant _BbCanvasShellScope oldWidget) => false;
}

/// Variant 1 — Canvas: Cool Luminous App Canvas & Desktop Mobile-Preview Shell.
///
/// Calibrated for 360, 390, and 430 logical-pixel mobile widths; centers inside
/// `#E2EEF6 -> #DDE9F2` surround on desktop without global scaling or backdrop blur.
/// Automatically skips nested framing when hosted inside an ancestor shell.
class BbCanvasShell extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  /// Optional page atmosphere (light mode only). `null` keeps the default
  /// cool canvas used by every existing caller.
  final BbPageRecipe? recipe;

  const BbCanvasShell({
    super.key,
    required this.child,
    this.maxWidth = BbSpacing.mobilePreviewMaxWidth,
    this.recipe,
  });

  @override
  Widget build(BuildContext context) {
    if (_BbCanvasShellScope.of(context)) {
      return child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final atmosphere = _atmosphereFor(context, recipe);

    return _BbCanvasShellScope(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWidePreview = constraints.maxWidth > maxWidth;

          final canvasContent = Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: isDark
                    ? const ColoredBox(color: BbColors.darkCanvas)
                    : IgnorePointer(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: atmosphere == null
                                ? const _CoolCanvasPainter()
                                : _PageAtmospherePainter(atmosphere),
                          ),
                        ),
                      ),
              ),
              child,
            ],
          );

          if (!isWidePreview) {
            return canvasContent;
          }

          return DecoratedBox(
            decoration: isDark
                ? const BoxDecoration(color: BbColors.darkCanvas)
                : const BoxDecoration(
                    gradient: BbMaterials.outerPreviewGradient,
                  ),
            child: Center(
              child: Container(
                constraints: BoxConstraints(maxWidth: maxWidth),
                decoration: BoxDecoration(
                  boxShadow: isDark ? const [] : BbShadows.previewShell,
                ),
                foregroundDecoration: isDark
                    ? null
                    : BoxDecoration(
                        border: Border.symmetric(
                          vertical: BorderSide(
                            color: BbColors.white.withValues(alpha: 0.72),
                            width: 1,
                          ),
                        ),
                      ),
                clipBehavior: Clip.antiAlias,
                child: canvasContent,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CoolCanvasPainter extends CustomPainter {
  const _CoolCanvasPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final basePaint = Paint()
      ..shader = BbMaterials.appCanvasGradient.createShader(rect);
    canvas.drawRect(rect, basePaint);

    // radial-gradient(ellipse 92% 40% at 14% 0%, rgba(255,255,255,.86) 0%, transparent 68%)
    canvas.save();
    canvas.translate(size.width * 0.14, 0);
    canvas.scale(size.width * 0.92, size.height * 0.40);
    final bloomPaint = Paint()
      ..shader = ui.Gradient.radial(
        Offset.zero,
        0.68,
        [BbColors.canvasBloom, BbColors.white.withValues(alpha: 0.0)],
        [0.0, 1.0],
      );
    canvas.drawCircle(Offset.zero, 0.68, bloomPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Page recipes are light-mode only; dark mode keeps default materials.
BbPageAtmosphere? _atmosphereFor(BuildContext context, BbPageRecipe? recipe) =>
    Theme.of(context).brightness == Brightness.dark
    ? null
    : BbPageAtmosphere.of(recipe);

/// Paints one CSS-style radial light: farthest-corner ellipse at
/// ([Size.width]*cx, [Size.height]*cy), [color] fading to transparent at [fade].
void _paintBloom(Canvas canvas, Size size, BbRadialLight light) {
  final rx = math.sqrt2 * math.max(light.cx, 1 - light.cx) * size.width;
  final ry = math.sqrt2 * math.max(light.cy, 1 - light.cy) * size.height;
  if (rx <= 0 || ry <= 0) return;
  canvas.save();
  canvas.translate(size.width * light.cx, size.height * light.cy);
  canvas.scale(rx, ry);
  canvas.drawCircle(
    Offset.zero,
    1,
    Paint()
      ..shader = ui.Gradient.radial(
        Offset.zero,
        1,
        [light.color, light.color.withValues(alpha: 0.0)],
        [0.0, light.fade],
      ),
  );
  canvas.restore();
}

/// Strokes a rotated ellipse whose CSS border sits inside [box].
void _paintEllipseArc(
  Canvas canvas,
  Rect box,
  double borderWidth,
  Color color,
  double rotationDeg,
) {
  canvas.save();
  canvas.translate(box.center.dx, box.center.dy);
  canvas.rotate(rotationDeg * math.pi / 180);
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset.zero,
      width: box.width - borderWidth,
      height: box.height - borderWidth,
    ),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth
      ..color = color,
  );
  canvas.restore();
}

/// Static page atmosphere: 160deg canvas, radial lights (CSS order, first
/// frontmost), optional ribbon, bottom veil. No animation, no blur.
class _PageAtmospherePainter extends CustomPainter {
  final BbPageAtmosphere atmosphere;
  const _PageAtmospherePainter(this.atmosphere);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()..shader = atmosphere.canvasGradient.createShader(rect),
    );
    for (final light in atmosphere.lights.reversed) {
      _paintBloom(canvas, size, light);
    }
    final ribbon = atmosphere.ribbon;
    if (ribbon != null) {
      canvas.save();
      canvas.clipRect(rect);
      _paintEllipseArc(
        canvas,
        Rect.fromLTWH(
          size.width * ribbon.leftFactor,
          size.height * ribbon.topFactor,
          size.width * ribbon.widthFactor,
          ribbon.height,
        ),
        ribbon.borderWidth,
        BbColors.white.withValues(alpha: ribbon.opacity),
        ribbon.rotationDeg,
      );
      canvas.restore();
    }
    _paintBloom(canvas, size, BbPageAtmosphere.bottomVeil);
  }

  @override
  bool shouldRepaint(covariant _PageAtmospherePainter oldDelegate) =>
      !identical(oldDelegate.atmosphere, atmosphere);
}

/// Recipe-driven signature base: 135deg surface1→surface2, white upper-left
/// bloom, surface3 lower-right bloom, two optical arcs. Static vector paint.
class _RecipeSignaturePainter extends CustomPainter {
  final BbPageAtmosphere atmosphere;
  const _RecipeSignaturePainter(this.atmosphere);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [atmosphere.surface1, atmosphere.surface2],
        ).createShader(rect),
    );
    _paintBloom(
      canvas,
      size,
      BbRadialLight(0.0, 0.0, const Color(0xD9FFFFFF), 0.68),
    );
    _paintBloom(
      canvas,
      size,
      BbRadialLight(1.0, 1.0, atmosphere.surface3, 0.70),
    );
    canvas.save();
    canvas.clipRect(rect);
    final w = size.width;
    final h = size.height;
    _paintEllipseArc(
      canvas,
      Rect.fromLTWH(w * 0.29, h * 0.06, w * 1.35, h * 1.95),
      atmosphere.arc1Border,
      BbColors.white.withValues(alpha: 0.22 * atmosphere.arc1Opacity),
      -32,
    );
    _paintEllipseArc(
      canvas,
      Rect.fromLTWH(w * 0.47, h * 0.32, w * 1.35, h * 1.95),
      atmosphere.arc2Border,
      BbColors.white.withValues(alpha: 0.22 * atmosphere.arc2Opacity),
      -32,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RecipeSignaturePainter oldDelegate) =>
      !identical(oldDelegate.atmosphere, atmosphere);
}

/// Static two-layer gradient + optional radial blooms painter.
class _BloomGradientPainter extends CustomPainter {
  final Gradient gradient;
  final List<BbRadialLight> blooms;
  const _BloomGradientPainter(this.gradient, this.blooms);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));
    for (final b in blooms) {
      _paintBloom(canvas, size, b);
    }
  }

  @override
  bool shouldRepaint(covariant _BloomGradientPainter oldDelegate) =>
      oldDelegate.gradient != gradient || oldDelegate.blooms != blooms;
}

/// Shared shell for recipe-tinted rounded surfaces (gradient + blooms + edge).
class _RecipeGradientBox extends StatelessWidget {
  final Gradient gradient;
  final List<BbRadialLight> blooms;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final Color borderColor;
  final List<BoxShadow> shadows;
  final VoidCallback? onTap;
  final Widget child;

  const _RecipeGradientBox({
    required this.gradient,
    required this.blooms,
    required this.borderRadius,
    required this.padding,
    required this.borderColor,
    required this.shadows,
    required this.child,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    Widget content = Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _BloomGradientPainter(gradient, blooms),
              ),
            ),
          ),
        ),
        Padding(padding: padding, child: child),
      ],
    );
    content = ClipRRect(borderRadius: radius, child: content);
    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(onTap: onTap, borderRadius: radius, child: content),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: borderColor, width: 1),
        boxShadow: shadows,
      ),
      child: content,
    );
  }
}

/// Wallet-recipe stage glow (ambient A, fading at 70%, ellipse at 45% 75%
/// inside inset 12% 6% 0). Static paint behind [child]; no-op without a
/// `stageGlow` in the recipe.
class BbStageGlow extends StatelessWidget {
  final BbPageRecipe recipe;
  final Widget child;
  const BbStageGlow({super.key, required this.recipe, required this.child});

  @override
  Widget build(BuildContext context) {
    final glow = _atmosphereFor(context, recipe)?.stageGlow;
    if (glow == null || Theme.of(context).brightness == Brightness.dark) {
      return child;
    }
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: FractionallySizedBox(
              widthFactor: 0.88,
              heightFactor: 0.88,
              alignment: Alignment.bottomCenter,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _BloomGradientPainter(
                    const LinearGradient(
                      colors: [Color(0x00FFFFFF), Color(0x00FFFFFF)],
                    ),
                    [glow],
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Which recipe override pair a [RecipeHeroSurface] uses.
enum BbRecipeHeroTone { hero, kpi }

/// Profile identity hero / Finance second KPI: white top-left bloom +
/// 145deg gradient from the recipe's override pair. Requires a recipe with
/// overrides (Profile, Finance); otherwise falls back to a plain glass box.
class RecipeHeroSurface extends StatelessWidget {
  final BbPageRecipe recipe;
  final BbRecipeHeroTone tone;
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const RecipeHeroSurface({
    super.key,
    required this.recipe,
    required this.child,
    this.tone = BbRecipeHeroTone.hero,
    this.borderRadius = BbRadii.card,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final atmosphere = _atmosphereFor(context, recipe);
    final o = atmosphere?.overrides;
    if (atmosphere == null || o == null) {
      return SupportingGlassSurface(
        borderRadius: borderRadius,
        padding: padding,
        onTap: onTap,
        child: child,
      );
    }
    final isHero = tone == BbRecipeHeroTone.hero;
    return _RecipeGradientBox(
      gradient: LinearGradient(
        // CSS 145deg: (sin, -cos) = (0.574, 0.819)
        begin: const Alignment(-0.574, -0.819),
        end: const Alignment(0.574, 0.819),
        colors: isHero ? [o.hero1, o.hero2] : [o.kpi1, o.kpi2],
      ),
      blooms: [
        BbRadialLight(
          0,
          0,
          isHero ? const Color(0xEEFFFFFF) : const Color(0xD9FFFFFF),
          isHero ? o.heroBloomFade : 0.70,
        ),
      ],
      borderRadius: borderRadius,
      padding: padding,
      borderColor: BbColors.white.withValues(alpha: 0.86),
      shadows: const [
        BoxShadow(
          color: Color(0x24527F95),
          blurRadius: 21,
          spreadRadius: -7,
          offset: Offset(0, 9),
        ),
      ],
      onTap: onTap,
      child: child,
    );
  }
}

/// Variant 2 — Signature Luminous Glass: Canonical 7-layer focal surface.
///
/// Exact normative recipe from `PREMIUM_SOFT_GLASS_UI.md`:
/// Exterior cool shadow -> 5-stop 132deg base -> lower-right depth ->
/// upper-left bloom -> 2 vector luminous ribbons -> optional embedded chart ->
/// asymmetric luminous edge highlight -> interactive foreground.
class LuminousSignatureCard extends StatelessWidget {
  final Widget child;
  final Widget? chartLayer;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final double chartHeight;
  final double chartHorizontalInset;
  final double chartBottomInset;
  final double borderRadius;
  final BbAmbientAccent? ambientAccent;

  /// Optional page recipe: swaps the base for the recipe's surface1/2/3 aqua
  /// signature stops. `null` keeps the approved default signature recipe.
  final BbPageRecipe? recipe;

  const LuminousSignatureCard({
    super.key,
    required this.child,
    this.chartLayer,
    this.padding,
    this.onTap,
    this.chartHeight = 76,
    this.chartHorizontalInset = 14,
    this.chartBottomInset = 10,
    this.borderRadius = BbRadii.signatureCard,
    this.ambientAccent,
    this.recipe,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final atmosphere = _atmosphereFor(context, recipe);
    final ambient = ambientAccent != null
        ? BbAmbientSpec.resolve(ambientAccent!)
        : null;
    final resolvedPadding =
        padding ??
        (chartLayer != null
            ? const EdgeInsets.fromLTRB(18, 17, 18, 72)
            : const EdgeInsets.all(18));

    final cardStack = Stack(
      children: [
        // L1a + L1b + L2 + L3: Static luminous surface & sweeping ribbons
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: atmosphere == null
                    ? _SignatureSurfacePainter(ambientSpec: ambient)
                    : _RecipeSignaturePainter(atmosphere),
              ),
            ),
          ),
        ),

        // L4: Contextual low-opacity data visualization anchored near bottom
        if (chartLayer != null)
          Positioned(
            left: chartHorizontalInset,
            right: chartHorizontalInset,
            bottom: chartBottomInset,
            height: chartHeight,
            child: IgnorePointer(child: chartLayer!),
          ),

        // L5: Asymmetric luminous edge highlights
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _SignatureEdgePainter(borderRadius: borderRadius),
            ),
          ),
        ),

        // L6: Crisp foreground typography & controls
        Padding(padding: resolvedPadding, child: child),
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: BbColors.signatureFallback,
        borderRadius: radius,
        boxShadow: BbShadows.card,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: onTap == null
            ? cardStack
            : Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: radius,
                  child: cardStack,
                ),
              ),
      ),
    );
  }
}

class _SignatureSurfacePainter extends CustomPainter {
  final BbAmbientSpec? ambientSpec;

  const _SignatureSurfacePainter({this.ambientSpec});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final rect = Offset.zero & size;

    // L1a: 132deg 5-stop aqua-mint glass base
    final basePaint = Paint()
      ..shader = BbMaterials.signatureBaseGradient.createShader(rect);
    canvas.drawRect(rect, basePaint);

    // Optional restrained localized ambient accent lighting (used by Wallet summary)
    if (ambientSpec != null) {
      canvas.save();
      canvas.translate(w * 0.86, h * 0.16);
      canvas.scale(w * 0.65, h * 0.78);
      canvas.drawCircle(
        Offset.zero,
        0.75,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            0.75,
            [
              ambientSpec!.primaryBloom.withValues(alpha: 0.44),
              ambientSpec!.primaryBloom.withValues(alpha: 0.0),
            ],
            const [0.0, 1.0],
          ),
      );
      canvas.restore();
    }

    // L1b: Subtle lower-right cool sub-surface depth (84% x 55% at 98%, 100%)
    canvas.save();
    canvas.translate(w * 0.98, h * 1.00);
    canvas.scale(w * 0.84, h * 0.55);
    final depthPaint = Paint()
      ..shader = ui.Gradient.radial(
        Offset.zero,
        0.85,
        [BbColors.sigDepthCool, BbColors.sigDepthCool.withValues(alpha: 0.0)],
        [0.0, 1.0],
      );
    canvas.drawCircle(Offset.zero, 0.85, depthPaint);
    canvas.restore();

    // L2: Broad upper-left atmospheric light bloom (115% x 100% at 3%, -8%)
    canvas.save();
    canvas.translate(w * 0.03, h * -0.08);
    canvas.scale(w * 1.15, h * 1.00);
    final bloomPaint = Paint()
      ..shader = ui.Gradient.radial(
        Offset.zero,
        0.78,
        [
          BbColors.sigBloomEdge,
          BbColors.sigBloomMid,
          BbColors.sigBloomOuter,
          BbColors.white.withValues(alpha: 0.0),
        ],
        [0.0, 0.32 / 0.78, 0.58 / 0.78, 1.0],
      );
    canvas.drawCircle(Offset.zero, 0.78, bloomPaint);
    canvas.restore();

    // L3: Exact SVG luminous ribbons scaled cleanly from 366x249 viewBox
    canvas.save();
    canvas.scale(w / 366.0, h / 249.0);

    final ribbon1 = Path()
      ..moveTo(78, 249)
      ..cubicTo(145, 140, 242, 49, 366, 25)
      ..lineTo(366, 64)
      ..cubicTo(253, 83, 177, 173, 132, 249)
      ..close();
    final ribbon1Paint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 249),
        const Offset(366, 0),
        [
          BbColors.sigRibbonPrimary.withValues(alpha: 0.0),
          BbColors.sigRibbonPrimary.withValues(alpha: 0.09),
          BbColors.sigRibbonPrimary.withValues(alpha: 0.31),
        ],
        const [0.0, 0.52, 1.0],
      );
    canvas.drawPath(ribbon1, ribbon1Paint);

    final ribbon2 = Path()
      ..moveTo(168, 249)
      ..cubicTo(226, 152, 296, 104, 366, 90)
      ..lineTo(366, 115)
      ..cubicTo(294, 140, 252, 191, 217, 249)
      ..close();
    final ribbon2Paint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 249),
        const Offset(366, 0),
        [
          BbColors.sigRibbonSecondary.withValues(alpha: 0.0),
          BbColors.sigRibbonSecondary.withValues(alpha: 0.12),
        ],
      );
    canvas.drawPath(ribbon2, ribbon2Paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SignatureSurfacePainter oldDelegate) =>
      oldDelegate.ambientSpec?.accent != ambientSpec?.accent;
}

class _SignatureEdgePainter extends CustomPainter {
  final double borderRadius;
  const _SignatureEdgePainter({required this.borderRadius});

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1),
      Radius.circular(borderRadius),
    );
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..shader = BbMaterials.signatureEdgeGradient.createShader(
        Offset.zero & size,
      );
    canvas.drawRRect(rrect, edgePaint);

    final innerRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(1.5, 1.5, size.width - 3, size.height - 3),
      Radius.circular((borderRadius - 1).clamp(4, borderRadius)),
    );
    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [BbColors.sigEdgeInnerTop, BbColors.sigEdgeInnerBottom],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(innerRRect, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _SignatureEdgePainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius;
}

/// Variant 3 — Utility Glass: Translucent capsules, group headers & utility controls.
class UtilityGlassSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Color? borderColor;
  final List<BoxShadow>? shadows;
  final VoidCallback? onTap;

  /// Optional recipe: uses the Profile/Finance `utility` row tint (140deg).
  /// Recipes without overrides, and an explicit [color], keep the default.
  final BbPageRecipe? recipe;

  const UtilityGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = BbRadii.pill,
    this.padding,
    this.color,
    this.borderColor,
    this.shadows,
    this.onTap,
    this.recipe,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final o = color == null ? _atmosphereFor(context, recipe)?.overrides : null;
    final box = Container(
      decoration: BoxDecoration(
        color: o == null ? (color ?? BbColors.glassUi) : null,
        gradient: o == null
            ? null
            : LinearGradient(
                // CSS 140deg: (sin, -cos) = (0.643, 0.766)
                begin: const Alignment(-0.643, -0.766),
                end: const Alignment(0.643, 0.766),
                colors: [const Color(0xEDFCFEFE), o.utility],
              ),
        borderRadius: radius,
        border: Border.all(
          color: o == null
              ? (borderColor ?? BbColors.glassBorder)
              : (borderColor ?? const Color(0xECFFFFFF)),
          width: 1,
        ),
        boxShadow: shadows ?? BbShadows.ui,
      ),
      padding: padding,
      child: child,
    );

    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, borderRadius: radius, child: box),
    );
  }
}

/// Variant 4 — Supporting Surface: Quiet tonal separation for drawers & secondary blocks.
class SupportingGlassSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Optional recipe: 135deg `#FBFDFED9` → recipe support tint
  /// (override `support`, else surface2 25% mixed into `#F9FCFE`).
  final BbPageRecipe? recipe;

  const SupportingGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 14,
    this.padding = const EdgeInsets.fromLTRB(13, 10, 13, 12),
    this.onTap,
    this.recipe,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final atmosphere = _atmosphereFor(context, recipe);
    final inner = Container(
      decoration: BoxDecoration(
        color: atmosphere == null ? BbColors.glassUi : null,
        gradient: atmosphere == null
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  atmosphere.overrides != null
                      ? const Color(0xEAFCFEFE)
                      : const Color(0xD9FBFDFE),
                  atmosphere.overrides?.support ??
                      Color.lerp(
                        const Color(0xFFF9FCFE),
                        atmosphere.surface2,
                        0.25,
                      )!,
                ],
              ),
        borderRadius: radius,
        border: Border.all(color: BbColors.glassBorder, width: 1),
        boxShadow: BbShadows.supporting,
      ),
      padding: padding,
      child: child,
    );

    if (onTap == null) return inner;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, borderRadius: radius, child: inner),
    );
  }
}

/// Variant 5 — Insight Surface: Restrained tonal gradient without signature ribbons.
class InsightSurface extends StatelessWidget {
  final Widget child;
  final bool useLavender;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Optional recipe. With overrides (Profile/Finance): white top-left bloom +
  /// 145deg insight1→insight2. Otherwise 145deg `#F9FCFE`→surface3 with a
  /// white upper-right bloom. `null` keeps the default aqua/lavender gradient.
  final BbPageRecipe? recipe;

  const InsightSurface({
    super.key,
    required this.child,
    this.useLavender = false,
    this.borderRadius = BbRadii.card,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.recipe,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final atmosphere = _atmosphereFor(context, recipe);

    if (atmosphere != null) {
      final o = atmosphere.overrides;
      return _RecipeGradientBox(
        gradient: LinearGradient(
          begin: const Alignment(-0.574, -0.819),
          end: const Alignment(0.574, 0.819),
          colors: o != null
              ? [o.insight1, o.insight2]
              : [const Color(0xFFF9FCFE), atmosphere.surface3],
        ),
        blooms: [
          o != null
              ? const BbRadialLight(0, 0, Color(0xD9FFFFFF), 0.70)
              : const BbRadialLight(1, 0, Color(0x8FFFFFFF), 0.65),
        ],
        borderRadius: borderRadius,
        padding: padding,
        borderColor: BbColors.glassBorderSubtle,
        shadows: BbShadows.ui,
        onTap: onTap,
        child: child,
      );
    }

    final box = Ink(
      decoration: BoxDecoration(
        gradient: useLavender
            ? BbMaterials.insightLavenderGradient
            : BbMaterials.insightAquaGradient,
        borderRadius: radius,
        border: Border.all(color: BbColors.glassBorderSubtle, width: 1),
        boxShadow: BbShadows.ui,
      ),
      child: Padding(padding: padding, child: child),
    );

    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, borderRadius: radius, child: box),
    );
  }
}

/// Variant 6 — Archive Surface: Localized warm history surface ONLY (`#EEECE6`).
class ArchiveHeaderSurface extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;

  const ArchiveHeaderSurface({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(BbRadii.historyHeader);
    return Material(
      color: BbColors.historyBg,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: BbColors.historyBorder, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: BbColors.historyHoverBg,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: child,
        ),
      ),
    );
  }
}

/// Variant 7 — Popup Surface: Elevated cool popover / menu / modal card (`#F9FCFE`).
class PopupGlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const PopupGlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.borderRadius = BbRadii.popup,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: BbColors.popupBg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: BbColors.popupBorder, width: 1),
        boxShadow: BbShadows.popup,
      ),
      padding: padding,
      child: child,
    );
  }
}

/// Signature Budget&Buddy Emerald Leaf Mark matching the canonical HTML SVG.
class BbLeafMark extends StatelessWidget {
  final double size;
  const BbLeafMark({super.key, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: const RepaintBoundary(child: CustomPaint(painter: _LeafPainter())),
    );
  }
}

class _LeafPainter extends CustomPainter {
  const _LeafPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    final leafBase = Path()
      ..moveTo(3, 20)
      ..cubicTo(-1, 6, 11, 2, 21, 3)
      ..cubicTo(21, 14, 15, 22, 3, 20)
      ..close();
    canvas.drawPath(leafBase, Paint()..color = BbColors.emeraldActive);

    final leafSheen = Path()
      ..moveTo(4, 19)
      ..cubicTo(6, 10, 13, 6, 20, 4)
      ..cubicTo(19, 12, 14, 18, 4, 19)
      ..close();
    canvas.drawPath(
      leafSheen,
      Paint()..color = BbColors.incomeAccent.withValues(alpha: 0.35),
    );

    final veinPaint = Paint()
      ..color = BbColors.cardS0
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawLine(const Offset(3, 21), const Offset(18, 6), veinPaint);
    canvas.drawLine(const Offset(11, 13), const Offset(11, 7), veinPaint);
    canvas.drawLine(const Offset(11, 13), const Offset(17, 13), veinPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Canonical 36x36 visual utility button with a non-overlapping 44x44 touch target.
class BbUtilityCircleButton extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;
  final bool showDot;
  final bool soft;

  /// Optional server-confirmed avatar shown in place of [icon] (same 36 dp
  /// circle, so the header geometry is unchanged). Falls back to [icon].
  final String? avatarUrl;

  const BbUtilityCircleButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    this.onTap,
    this.showDot = false,
    this.soft = false,
    this.avatarUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: soft ? BbColors.glassUiSoft : BbColors.glassUi,
                      border: Border.all(
                        color: soft
                            ? BbColors.glassBorderSubtle
                            : BbColors.glassBorder,
                        width: 1,
                      ),
                      boxShadow: BbShadows.ui,
                    ),
                    child: UserAvatar.isDisplayable(avatarUrl)
                        ? UserAvatar(
                            avatarUrl: avatarUrl,
                            size: 34,
                            fallback: Icon(
                              icon,
                              size: 18.5,
                              color: BbColors.utilityIcon,
                            ),
                          )
                        : Icon(icon, size: 18.5, color: BbColors.utilityIcon),
                  ),
                  if (showDot)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: BbColors.notifyDot,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: BbColors.canvasTop,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Top Brand Row shared across Cool Luminous pages: Leaf + Georgia Wordmark + Utility Buttons.
class BbLuminousTopBar extends StatelessWidget {
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onProfileTap;
  final int unreadCount;
  final bool isCompact;

  const BbLuminousTopBar({
    super.key,
    this.onNotificationsTap,
    this.onProfileTap,
    this.unreadCount = 0,
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BbLeafMark(size: 24),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'Budget&Buddy',
                  style: BbTypography.brand(
                    size: isCompact ? 18.5 : 19.5,
                    // Wordmark stays readable on the dark canvas (live smoke).
                    color: Theme.of(context).brightness == Brightness.dark
                        ? BbColors.darkInk
                        : BbColors.brand,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        BbUtilityCircleButton(
          icon: Icons.notifications_none_rounded,
          semanticLabel: unreadCount > 0
              ? 'Thông báo, $unreadCount chưa đọc'
              : 'Thông báo',
          onTap: onNotificationsTap,
          showDot: unreadCount > 0,
          soft: true,
        ),
        BbUtilityCircleButton(
          icon: Icons.person_outline_rounded,
          semanticLabel: 'Hồ sơ cá nhân',
          onTap: onProfileTap,
        ),
      ],
    );
  }
}

/// Variant 8 (P3.1) — Contextual Aurora Glass: Static frosted surface infused with
/// a restrained [BbAmbientAccent] (`aqua`, `lavender`, `pearl`, `aurora`).
class ContextualAuroraSurface extends StatelessWidget {
  final Widget child;
  final BbAmbientAccent accent;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final bool showSheen;
  final VoidCallback? onTap;

  const ContextualAuroraSurface({
    super.key,
    required this.child,
    this.accent = BbAmbientAccent.aurora,
    this.borderRadius = BbRadii.card,
    this.padding = const EdgeInsets.all(16),
    this.showSheen = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final spec = BbAmbientSpec.resolve(accent);
    final radius = BorderRadius.circular(borderRadius);
    final inner = Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _ContextualAuroraPainter(
                  spec: spec,
                  showSheen: showSheen,
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: spec.borderTint, width: 1.0),
              ),
            ),
          ),
        ),
        Padding(padding: padding, child: child),
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: BbColors.glassUiStrong,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: spec.shadowTint,
            blurRadius: 16,
            spreadRadius: -3,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: onTap == null
            ? inner
            : Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: radius,
                  child: inner,
                ),
              ),
      ),
    );
  }
}

class _ContextualAuroraPainter extends CustomPainter {
  final BbAmbientSpec spec;
  final bool showSheen;

  const _ContextualAuroraPainter({required this.spec, required this.showSheen});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    // Restrained surface veil gradient
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BbColors.white.withValues(alpha: 0.92), spec.veilTint],
        ).createShader(Offset.zero & size),
    );

    // Upper-left localized chromatic bloom
    canvas.save();
    canvas.translate(w * 0.14, h * 0.08);
    canvas.scale(w * 0.92, h * 0.92);
    canvas.drawCircle(
      Offset.zero,
      0.75,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          0.75,
          [spec.primaryBloom, spec.primaryBloom.withValues(alpha: 0.0)],
          const [0.0, 1.0],
        ),
    );
    canvas.restore();

    // Secondary opposing corner depth accent
    canvas.save();
    canvas.translate(w * 0.90, h * 0.92);
    canvas.scale(w * 0.72, h * 0.72);
    canvas.drawCircle(
      Offset.zero,
      0.78,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          0.78,
          [spec.secondaryBloom, spec.secondaryBloom.withValues(alpha: 0.0)],
          const [0.0, 1.0],
        ),
    );
    canvas.restore();

    if (showSheen) {
      final sheenPath = Path()
        ..moveTo(w * 0.12, h)
        ..cubicTo(w * 0.34, h * 0.56, w * 0.62, h * 0.24, w, h * 0.14)
        ..lineTo(w, h * 0.34)
        ..cubicTo(w * 0.66, h * 0.44, w * 0.42, h * 0.72, w * 0.24, h)
        ..close();
      canvas.drawPath(
        sheenPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [spec.edgeTint.withValues(alpha: 0.0), spec.edgeTint],
          ).createShader(Offset.zero & size),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ContextualAuroraPainter oldDelegate) =>
      oldDelegate.spec.accent != spec.accent ||
      oldDelegate.showSheen != showSheen;
}

/// Inherited material specification exposed by [FinancialCardSurface] so nested
/// badges, chips, and secondary labels read surface-aware foreground tokens.
class BbFinancialCardScope extends InheritedWidget {
  final BbFinancialCardSpec spec;

  const BbFinancialCardScope({
    super.key,
    required this.spec,
    required super.child,
  });

  static BbFinancialCardSpec? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BbFinancialCardScope>()?.spec;

  @override
  bool updateShouldNotify(covariant BbFinancialCardScope oldWidget) =>
      oldWidget.spec.material != spec.material;
}

/// Variant 9 (P3.1) — Financial Card Surface: Layered directional card surface
/// supporting [BbCardMaterial] (`Emerald Obsidian`, `Lavender Titanium`,
/// `Glacier Platinum`, `Savings Pearl`) with optional [BbAmbientAccent] tint.
class FinancialCardSurface extends StatelessWidget {
  final Widget child;
  final BbCardMaterial material;
  final BbAmbientAccent? ambientAccent;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const FinancialCardSurface({
    super.key,
    required this.child,
    this.material = BbCardMaterial.glacierPlatinum,
    this.ambientAccent,
    this.borderRadius = BbRadii.signatureCard,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final spec = BbFinancialCardSpec.resolve(material);
    final ambient = ambientAccent != null
        ? BbAmbientSpec.resolve(ambientAccent!)
        : null;
    final radius = BorderRadius.circular(borderRadius);

    final layeredBody = Stack(
      children: [
        // L1-L3: Directional gradient, specular highlight, depth, and satin sheen
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _FinancialCardPainter(spec: spec, ambient: ambient),
              ),
            ),
          ),
        ),
        // L4: Outer gradient rim + inner front/mid/back bevel hairline
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _FinancialCardEdgePainter(
                spec: spec,
                borderRadius: borderRadius,
              ),
            ),
          ),
        ),
        // L5: Surface-aware foreground context & padding
        Padding(
          padding: padding,
          child: BbSurfaceTheme(
            isDarkSurface: spec.isDarkSurface,
            child: BbFinancialCardScope(
              spec: spec,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: spec.primaryInk),
                child: IconTheme.merge(
                  data: IconThemeData(color: spec.primaryInk),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: spec.fallbackColor,
        borderRadius: radius,
        boxShadow: spec.shadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: onTap == null
            ? layeredBody
            : Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: radius,
                  child: layeredBody,
                ),
              ),
      ),
    );
  }
}

class _FinancialCardPainter extends CustomPainter {
  final BbFinancialCardSpec spec;
  final BbAmbientSpec? ambient;

  const _FinancialCardPainter({required this.spec, this.ambient});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final rect = Offset.zero & size;

    // Directional 132deg multi-stop base material
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.743, -0.669),
          end: const Alignment(0.743, 0.669),
          colors: spec.baseColors,
          stops: spec.baseStops,
        ).createShader(rect),
    );

    // Subtle lower-right sub-surface depth
    canvas.save();
    canvas.translate(w * 0.94, h * 0.98);
    canvas.scale(w * 0.85, h * 0.65);
    canvas.drawCircle(
      Offset.zero,
      0.85,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          0.85,
          [spec.secondaryDepth, spec.secondaryDepth.withValues(alpha: 0.0)],
          const [0.0, 1.0],
        ),
    );
    canvas.restore();

    // Directional upper-left illumination bloom
    canvas.save();
    canvas.translate(w * 0.06, h * -0.06);
    canvas.scale(w * 0.92, h * 0.88);
    canvas.drawCircle(
      Offset.zero,
      0.84,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          0.84,
          [
            spec.specularHighlight,
            spec.specularHighlight.withValues(alpha: 0.0),
          ],
          const [0.0, 1.0],
        ),
    );
    canvas.restore();

    // Optional restrained ambient accent infusion
    if (ambient != null) {
      canvas.save();
      canvas.translate(w * 0.82, h * 0.16);
      canvas.scale(w * 0.70, h * 0.70);
      canvas.drawCircle(
        Offset.zero,
        0.75,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            0.75,
            [
              ambient!.primaryBloom.withValues(
                alpha: spec.isDarkSurface ? 0.16 : 0.42,
              ),
              ambient!.primaryBloom.withValues(alpha: 0.0),
            ],
            const [0.0, 1.0],
          ),
      );
      canvas.restore();
    }

    // Sub-surface curved optical pocket + concentric financial linework
    final pocketPath = Path()
      ..moveTo(w * 0.28, h)
      ..cubicTo(w * 0.44, h * 0.56, w * 0.70, h * 0.28, w, h * 0.22)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      pocketPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.pocketTint.withValues(alpha: 0.06), spec.pocketTint],
        ).createShader(rect),
    );

    // Subtle concentric orbital circles nestled inside the lower-right optical pocket
    final ringCenter = Offset(w * 0.79, h * 0.78);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.95
      ..color = spec.lineworkColor;
    for (final factor in [0.16, 0.25, 0.34, 0.43]) {
      canvas.drawCircle(ringCenter, h * factor, ringPaint);
    }

    // Delicate luminous caustic arc tracing the upper boundary of the tonal pocket
    final pocketArc = Path()
      ..moveTo(w * 0.28, h)
      ..cubicTo(w * 0.44, h * 0.56, w * 0.70, h * 0.28, w, h * 0.22);
    canvas.drawPath(
      pocketArc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [
            spec.sweepCore.withValues(alpha: 0.0),
            spec.sweepCore.withValues(alpha: 0.48),
            spec.sweepCore.withValues(alpha: 0.16),
          ],
          stops: const [0.0, 0.65, 1.0],
        ).createShader(rect),
    );

    // Feathered diagonal reflective metallic sweep angled toward upper-right corner
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.34, -0.88),
          end: const Alignment(0.50, 0.98),
          colors: [
            spec.sweepCore.withValues(alpha: 0.0),
            spec.secondaryRibbon.withValues(alpha: 0.24),
            spec.ribbonSheen.withValues(alpha: 0.58),
            spec.sweepCore,
            spec.ribbonSheen.withValues(alpha: 0.44),
            spec.secondaryRibbon.withValues(alpha: 0.14),
            spec.sweepCore.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.31, 0.44, 0.51, 0.58, 0.69, 1.0],
        ).createShader(rect),
    );

    // Localized upper-right specular core flare where the reflective beam meets the rim
    canvas.save();
    canvas.translate(w * 0.92, h * 0.04);
    canvas.scale(w * 0.34, h * 0.40);
    canvas.drawCircle(
      Offset.zero,
      0.85,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          0.85,
          [
            spec.sweepCore.withValues(alpha: spec.isDarkSurface ? 0.58 : 0.78),
            spec.sweepCore.withValues(alpha: 0.0),
          ],
          const [0.0, 1.0],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FinancialCardPainter oldDelegate) =>
      oldDelegate.spec.material != spec.material ||
      oldDelegate.ambient?.accent != ambient?.accent;
}

class _FinancialCardEdgePainter extends CustomPainter {
  final BbFinancialCardSpec spec;
  final double borderRadius;

  const _FinancialCardEdgePainter({
    required this.spec,
    required this.borderRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1),
      Radius.circular(borderRadius),
    );
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: spec.outerEdgeColors,
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Offset.zero & size),
    );

    final inner = RRect.fromRectAndRadius(
      Rect.fromLTWH(1.6, 1.6, size.width - 3.2, size.height - 3.2),
      Radius.circular((borderRadius - 1.1).clamp(4.0, borderRadius)),
    );
    canvas.drawRRect(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [spec.innerTopHairline, spec.innerBottomHairline],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _FinancialCardEdgePainter oldDelegate) =>
      oldDelegate.spec.material != spec.material ||
      oldDelegate.borderRadius != borderRadius;
}

/// Realistic metallic EMV smart-chip graphic for physical bank & credit cards.
class BbEmvChipGraphic extends StatelessWidget {
  final Color baseColor;
  final double width;
  final double height;

  const BbEmvChipGraphic({
    super.key,
    this.baseColor = const Color(0xFFE5C787),
    this.width = 34,
    this.height = 24,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: RepaintBoundary(
        child: CustomPaint(painter: _EmvChipPainter(baseColor: baseColor)),
      ),
    );
  }
}

class _EmvChipPainter extends CustomPainter {
  final Color baseColor;
  const _EmvChipPainter({required this.baseColor});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(5.5));
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(baseColor, BbColors.white, 0.25)!,
            baseColor,
            Color.lerp(baseColor, const Color(0xFF9C7B38), 0.28)!,
          ],
        ).createShader(rect),
    );

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = const Color(0x524A3410);

    canvas.drawRRect(rrect, linePaint);

    // Vertical & horizontal contact pad grooves
    final w = size.width;
    final h = size.height;
    canvas.drawLine(Offset(w * 0.34, 1), Offset(w * 0.34, h - 1), linePaint);
    canvas.drawLine(Offset(w * 0.66, 1), Offset(w * 0.66, h - 1), linePaint);
    canvas.drawLine(Offset(1, h * 0.35), Offset(w * 0.34, h * 0.35), linePaint);
    canvas.drawLine(Offset(1, h * 0.65), Offset(w * 0.34, h * 0.65), linePaint);
    canvas.drawLine(
      Offset(w * 0.66, h * 0.35),
      Offset(w - 1, h * 0.35),
      linePaint,
    );
    canvas.drawLine(
      Offset(w * 0.66, h * 0.65),
      Offset(w - 1, h * 0.65),
      linePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.34, h * 0.28, w * 0.32, h * 0.44),
        const Radius.circular(2.5),
      ),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _EmvChipPainter oldDelegate) =>
      oldDelegate.baseColor != baseColor;
}

/// Clean thin-stroke wallet symbol for digital wallets & savings accounts.
class BbWalletOutlineSymbol extends StatelessWidget {
  final Color color;
  final double width;
  final double height;

  const BbWalletOutlineSymbol({
    super.key,
    required this.color,
    this.width = 32,
    this.height = 23,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: RepaintBoundary(
        child: CustomPaint(painter: _WalletOutlinePainter(color: color)),
      ),
    );
  }
}

class _WalletOutlinePainter extends CustomPainter {
  final Color color;
  const _WalletOutlinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(1, 1.5, w - 4, h - 3),
        const Radius.circular(3.5),
      ),
      stroke,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.62, h * 0.31, w * 0.36, h * 0.38),
        const Radius.circular(2.0),
      ),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _WalletOutlinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Split-vein Budget&Buddy leaf watermark tinted for the hosting card surface.
class BbCardLeafWatermark extends StatelessWidget {
  final Color color;
  final double size;

  const BbCardLeafWatermark({super.key, required this.color, this.size = 28});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: RepaintBoundary(
        child: CustomPaint(painter: _CardLeafWatermarkPainter(color: color)),
      ),
    );
  }
}

class _CardLeafWatermarkPainter extends CustomPainter {
  final Color color;
  const _CardLeafWatermarkPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final leaf = Path()
      ..moveTo(w * 0.86, h * 0.10)
      ..cubicTo(w * 0.42, h * 0.12, w * 0.14, h * 0.42, w * 0.16, h * 0.84)
      ..cubicTo(w * 0.58, h * 0.86, w * 0.88, h * 0.56, w * 0.86, h * 0.10)
      ..close();

    canvas.drawPath(leaf, Paint()..color = color);

    final stemCut = Path()
      ..moveTo(w * 0.12, h * 0.88)
      ..quadraticBezierTo(w * 0.48, h * 0.56, w * 0.78, h * 0.20);
    canvas.drawPath(
      stemCut,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = BbColors.white.withValues(alpha: 0.78),
    );
  }

  @override
  bool shouldRepaint(covariant _CardLeafWatermarkPainter oldDelegate) =>
      oldDelegate.color != color;
}
