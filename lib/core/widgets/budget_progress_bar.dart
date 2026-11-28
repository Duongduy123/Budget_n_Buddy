import 'package:flutter/material.dart';

import '../design/app_typography.dart';
import '../design/design_tokens.dart';

class BudgetProgressBar extends StatelessWidget {
  final double percent; // 0.0 to 1.0+
  final double height;
  final bool showLabel;

  const BudgetProgressBar({
    super.key,
    required this.percent,
    this.height = 7,
    this.showLabel = false,
  });

  Color get _color {
    if (percent >= 1.0) return BbColors.terracottaText;
    if (percent >= 0.8) return const Color(0xFFB36B1B);
    return BbColors.forest;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: percent.clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 350),
            curve: BbMotion.defaultCurve,
            builder: (context, val, _) {
              return LinearProgressIndicator(
                value: val,
                minHeight: height,
                backgroundColor: BbColors.border.withValues(alpha: 0.75),
                valueColor: AlwaysStoppedAnimation(_color),
              );
            },
          ),
        ),
        if (showLabel) ...[
          const SizedBox(height: 4),
          Text(
            '${(percent * 100).round()}%',
            style: BbTypography.uiAmount(
              size: 11.5,
              color: _color,
              weight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}
