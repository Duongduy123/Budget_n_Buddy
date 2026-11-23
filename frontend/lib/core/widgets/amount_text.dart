import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/formatters.dart';

class AmountText extends StatelessWidget {
  final int amount;
  final TextStyle? style;
  final Color? color;
  final bool isNegative;

  const AmountText({
    super.key,
    required this.amount,
    this.style,
    this.color,
    this.isNegative = false,
  });

  @override
  Widget build(BuildContext context) {
    final defaultStyle = Theme.of(context).textTheme.bodyMedium!.copyWith(
          fontWeight: FontWeight.w600,
          color: color ?? (isNegative ? AppColors.error : AppColors.textPrimary),
          fontFeatures: const [FontFeature.tabularFigures()],
        );

    return Text(
      '${isNegative ? '-' : ''}${Formatters.formatVND(amount)}',
      style: style?.copyWith(color: color) ?? defaultStyle,
    );
  }
}
