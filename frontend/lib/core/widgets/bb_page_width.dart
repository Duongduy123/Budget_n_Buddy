import 'package:flutter/material.dart';

import '../design/design_tokens.dart';

/// Keeps a full-screen page body inside the same centered column as the 430 dp
/// shell used by Home, Wallets and Events, so Budgets, Debts and Payment do not
/// stretch across a desktop browser. On phones (<= [maxWidth]) it is a no-op.
///
/// It only constrains the body width: scroll views, refresh indicators and
/// scrollbars keep working because the child still receives bounded width and
/// the full height.
class BbPageWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const BbPageWidth({
    super.key,
    required this.child,
    this.maxWidth = BbSpacing.mobilePreviewMaxWidth,
  });

  /// Same effect for a scroll view that keeps full-width scrolling and
  /// scrollbar: horizontal padding grows so the content column never exceeds
  /// [maxWidth]. Use as `padding: BbPageWidth.padding(context, base)`.
  static EdgeInsets padding(
    BuildContext context,
    EdgeInsets base, {
    double maxWidth = BbSpacing.mobilePreviewMaxWidth,
  }) {
    final extra = ((MediaQuery.sizeOf(context).width - maxWidth) / 2).clamp(
      0.0,
      double.infinity,
    );
    return base.copyWith(left: base.left + extra, right: base.right + extra);
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
