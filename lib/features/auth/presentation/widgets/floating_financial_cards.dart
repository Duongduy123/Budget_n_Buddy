import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';

/// Layered illustrative financial glass artwork matching `LOGIN_PAGE_DESIGN.md`.
///
/// Purely static, non-interactive artwork (Calendar, Cash Flow + polyline,
/// and 72% Savings ring) paired with accessible benefit copy on the right.
class FloatingFinancialCards extends StatelessWidget {
  final double floatPhase;
  final double glowPhase;
  final double convergence;

  const FloatingFinancialCards({
    super.key,
    this.floatPhase = 0,
    this.glowPhase = 0,
    this.convergence = 0,
  });

  @override
  Widget build(BuildContext context) {
    final t = convergence.clamp(0.0, 1.0);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final compact = w < 338;

        // Asymmetric split: left ~57-59% object cluster, right ~41-43% benefits
        final sceneWidth = compact ? w * 0.56 : w * 0.58;
        final scale = (sceneWidth / 202).clamp(0.76, 1.14);
        final clusterVerticalShift = ((h - 166 * scale) * 0.5).clamp(0.0, 80.0);

        Widget buildGlassCard({
          required double left,
          required double top,
          required double angle,
          required double width,
          required double height,
          required double radius,
          required Widget child,
          bool foreground = false,
        }) {
          final cardW = width * scale;
          final cardH = height * scale;
          final targetLeft = sceneWidth * 0.5 - cardW * 0.5;
          final targetTop = h * 0.5 - cardH * 0.5;
          final curLeft = left + (targetLeft - left) * t * 0.68;
          final curTop = top + (targetTop - top) * t * 0.68;
          final curAngle = angle * (1 - t * 0.85);

          return Positioned(
            left: curLeft,
            top: curTop,
            child: Transform.rotate(
              angle: curAngle,
              child: Container(
                width: cardW,
                height: cardH,
                padding: EdgeInsets.all((foreground ? 8 : 9) * scale),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [
                            BbColors.darkSurface.withValues(
                              alpha: foreground ? 0.96 : 0.90,
                            ),
                            const Color(0xFF1F332B).withValues(alpha: 0.82),
                          ]
                        : [
                            BbColors.white.withValues(
                              alpha: foreground ? 0.97 : 0.95,
                            ),
                            const Color(0xFFF1FAFB)
                                .withValues(alpha: foreground ? 0.91 : 0.86),
                            const Color(0xFFD6E9EF).withValues(alpha: 0.72),
                          ],
                    stops: isDark ? const [0.0, 1.0] : const [0.0, 0.55, 1.0],
                  ),
                  borderRadius: BorderRadius.circular(radius * scale),
                  border: Border.all(
                    color: isDark
                        ? BbColors.darkBorder
                        : BbColors.white.withValues(alpha: 0.92),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0C3848)
                          .withValues(alpha: foreground ? 0.14 : 0.09),
                      blurRadius: foreground ? 14 : 10,
                      spreadRadius: -2,
                      offset: Offset(0, foreground ? 6 : 4),
                    ),
                  ],
                ),
                child: child,
              ),
            ),
          );
        }

        final primaryTitleColor = isDark ? BbColors.darkInk : BbColors.ink;
        final mutedCopyColor = isDark
            ? BbColors.darkMuted
            : BbColors.mutedStrong;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Decorative layered glass cluster (excluded from screen-reader focus)
            Positioned.fill(
              child: MediaQuery.withNoTextScaling(
                child: ExcludeSemantics(
                  child: IgnorePointer(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // 1. Rear Calendar Card (-10 deg)
                        buildGlassCard(
                          left: 14 * scale,
                          top: clusterVerticalShift + 22 * scale,
                          angle: -0.18,
                          width: 92,
                          height: 102,
                          radius: 15,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tháng 11',
                                style: BbTypography.label(
                                  size: 9.5 * scale,
                                  color: primaryTitleColor,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 5 * scale),
                              Expanded(
                                child: GridView.count(
                                  crossAxisCount: 4,
                                  mainAxisSpacing: 3 * scale,
                                  crossAxisSpacing: 3 * scale,
                                  physics: const NeverScrollableScrollPhysics(),
                                  children: List.generate(12, (i) {
                                    final Color cellColor;
                                    if (i == 2 || i == 9) {
                                      cellColor = BbColors.emeraldActive
                                          .withValues(alpha: 0.72);
                                    } else if (i == 4 || i == 6 || i == 10) {
                                      cellColor = BbColors.incomeAccent
                                          .withValues(alpha: 0.85);
                                    } else {
                                      cellColor = isDark
                                          ? BbColors.darkBorder
                                          : BbColors.tagFill.withValues(
                                              alpha: 0.78,
                                            );
                                    }
                                    return DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: cellColor,
                                        borderRadius: BorderRadius.circular(
                                          3.2 * scale,
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // 2. Midground Cash-Flow Card (+8 deg)
                        buildGlassCard(
                          left: 92 * scale,
                          top: clusterVerticalShift + 12 * scale,
                          angle: 0.14,
                          width: 96,
                          height: 108,
                          radius: 16,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Dòng tiền',
                                style: BbTypography.label(
                                  size: 9.8 * scale,
                                  color: primaryTitleColor,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 5 * scale),
                              Expanded(
                                child: CustomPaint(
                                  size: Size.infinite,
                                  painter: _MiniCashFlowPainter(),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // 3. Foreground Upright Savings Progress Card (72%)
                        buildGlassCard(
                          left: 44 * scale,
                          top: clusterVerticalShift + 94 * scale,
                          angle: 0,
                          width: 112,
                          height: 56,
                          radius: 15,
                          foreground: true,
                          child: Row(
                            children: [
                              SizedBox(
                                width: 38 * scale,
                                height: 38 * scale,
                                child: CustomPaint(
                                  painter: _MiniDonutPainter(
                                    trackColor: isDark
                                        ? BbColors.darkBorder
                                        : BbColors.tagFill,
                                  ),
                                  child: Center(
                                    child: Text(
                                      '72%',
                                      style: BbTypography.uiAmount(
                                        size: 9.5 * scale,
                                        color: isDark
                                            ? BbColors.incomeAccent
                                            : BbColors.brand,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 7 * scale),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Mục tiêu',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: BbTypography.metadata(
                                        size: 8.5 * scale,
                                        color: mutedCopyColor,
                                        weight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      'Tiết kiệm',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: BbTypography.label(
                                        size: 10.2 * scale,
                                        color: primaryTitleColor,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Right Benefit Column (meaningful accessible copy, separated from graphics)
            Positioned(
              left: sceneWidth + (compact ? 2 : 6),
              right: compact ? 10 : 14,
              top: 10,
              bottom: 10,
              child: Opacity(
                opacity: (1 - t * 1.4).clamp(0.0, 1.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _BenefitItem(
                      title: 'Theo dõi',
                      subtitle: 'chi tiêu',
                      compact: compact,
                      titleColor: primaryTitleColor,
                      subtitleColor: mutedCopyColor,
                      isDark: isDark,
                    ),
                    _BenefitItem(
                      title: 'Lập ngân sách',
                      subtitle: 'thông minh',
                      compact: compact,
                      titleColor: primaryTitleColor,
                      subtitleColor: mutedCopyColor,
                      isDark: isDark,
                    ),
                    _BenefitItem(
                      title: 'Chạm đến',
                      subtitle: 'mục tiêu',
                      compact: compact,
                      titleColor: primaryTitleColor,
                      subtitleColor: mutedCopyColor,
                      isDark: isDark,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BenefitItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool compact;
  final Color titleColor;
  final Color subtitleColor;
  final bool isDark;

  const _BenefitItem({
    required this.title,
    required this.subtitle,
    required this.compact,
    required this.titleColor,
    required this.subtitleColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: compact ? 18 : 20,
          height: compact ? 18 : 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark
                ? BbColors.emeraldActive.withValues(alpha: 0.25)
                : BbColors.white.withValues(alpha: 0.85),
            border: Border.all(
              color: isDark
                  ? BbColors.incomeAccent.withValues(alpha: 0.45)
                  : BbColors.glassBorder,
              width: 1,
            ),
          ),
          child: Icon(
            Icons.check_rounded,
            size: compact ? 11.5 : 13,
            color: isDark ? BbColors.incomeAccent : BbColors.emeraldActive,
          ),
        ),
        SizedBox(width: compact ? 6 : 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: BbTypography.label(
                  size: compact ? 12 : 12.5,
                  color: titleColor,
                  weight: FontWeight.w600,
                ).copyWith(height: 1.18),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                subtitle,
                style: BbTypography.metadata(
                  size: compact ? 11 : 11.5,
                  color: subtitleColor,
                  weight: FontWeight.w400,
                ).copyWith(height: 1.18),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniCashFlowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    const bars = <(double ratio, Color topColor, Color botColor)>[
      (0.36, BbColors.incomeAccent, Color(0xFFD5EDE9)),
      (0.72, BbColors.expenseAccent, Color(0xFFEBD9F5)),
      (0.56, BbColors.incomeAccent, Color(0xFFD5EDE9)),
      (0.92, BbColors.emeraldActive, BbColors.incomeAccent),
    ];

    final slot = w / bars.length;
    final barW = (slot * 0.62).clamp(8.0, 14.0);
    final centers = <Offset>[];

    for (var i = 0; i < bars.length; i++) {
      final (ratio, topColor, botColor) = bars[i];
      final barH = h * ratio;
      final cx = slot * (i + 0.5);
      final left = cx - barW / 2;
      final top = h - barH;
      final rect = Rect.fromLTWH(left, top, barW, barH);
      final rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
        bottomLeft: const Radius.circular(2),
        bottomRight: const Radius.circular(2),
      );
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topColor, botColor],
        ).createShader(rect);
      canvas.drawRRect(rrect, paint);
      centers.add(Offset(cx, (top + h * 0.08).clamp(4.0, h - 4.0)));
    }

    // Thin lavender polyline + light-rimmed markers echoing Activity signature chart
    final path = Path()..moveTo(centers.first.dx, centers.first.dy);
    for (var i = 1; i < centers.length; i++) {
      path.lineTo(centers[i].dx, centers[i].dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = BbColors.chartLine
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final fillPaint = Paint()..color = BbColors.chartMarkerFill;
    final strokePaint = Paint()
      ..color = BbColors.chartMarkerStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    for (final pt in centers) {
      canvas.drawCircle(pt, 2.7, fillPaint);
      canvas.drawCircle(pt, 2.7, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniDonutPainter extends CustomPainter {
  final Color trackColor;
  const _MiniDonutPainter({required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 3.5;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5;
    canvas.drawCircle(center, radius, trackPaint);

    final rect = Rect.fromCircle(center: center, radius: radius);
    final progressPaint = Paint()
      ..color = BbColors.emeraldActive
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * 0.72,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniDonutPainter oldDelegate) =>
      oldDelegate.trackColor != trackColor;
}
