import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class BudgetProgressBar extends StatelessWidget {
  final double percent; // 0.0 to 1.0+
  final double height;
  final bool showLabel;

  const BudgetProgressBar({
    super.key,
    required this.percent,
    this.height = 8,
    this.showLabel = false,
  });

  Color get _color {
    if (percent >= 1.0) return AppColors.exceededRed;
    if (percent >= 0.8) return AppColors.nearLimitOrange;
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: LinearProgressIndicator(
            value: percent.clamp(0.0, 1.0),
            minHeight: height,
            backgroundColor: AppColors.divider,
            valueColor: AlwaysStoppedAnimation(_color),
          ),
        ),
        if (showLabel) ...[
          const SizedBox(height: 4),
          Text(
            '${(percent * 100).round()}%',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: _color,
            ),
          ),
        ],
      ],
    );
  }
}
