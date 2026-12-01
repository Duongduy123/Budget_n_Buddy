import 'package:flutter/material.dart';

import '../design/design_tokens.dart';

/// Morning Ivory card surface with 1dp crisp border and warm soft shadow.
class IvoryPanel extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double borderRadius;
  final BorderSide? borderSide;

  const IvoryPanel({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.borderRadius = BbRadii.card,
    this.borderSide,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = color ?? (isDark ? BbColors.darkSurface : BbColors.surface);
    final side =
        borderSide ??
        BorderSide(
          color: isDark
              ? BbColors.darkBorder
              : BbColors.white.withValues(alpha: 0.92),
          width: 1,
        );
    final radius = BorderRadius.circular(borderRadius);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: isDark ? null : BbShadows.card,
      ),
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(borderRadius: radius, side: side),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Pastel surface card (lavender/ivory or sage/ivory) with subtle botanical curve in bottom-right.
class PastelInsightCard extends StatelessWidget {
  final Widget child;
  final bool useLavender;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const PastelInsightCard({
    super.key,
    required this.child,
    this.useLavender = true,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = BbRadii.card,
  });

  @override
  Widget build(BuildContext context) {
    final tint = useLavender ? BbColors.lavender : BbColors.sage;
    final softTint = useLavender ? BbColors.lavenderSoft : BbColors.sageSoft;
    final radius = BorderRadius.circular(borderRadius);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: BbShadows.card,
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
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    BbColors.surface,
                    softTint,
                    tint.withValues(alpha: 0.55),
                  ],
                  stops: const [0.0, 0.58, 1.0],
                ),
                border: Border.all(
                  color: BbColors.white.withValues(alpha: 0.9),
                  width: 1,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -12,
                    bottom: -14,
                    child: IgnorePointer(
                      child: SizedBox(
                        width: 112,
                        height: 82,
                        child: CustomPaint(
                          painter: _BotanicalAccentPainter(
                            tint.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(padding: padding, child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BotanicalAccentPainter extends CustomPainter {
  final Color color;
  _BotanicalAccentPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Path()
      ..moveTo(size.width * 0.15, size.height)
      ..quadraticBezierTo(
        size.width * 0.45,
        size.height * 0.35,
        size.width,
        size.height * 0.48,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p1, Paint()..color = color.withValues(alpha: 0.45));

    final p2 = Path()
      ..moveTo(size.width * 0.45, size.height)
      ..quadraticBezierTo(
        size.width * 0.72,
        size.height * 0.15,
        size.width,
        size.height * 0.22,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p2, Paint()..color = color.withValues(alpha: 0.35));
  }

  @override
  bool shouldRepaint(covariant _BotanicalAccentPainter oldDelegate) =>
      oldDelegate.color != color;
}

class PastelIconTile extends StatelessWidget {
  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final double size;
  final double iconSize;

  const PastelIconTile({
    super.key,
    required this.icon,
    this.backgroundColor = BbColors.sageSoft,
    this.iconColor = BbColors.forest,
    this.size = 40,
    this.iconSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(BbRadii.tile),
      ),
      child: Icon(icon, color: iconColor, size: iconSize),
    );
  }
}
