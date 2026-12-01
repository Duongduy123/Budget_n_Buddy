import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/design/design_tokens.dart';
import '../../../../domain/entities/transaction.dart';

/// Aggregates daily personal and total spend for the embedded
/// Layer 4 chart inside `LuminousSignatureCard`.
class ActivityChartSeries {
  final List<double> totals;
  final List<double> personal;
  final String revisionKey;

  const ActivityChartSeries({
    required this.totals,
    required this.personal,
    required this.revisionKey,
  });

  factory ActivityChartSeries.fromTransactions(List<Transaction> rows) {
    if (rows.isEmpty) {
      return const ActivityChartSeries(
        totals: [],
        personal: [],
        revisionKey: 'empty',
      );
    }

    final byDay = <DateTime, ({double total, double personal})>{};
    for (final tx in rows) {
      final day = DateTime(tx.date.year, tx.date.month, tx.date.day);
      final prev = byDay[day] ?? (total: 0.0, personal: 0.0);
      final amt = tx.amount.toDouble();
      byDay[day] = (
        total: prev.total + amt,
        personal: prev.personal + (tx.tripId == null ? amt : 0.0),
      );
    }

    final sortedDays = byDay.keys.toList()..sort();
    final windowDays = sortedDays.length > 7
        ? sortedDays.sublist(sortedDays.length - 7)
        : sortedDays;

    final totals = <double>[];
    final personal = <double>[];
    final keyBuf = StringBuffer();
    for (final day in windowDays) {
      final bucket = byDay[day]!;
      totals.add(bucket.total);
      personal.add(bucket.personal);
      keyBuf
        ..write(day.millisecondsSinceEpoch)
        ..write(':')
        ..write(bucket.total.round())
        ..write(',')
        ..write(bucket.personal.round())
        ..write(';');
    }

    return ActivityChartSeries(
      totals: totals,
      personal: personal,
      revisionKey: keyBuf.toString(),
    );
  }
}

/// Embedded Cool Luminous data visualization (Layer 4).
///
/// Renders restrained aqua-mint gradient bars with rounded upper caps,
/// subtle lavender area fill, smooth line stroke, and uniform 1:1 circular markers.
class ActivitySignatureChart extends StatelessWidget {
  final ActivityChartSeries series;
  final bool omitZeroPersonalBars;

  const ActivitySignatureChart({
    super.key,
    required this.series,
    this.omitZeroPersonalBars = true,
  });

  @override
  Widget build(BuildContext context) {
    if (series.totals.isEmpty) return const SizedBox.shrink();

    return Semantics(
      label: 'Biểu đồ chi tiêu trong ${series.totals.length} ngày có dữ liệu',
      child: Opacity(
        opacity: 0.92,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _ActivitySignatureChartPainter(
              series: series,
              omitZeroPersonalBars: omitZeroPersonalBars,
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _ActivitySignatureChartPainter extends CustomPainter {
  final ActivityChartSeries series;
  final bool omitZeroPersonalBars;

  const _ActivitySignatureChartPainter({
    required this.series,
    required this.omitZeroPersonalBars,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final n = series.totals.length;
    if (w <= 0 || h <= 0 || n == 0) return;

    const padX = 10.0;
    const topPad = 14.0;
    final base = h - 5.0;
    final plotH = math.max(24.0, base - topPad);

    double maxVal = 1.0;
    for (var i = 0; i < n; i++) {
      if (series.totals[i] > maxVal) maxVal = series.totals[i];
      if (series.personal[i] > maxVal) maxVal = series.personal[i];
    }

    final step = (w - padX * 2) / n;
    final barWidth = math.min(26.0, math.max(10.0, step * 0.44));

    final barPaint = Paint()
      ..shader = ui.Gradient.linear(const Offset(0, topPad), Offset(0, base), [
        BbColors.incomeAccent.withValues(alpha: 0.66),
        const Color(0xFFA8D7D5).withValues(alpha: 0.13),
      ]);

    final linePoints = <Offset>[];
    for (var i = 0; i < n; i++) {
      final cx = padX + step * (i + 0.5);
      final val = series.totals[i];
      final personalVal = series.personal[i];

      // Omit bars on zero-personal-spend days unless shared-only view opts in
      final barVal = omitZeroPersonalBars ? personalVal : val;
      final bh = (barVal / maxVal) * plotH;
      if (bh > 0.5) {
        final left = cx - barWidth / 2;
        final top = base - bh;
        final r = math.min(5.0, math.min(barWidth / 2, bh));
        final barRRect = RRect.fromRectAndCorners(
          Rect.fromLTRB(left, top, left + barWidth, base),
          topLeft: Radius.circular(r),
          topRight: Radius.circular(r),
        );
        canvas.drawRRect(barRRect, barPaint);
      }

      final py = base - (val / maxVal) * plotH;
      linePoints.add(Offset(cx, py));
    }

    if (linePoints.length == 1) {
      _drawMarker(canvas, linePoints.first);
      return;
    }

    final linePath = Path()..moveTo(linePoints.first.dx, linePoints.first.dy);
    for (var i = 1; i < linePoints.length; i++) {
      linePath.lineTo(linePoints[i].dx, linePoints[i].dy);
    }

    final areaPath = Path.from(linePath)
      ..lineTo(linePoints.last.dx, base)
      ..lineTo(linePoints.first.dx, base)
      ..close();

    final areaPaint = Paint()
      ..shader = ui.Gradient.linear(const Offset(0, topPad), Offset(0, base), [
        BbColors.expenseAccent.withValues(alpha: 0.22),
        BbColors.expenseAccent.withValues(alpha: 0.015),
      ]);
    canvas.drawPath(areaPath, areaPaint);

    final strokePaint = Paint()
      ..color = BbColors.chartLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);

    for (final p in linePoints) {
      _drawMarker(canvas, p);
    }
  }

  void _drawMarker(Canvas canvas, Offset center) {
    final fillPaint = Paint()..color = BbColors.chartMarkerFill;
    final strokePaint = Paint()
      ..color = BbColors.chartMarkerStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, 3.1, fillPaint);
    canvas.drawCircle(center, 3.1, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ActivitySignatureChartPainter oldDelegate) =>
      oldDelegate.series.revisionKey != series.revisionKey ||
      oldDelegate.omitZeroPersonalBars != omitZeroPersonalBars;
}
