import 'package:flutter/material.dart';

import '../constants/formatters.dart';
import '../design/app_typography.dart';
import '../design/design_tokens.dart';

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
    final isDarkSurface = BbSurfaceTheme.isDark(context);
    final resolvedColor =
        color ??
        (isNegative
            ? BbColors.negativeTextOn(isDarkSurface)
            : BbColors.primaryTextOn(isDarkSurface));
    final defaultStyle = BbTypography.uiAmount(size: 15, color: resolvedColor);

    return Text(
      '${isNegative ? '−' : ''}${Formatters.formatVND(amount)}',
      style: (style ?? defaultStyle).copyWith(
        color: color ?? (style?.color ?? resolvedColor),
        fontFeatures: BbTypography.financialFeatures,
      ),
    );
  }
}
