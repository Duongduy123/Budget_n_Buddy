import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../design/app_typography.dart';
import '../design/design_tokens.dart';

/// Deep forest hero card with a refined Golden Wave along the bottom-right.
class GoldenWaveCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double borderRadius;

  const GoldenWaveCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
    this.borderRadius = BbRadii.hero,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: BbColors.forestDeep.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    BbColors.forestLight,
                    BbColors.forest,
                    BbColors.forestDeep,
                  ],
                  stops: [0.0, 0.52, 1.0],
                ),
                border: Border.all(
                  color: BbColors.white.withValues(alpha: 0.16),
                  width: 1,
                ),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(painter: _GoldenWavePainter()),
                    ),
                  ),
                  Padding(
                    padding: padding,
                    child: BbSurfaceTheme(
                      isDarkSurface: true,
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(color: BbColors.onDarkPrimary),
                        child: IconTheme.merge(
                          data: const IconThemeData(
                            color: BbColors.onDarkPrimary,
                          ),
                          child: child,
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

class _GoldenWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Soft ambient warm gold bloom beneath the curve (kept away from top-left amount zone)
    final areaPath = Path()
      ..moveTo(w * 0.44, h)
      ..cubicTo(w * 0.62, h * 0.84, w * 0.72, h * 0.54, w, h * 0.34)
      ..lineTo(w, h)
      ..close();

    final glowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          BbColors.gold.withValues(alpha: 0.30),
          BbColors.peach.withValues(alpha: 0.10),
          BbColors.forestDeep.withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size)
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 12);

    canvas.drawPath(areaPath, glowPaint);

    // Subtle soft fill inside curve
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          BbColors.gold.withValues(alpha: 0.22),
          BbColors.gold.withValues(alpha: 0.04),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(areaPath, fillPaint);

    // Crisp luminous golden ridge line
    final curvePath = Path()
      ..moveTo(w * 0.44, h)
      ..cubicTo(w * 0.62, h * 0.84, w * 0.72, h * 0.54, w, h * 0.34);

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..shader = LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [
          BbColors.gold.withValues(alpha: 0.05),
          BbColors.gold.withValues(alpha: 0.78),
          BbColors.peach.withValues(alpha: 0.90),
        ],
      ).createShader(Offset.zero & size);

    canvas.drawPath(curvePath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Primary emerald gradient CTA button with restrained edge highlight and cool shadow.
class PrimaryForestButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? trailingIcon;
  final bool showGoldenSheen;
  final bool luminousSheen;
  final double height;

  const PrimaryForestButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.trailingIcon,
    this.showGoldenSheen = false,
    this.luminousSheen = false,
    this.height = 50,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;
    final gradientColors = enabled
        ? (luminousSheen
              ? const [
                  Color(0xFF217D70),
                  BbColors.emeraldActive,
                  BbColors.brand,
                ]
              : const [
                  Color(0xFF1A6D60),
                  BbColors.emeraldActive,
                  BbColors.brand,
                ])
        : [
            BbColors.muted.withValues(alpha: 0.45),
            BbColors.muted.withValues(alpha: 0.55),
          ];

    return SizedBox(
      width: double.infinity,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(BbRadii.cta),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: luminousSheen
                        ? const Color(0x2E064536)
                        : const Color(0x33064536),
                    blurRadius: luminousSheen ? 16 : 14,
                    spreadRadius: -2,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(BbRadii.cta),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: enabled ? onPressed : null,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(BbRadii.cta),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradientColors,
                    stops: enabled ? const [0.0, 0.48, 1.0] : null,
                  ),
                  border: Border.all(
                    color: enabled
                        ? BbColors.white.withValues(
                            alpha: luminousSheen ? 0.28 : 0.22,
                          )
                        : Colors.transparent,
                    width: 1,
                  ),
                ),
                child: Center(
                  child: isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation(BbColors.white),
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: BbTypography.label(
                                  size: 15,
                                  color: BbColors.white,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (trailingIcon != null) ...[
                              const SizedBox(width: 8),
                              Icon(
                                trailingIcon,
                                color: BbColors.white,
                                size: 18,
                              ),
                            ],
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
