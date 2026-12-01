import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'landscape_config.dart';
import 'landscape_time.dart';

/// Procedural CustomPainter for the time-adaptive Morning Ivory landscape.
///
/// Draws sky atmosphere, solar/lunar arc, minimal stars at night, and
/// three layered rolling hills fading smoothly into [fadeTarget].
class LivingLandscapePainter extends CustomPainter {
  final LandscapeConfig config;
  final double? sunProgress;
  final double moonProgress;
  final Color fadeTarget;
  final double phaseOffset;
  final bool featherTop;

  const LivingLandscapePainter({
    required this.config,
    required this.sunProgress,
    required this.moonProgress,
    required this.fadeTarget,
    this.phaseOffset = 0,
    this.featherTop = false,
  });

  static const List<({double x, double y, double r, bool sparkle})> _stars = [
    (x: 0.48, y: 0.16, r: 1.3, sparkle: false),
    (x: 0.57, y: 0.28, r: 1.1, sparkle: false),
    (x: 0.64, y: 0.13, r: 1.7, sparkle: true),
    (x: 0.72, y: 0.24, r: 1.2, sparkle: false),
    (x: 0.81, y: 0.14, r: 1.4, sparkle: false),
    (x: 0.89, y: 0.27, r: 1.6, sparkle: true),
    (x: 0.93, y: 0.17, r: 1.1, sparkle: false),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    _paintSkyWash(canvas, w, h);

    if (config.starOpacity > 0.01) {
      _paintStars(canvas, w, h);
    }

    if (config.sunVisibility > 0.01 && sunProgress != null) {
      _paintSun(canvas, w, h, sunProgress!);
    }

    if (config.moonVisibility > 0.01) {
      _paintMoon(canvas, w, h, moonProgress);
    }

    _paintHills(canvas, w, h);
    _paintContrastScrim(canvas, w, h);
  }

  void _paintSkyWash(Canvas canvas, double w, double h) {
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          config.skyTopColor.withValues(alpha: 0.72),
          config.skyHorizonColor.withValues(alpha: 0.45),
          fadeTarget.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.58, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);
  }

  void _paintStars(Canvas canvas, double w, double h) {
    final starAlpha = (config.starOpacity * 0.72).clamp(0.0, 1.0);
    final dotPaint = Paint()
      ..color = const Color(0xFF3E5368).withValues(alpha: starAlpha * 0.55);
    final corePaint = Paint()
      ..color = const Color(0xFFFFFDF6).withValues(alpha: starAlpha);

    for (final star in _stars) {
      final center = Offset(w * star.x, h * star.y);
      canvas.drawCircle(center, star.r + 0.6, dotPaint);
      canvas.drawCircle(center, star.r, corePaint);

      if (star.sparkle) {
        final arm = star.r * 2.6;
        final sparklePaint = Paint()
          ..color = const Color(0xFFFFFDF6).withValues(alpha: starAlpha * 0.75)
          ..strokeWidth = 0.9
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(center.dx - arm, center.dy),
          Offset(center.dx + arm, center.dy),
          sparklePaint,
        );
        canvas.drawLine(
          Offset(center.dx, center.dy - arm),
          Offset(center.dx, center.dy + arm),
          sparklePaint,
        );
      }
    }
  }

  void _paintSun(Canvas canvas, double w, double h, double progress) {
    final arc = LandscapeTimeCalculator.arcPosition(progress);
    // Remap x slightly rightward so Dawn sun stays clear of the left margin
    final sunX = w * (0.22 + (arc.x - 0.14) * (0.68 / 0.76));
    final sunY = h * arc.y + math.sin(phaseOffset) * 3.0;
    final sunCenter = Offset(sunX, sunY);
    final sunRadius = (h * 0.14).clamp(26.0, 38.0);

    final glowScale = 1.9 + config.sunIntensity * 0.55;
    final haloPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [
              config.glowInnerColor.withValues(
                alpha: 0.45 * config.sunVisibility * config.sunIntensity,
              ),
              config.glowOuterColor.withValues(
                alpha: 0.18 * config.sunVisibility * config.sunIntensity,
              ),
              fadeTarget.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(
            Rect.fromCircle(center: sunCenter, radius: sunRadius * glowScale),
          );
    canvas.drawCircle(sunCenter, sunRadius * glowScale, haloPaint);

    final sunPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          config.sunTopColor.withValues(alpha: config.sunVisibility),
          config.sunBottomColor.withValues(alpha: config.sunVisibility),
        ],
      ).createShader(Rect.fromCircle(center: sunCenter, radius: sunRadius));
    canvas.drawCircle(sunCenter, sunRadius, sunPaint);
  }

  void _paintMoon(Canvas canvas, double w, double h, double progress) {
    final arc = LandscapeTimeCalculator.arcPosition(progress);
    final moonX = w * (0.30 + (arc.x - 0.14) * (0.58 / 0.76));
    final moonY = h * (arc.y * 0.85 + 0.04);
    final center = Offset(moonX, moonY);
    final radius = (h * 0.15).clamp(20.0, 28.0);
    final alpha = config.moonVisibility.clamp(0.0, 1.0);

    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          config.glowInnerColor.withValues(alpha: 0.45 * alpha),
          config.glowOuterColor.withValues(alpha: 0.16 * alpha),
          fadeTarget.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 2.4));
    canvas.drawCircle(center, radius * 2.4, haloPaint);

    final outerCircle = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    final cutoutCircle = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(center.dx + radius * 0.42, center.dy - radius * 0.22),
          radius: radius * 0.86,
        ),
      );
    final crescent = Path.combine(
      PathOperation.difference,
      outerCircle,
      cutoutCircle,
    );

    final moonPaint = Paint()
      ..color = config.moonColor.withValues(alpha: alpha)
      ..style = PaintingStyle.fill;
    canvas.drawPath(crescent, moonPaint);
  }

  void _paintHills(Canvas canvas, double w, double h) {
    final hillConfigs = [
      (
        startX: w * 0.16,
        peakY: h * 0.44,
        endY: h * 0.52,
        dx: math.sin(phaseOffset * 0.9) * 5.0,
        topColor: config.hillBackColor,
      ),
      (
        startX: w * 0.28,
        peakY: h * 0.54,
        endY: h * 0.62,
        dx: math.sin(phaseOffset * 1.15 + 1.4) * 7.0,
        topColor: config.hillMidColor,
      ),
      (
        startX: w * 0.40,
        peakY: h * 0.64,
        endY: h * 0.72,
        dx: math.sin(phaseOffset * 0.85 + 2.7) * 4.5,
        topColor: config.hillFrontColor,
      ),
    ];

    for (final hill in hillConfigs) {
      final path = Path()
        ..moveTo(hill.startX + hill.dx * 0.4, h)
        ..cubicTo(
          w * 0.42 + hill.dx,
          hill.peakY + 18,
          w * 0.58 + hill.dx,
          hill.peakY - 8,
          w * 0.74 + hill.dx * 0.7,
          hill.peakY + 4,
        )
        ..cubicTo(
          w * 0.86 + hill.dx * 0.5,
          hill.peakY + 14,
          w * 0.94,
          hill.endY - 10,
          w,
          hill.endY,
        )
        ..lineTo(w, h)
        ..close();

      final paint = Paint()
        ..shader =
            LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                hill.topColor.withValues(alpha: 0.92),
                hill.topColor.withValues(alpha: 0.45),
                fadeTarget.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.65, 1.0],
            ).createShader(
              Rect.fromLTWH(0, hill.peakY - 12, w, h - hill.peakY + 12),
            );

      canvas.drawPath(path, paint);
    }
  }

  void _paintContrastScrim(Canvas canvas, double w, double h) {
    // Leftward fade so headline, logo, and date always sit on pristine canvas
    final leftFade = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          fadeTarget,
          fadeTarget.withValues(alpha: 0.72),
          fadeTarget.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.20, 0.46],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), leftFade);

    // Subtle right-edge feathering so wide viewports never show a hard edge
    final rightFade = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          fadeTarget.withValues(alpha: 0.0),
          fadeTarget.withValues(alpha: 0.45),
          fadeTarget,
        ],
        stops: const [0.84, 0.94, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), rightFade);

    // Soft bottom dissolve into the page canvas (no rectangular boundary)
    final bottomFade = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          fadeTarget.withValues(alpha: 0.0),
          fadeTarget.withValues(alpha: 0.55),
          fadeTarget,
        ],
        stops: const [0.60, 0.84, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bottomFade);

    if (featherTop) {
      final topFade = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            fadeTarget,
            fadeTarget.withValues(alpha: 0.45),
            fadeTarget.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.12, 0.26],
        ).createShader(Rect.fromLTWH(0, 0, w, h));
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), topFade);
    }
  }

  @override
  bool shouldRepaint(covariant LivingLandscapePainter oldDelegate) =>
      oldDelegate.config.fractionalHour != config.fractionalHour ||
      oldDelegate.sunProgress != sunProgress ||
      oldDelegate.moonProgress != moonProgress ||
      oldDelegate.fadeTarget != fadeTarget ||
      oldDelegate.phaseOffset != phaseOffset ||
      oldDelegate.featherTop != featherTop;
}
