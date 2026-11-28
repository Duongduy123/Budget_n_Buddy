import 'package:flutter/material.dart';

import '../design/design_tokens.dart';
import 'ivory_panel.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;
  final double? borderRadius;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.color,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return IvoryPanel(
      padding: padding ?? const EdgeInsets.all(18),
      onTap: onTap,
      color: color,
      borderRadius: borderRadius ?? BbRadii.card,
      child: child,
    );
  }
}
