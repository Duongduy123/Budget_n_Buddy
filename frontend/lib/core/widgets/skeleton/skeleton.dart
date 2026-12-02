import 'package:flutter/material.dart';

import '../../design/design_tokens.dart';

/// Small reusable skeleton-loading kit (P-HARDENING Phase 2).
///
/// Rules this kit enforces:
/// * one shared, bounded pulse per [SkeletonSection] (a single controller, no
///   per-bone tickers); static when the platform asks for reduced motion;
///   it stops by itself after a few cycles and is muted while offstage;
/// * only an opacity pulse (repaint only, no relayout, no blur, no saveLayer
///   beyond the one opacity layer per bone);
/// * bones carry no text or numbers, so a skeleton can never show a fake
///   amount; geometry is supplied by the caller so it matches final content.
///
/// Use skeletons only where the screen has NO authoritative data yet (initial
/// load). Background refresh keeps the loaded data and shows [RefreshBar].
class SkeletonSection extends StatefulWidget {
  final Widget child;

  /// Announced once to assistive technology instead of every bone.
  final String semanticLabel;

  const SkeletonSection({
    super.key,
    required this.child,
    this.semanticLabel = 'Đang tải dữ liệu',
  });

  @override
  State<SkeletonSection> createState() => _SkeletonSectionState();
}

class _SkeletonSectionState extends State<SkeletonSection>
    with SingleTickerProviderStateMixin {
  static const _cycles = 6; // ~6.6 s, then the pulse rests (bounded animation)
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final Animation<double> _opacity = Tween<double>(
    begin: 1.0,
    end: 0.55,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_started) {
      _started = true;
      _controller.repeat(reverse: true, count: _cycles);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: _SkeletonPulse(
            animation: reduce ? null : _opacity,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _SkeletonPulse extends InheritedWidget {
  final Animation<double>? animation;

  const _SkeletonPulse({required this.animation, required super.child});

  static Animation<double>? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_SkeletonPulse>()
      ?.animation;

  @override
  bool updateShouldNotify(_SkeletonPulse old) => old.animation != animation;
}

/// One placeholder shape. Give it the exact size of the content it stands for.
class SkeletonBone extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  final bool circle;

  const SkeletonBone({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
  }) : circle = false;

  /// A text line: [height] approximates the line box of the text it replaces.
  const SkeletonBone.line({super.key, this.width, this.height = 12})
    : radius = 6,
      circle = false;

  const SkeletonBone.circle(double size, {super.key})
    : width = size,
      height = size,
      radius = 0,
      circle = true;

  static Color colorOf(BuildContext context) => BbSurfaceTheme.isDark(context)
      ? Colors.white.withValues(alpha: 0.13)
      : BbColors.mutedStrong.withValues(alpha: 0.14);

  @override
  Widget build(BuildContext context) {
    final bone = SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorOf(context),
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(radius),
        ),
      ),
    );
    final pulse = _SkeletonPulse.of(context);
    return pulse == null ? bone : FadeTransition(opacity: pulse, child: bone);
  }
}

/// Shows [child] normally; while [loading] (first load, no authoritative data)
/// wraps it in a [SkeletonSection] so the [SkeletonBone]s inside pulse together.
class SkeletonWhen extends StatelessWidget {
  final bool loading;
  final String label;
  final Widget child;

  const SkeletonWhen({
    super.key,
    required this.loading,
    required this.child,
    this.label = 'Đang tải dữ liệu',
  });

  @override
  Widget build(BuildContext context) =>
      loading ? SkeletonSection(semanticLabel: label, child: child) : child;
}

/// Placeholder row with the geometry of `TransactionTile` (44 dp icon tile,
/// two text lines, trailing amount; 14/11 dp padding): 66 dp tall.
class SkeletonListRow extends StatelessWidget {
  const SkeletonListRow({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          SkeletonBone(width: 44, height: 44, radius: BbRadii.tile),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBone.line(width: 150, height: 14),
                SizedBox(height: 8),
                SkeletonBone.line(width: 96, height: 11),
              ],
            ),
          ),
          SizedBox(width: 12),
          SkeletonBone.line(width: 64, height: 14),
        ],
      ),
    );
  }
}

/// A stack of [count] [SkeletonListRow]s inside one [SkeletonSection].
class SkeletonRows extends StatelessWidget {
  final int count;
  final String semanticLabel;

  const SkeletonRows({
    super.key,
    this.count = 4,
    this.semanticLabel = 'Đang tải danh sách',
  });

  @override
  Widget build(BuildContext context) {
    return SkeletonSection(
      semanticLabel: semanticLabel,
      child: Column(
        children: [for (var i = 0; i < count; i++) const SkeletonListRow()],
      ),
    );
  }
}

/// Reserved 2 dp strip shown while data that is ALREADY on screen is refreshed
/// in the background. It never moves the content (height is constant), keeps
/// the loaded data visible and is static under reduced motion.
class RefreshBar extends StatelessWidget {
  final bool active;

  const RefreshBar({super.key, required this.active});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: 2,
      child: !active
          ? null
          : (reduce
                ? const ColoredBox(color: Color(0x590A5D4B))
                : const LinearProgressIndicator(
                    minHeight: 2,
                    color: BbColors.emeraldActive,
                    backgroundColor: Colors.transparent,
                  )),
    );
  }
}
