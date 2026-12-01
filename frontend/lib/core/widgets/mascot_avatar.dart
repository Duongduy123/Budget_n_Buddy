import 'package:flutter/material.dart';

import '../design/design_tokens.dart';

enum BuddyMood { calm, nearLimit, thinking }

/// Custom painted Buddy mascot robot in cream, forest, and lime tones
/// with a visible breathing Mood Aura (Sage / Peach / Lavender).
class BudgetMascotAvatar extends StatefulWidget {
  final double size;
  final BuddyMood mood;
  final bool animateAura;

  const BudgetMascotAvatar({
    super.key,
    this.size = 56,
    this.mood = BuddyMood.calm,
    this.animateAura = false,
  });

  @override
  State<BudgetMascotAvatar> createState() => _BudgetMascotAvatarState();
}

class _BudgetMascotAvatarState extends State<BudgetMascotAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _auraCtrl;

  @override
  void initState() {
    super.initState();
    _auraCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant BudgetMascotAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  void _syncTicker() {
    final shouldAnimate =
        widget.animateAura && !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate && !_auraCtrl.isAnimating) {
      _auraCtrl.repeat(reverse: true);
    } else if (!shouldAnimate && _auraCtrl.isAnimating) {
      _auraCtrl.stop();
    }
  }

  @override
  void dispose() {
    _auraCtrl.dispose();
    super.dispose();
  }

  Color _auraColor() {
    switch (widget.mood) {
      case BuddyMood.nearLimit:
        return BbColors.peach;
      case BuddyMood.thinking:
        return BbColors.lavenderStrong;
      case BuddyMood.calm:
        return BbColors.sage;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final auraColor = _auraColor();

    if (!widget.animateAura || reduceMotion) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(
          painter: _BuddyMascotPainter(auraColor: auraColor, auraPulse: 0.65),
        ),
      );
    }

    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _auraCtrl,
          builder: (context, _) => CustomPaint(
            painter: _BuddyMascotPainter(
              auraColor: auraColor,
              auraPulse: Curves.easeInOut.transform(_auraCtrl.value),
            ),
          ),
        ),
      ),
    );
  }
}

class _BuddyMascotPainter extends CustomPainter {
  final Color auraColor;
  final double auraPulse;

  _BuddyMascotPainter({required this.auraColor, required this.auraPulse});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.52);

    // Outer wide breathing Mood Aura ring
    final outerRadius = w * (0.50 + auraPulse * 0.12);
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()..color = auraColor.withValues(alpha: 0.22 + auraPulse * 0.22),
    );

    // Inner concentrated aura halo
    final innerRadius = w * (0.43 + auraPulse * 0.08);
    canvas.drawCircle(
      center,
      innerRadius,
      Paint()..color = auraColor.withValues(alpha: 0.42 + auraPulse * 0.24),
    );

    // Scale robot slightly inside so the wider aura halo frames it clearly
    canvas.save();
    canvas.translate(w * 0.08, h * 0.08);
    canvas.scale(0.84, 0.84);

    // Antenna stem
    canvas.drawLine(
      Offset(w * 0.5, h * 0.22),
      Offset(w * 0.5, h * 0.11),
      Paint()
        ..color = BbColors.forest
        ..strokeWidth = w * 0.045
        ..strokeCap = StrokeCap.round,
    );

    // Antenna bulb
    final bulbColor = auraColor == BbColors.sage ? BbColors.lime : auraColor;
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.10),
      w * 0.085,
      Paint()..color = bulbColor,
    );
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.10),
      w * 0.085,
      Paint()
        ..color = BbColors.forest
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Ear headphones
    final earPaint = Paint()..color = BbColors.forestLight;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.09, h * 0.40, w * 0.10, h * 0.22),
        Radius.circular(w * 0.05),
      ),
      earPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.81, h * 0.40, w * 0.10, h * 0.22),
        Radius.circular(w * 0.05),
      ),
      earPaint,
    );

    // Cream robot head shell
    final headRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.16, h * 0.22, w * 0.68, h * 0.58),
      Radius.circular(w * 0.24),
    );
    canvas.drawRRect(headRect, Paint()..color = BbColors.surface);
    canvas.drawRRect(
      headRect,
      Paint()
        ..color = BbColors.forest
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // Forest visor screen
    final visorRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.24, h * 0.32, w * 0.52, h * 0.34),
      Radius.circular(w * 0.14),
    );
    canvas.drawRRect(visorRect, Paint()..color = BbColors.forestDeep);

    // Expressive lime eyes
    final eyePaint = Paint()..color = BbColors.lime;
    canvas.drawCircle(Offset(w * 0.39, h * 0.48), w * 0.055, eyePaint);
    canvas.drawCircle(Offset(w * 0.61, h * 0.48), w * 0.055, eyePaint);

    // Calm smile arc
    final smilePath = Path()
      ..moveTo(w * 0.44, h * 0.57)
      ..quadraticBezierTo(w * 0.50, h * 0.62, w * 0.56, h * 0.57);
    canvas.drawPath(
      smilePath,
      Paint()
        ..color = BbColors.sage
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.032
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BuddyMascotPainter oldDelegate) =>
      oldDelegate.auraColor != auraColor || oldDelegate.auraPulse != auraPulse;
}
