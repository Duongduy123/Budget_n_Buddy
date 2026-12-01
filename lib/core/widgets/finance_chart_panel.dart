import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../constants/formatters.dart';
import '../design/app_typography.dart';
import '../design/design_tokens.dart';

/// One chart period: ACTUAL expenses and, only when the backend has a budget
/// for that same period, that budget. There is no income series.
class PeriodBarPoint {
  final String label;
  final double expense;

  /// The budget set for the SAME month (never today's budget repeated for
  /// other months); null when none was set.
  final double? budget;

  const PeriodBarPoint({
    required this.label,
    required this.expense,
    this.budget,
  });
}

/// Vertical bar chart of expenses (lavenderStrong) per period, with the
/// matching-month budget (sage) beside it where one exists.
class FinanceComparisonChart extends StatelessWidget {
  final List<PeriodBarPoint> points;
  final double height;

  const FinanceComparisonChart({
    super.key,
    required this.points,
    this.height = 130,
  });

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'Chưa có dữ liệu kỳ này',
            style: BbTypography.metadata(size: 12),
          ),
        ),
      );
    }

    double maxVal = 0;
    var anyBudget = false;
    for (final p in points) {
      final b = p.budget;
      if (b != null) {
        anyBudget = true;
        if (b > maxVal) maxVal = b;
      }
      if (p.expense > maxVal) maxVal = p.expense;
    }
    final safeMax = maxVal <= 0 ? 1000000.0 : maxVal * 1.24;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 320.0;
        final maxTooltipWidth = math.max(140.0, availableWidth - 12);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: height,
              child: BarChart(
                BarChartData(
                  maxY: safeMax,
                  minY: 0,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: safeMax / 3,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: BbColors.border.withValues(alpha: 0.75),
                      strokeWidth: 1,
                      dashArray: const [3, 3],
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 30,
                        getTitlesWidget: (_, _) => const SizedBox.shrink(),
                      ),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= points.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              points[idx].label,
                              style: BbTypography.metadata(size: 10.5),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    enabled: true,
                    handleBuiltInTouches: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => BbColors.forestDeep,
                      tooltipRoundedRadius: 10,
                      tooltipPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      tooltipMargin: 6,
                      maxContentWidth: maxTooltipWidth,
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      direction: TooltipDirection.auto,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final label = rodIndex == 0 ? 'Chi' : 'Hạn mức';
                        return BarTooltipItem(
                          '$label: ${Formatters.formatVND(rod.toY.round())}',
                          BbTypography.metadata(
                            size: 11,
                            color: BbColors.white,
                          ).copyWith(
                            fontFeatures: BbTypography.financialFeatures,
                          ),
                        );
                      },
                    ),
                  ),
                  barGroups: List.generate(points.length, (i) {
                    final pt = points[i];
                    return BarChartGroupData(
                      x: i,
                      barsSpace: 3,
                      barRods: [
                        BarChartRodData(
                          toY: pt.expense,
                          width: 7,
                          color: BbColors.lavenderStrong,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                        if (pt.budget != null)
                          BarChartRodData(
                            toY: pt.budget!,
                            width: 7,
                            color: BbColors.sage,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                      ],
                    );
                  }),
                ),
                duration: const Duration(milliseconds: 320),
                curve: BbMotion.defaultCurve,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _LegendDot(
                  color: BbColors.lavenderStrong,
                  label: 'Chi tiêu (₫)',
                ),
                if (anyBudget)
                  _LegendDot(
                    color: BbColors.sage,
                    label: 'Hạn mức (₫)',
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: BbTypography.metadata(size: 11)),
      ],
    );
  }
}

/// Circular progress ring clamping visual fill 0..100% while displaying true percentage text (e.g. 112%).
class CircularProgressRing extends StatelessWidget {
  final double ratio;
  final double size;
  final double strokeWidth;
  final Color? trackColor;
  final Color? progressColor;
  final Color? textColor;
  final String? centerSubtitle;

  const CircularProgressRing({
    super.key,
    required this.ratio,
    this.size = 64,
    this.strokeWidth = 6,
    this.trackColor,
    this.progressColor,
    this.textColor,
    this.centerSubtitle,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkSurface = BbSurfaceTheme.isDark(context);
    final resolvedTrackColor =
        trackColor ??
        (isDarkSurface
            ? BbColors.white.withValues(alpha: 0.22)
            : BbColors.tagFill);
    final resolvedProgressColor =
        progressColor ??
        (isDarkSurface ? BbColors.incomeAccent : BbColors.brand);
    final resolvedTextColor =
        textColor ?? BbColors.primaryTextOn(isDarkSurface);
    final pct = (ratio * 100).round();
    final visualSweep = ratio.clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: visualSweep),
        duration: const Duration(milliseconds: 380),
        curve: BbMotion.defaultCurve,
        builder: (context, value, _) {
          return CustomPaint(
            painter: _RingPainter(
              progress: value,
              strokeWidth: strokeWidth,
              trackColor: resolvedTrackColor,
              progressColor: resolvedProgressColor,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$pct%',
                    style: BbTypography.uiAmount(
                      size: size * 0.23,
                      color: resolvedTextColor,
                      weight: FontWeight.w700,
                    ),
                  ),
                  if (centerSubtitle != null)
                    Text(
                      centerSubtitle!,
                      style: BbTypography.metadata(
                        size: size * 0.14,
                        color: resolvedTextColor.withValues(alpha: 0.84),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color trackColor;
  final Color progressColor;

  _RingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.trackColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        Paint()
          ..color = progressColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.progressColor != progressColor ||
      oldDelegate.trackColor != trackColor;
}
