import 'package:flutter/material.dart';

import '../design/design_tokens.dart';

/// Which part of a split header to render (P3-FINAL-06C).
enum BbHeaderPart {
  /// App bar and page content together (legacy behaviour).
  all,

  /// Only the brand/navigation row.
  appBar,

  /// Only the title/primary content, without the app bar.
  content,
}

/// Persistent Context Header layout: a fixed app bar and fixed primary block
/// above ONE vertically scrollable Body + Tail region.
///
/// Strategy (no overlay, no compensating offsets): `Column[appBar, primary,
/// Expanded(CustomScrollView)]`. The scroll viewport therefore starts exactly
/// below the header, so a pinned sliver (e.g. Event Details tabs) pins at the
/// header boundary.
///
/// Fallback policy: when the viewport is short or the text scale is large the
/// primary block would eat the body, so it moves *into* the scroll region
/// (first item) while the app bar stays fixed. Navigation is never hidden and
/// no information is removed.
class BbPersistentPage extends StatefulWidget {
  /// Fixed navigation row (back, brand, notification/profile or overflow).
  final Widget appBar;

  /// Page-specific primary information. Fixed on normal viewports, first
  /// scroll item on compact ones.
  final Widget? primary;

  /// Body + Tail slivers (already padded by the caller).
  final List<Widget> slivers;

  final double gutter;

  /// Extra space reserved at the very end of the scroll region (dock/CTA).
  final double bottomInset;

  /// Whether the layout adds the top safe-area inset itself.
  final bool useSafeTop;

  final double topPadding;
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;
  final bool isDark;

  /// The fixed header may take at most this share of the viewport height
  /// before the primary block moves into the scroll region.
  static const double maxHeaderShare = 0.5;

  const BbPersistentPage({
    super.key,
    required this.appBar,
    required this.slivers,
    required this.gutter,
    this.primary,
    this.bottomInset = 0,
    this.useSafeTop = true,
    this.topPadding = 12,
    this.onRefresh,
    this.controller,
    this.isDark = false,
  });

  /// Static part of the fallback rule: short viewport (< 700 dp, e.g. 390x640)
  /// or enlarged text (>= 1.3x). The layout adds a measured rule on top (the
  /// header may not exceed [maxHeaderShare] of the viewport).
  static bool isCompact(BuildContext context) {
    final mq = MediaQuery.of(context);
    final scale = mq.textScaler.scale(100) / 100;
    return mq.size.height < 700 || scale > 1.3;
  }

  @override
  State<BbPersistentPage> createState() => _BbPersistentPageState();
}

class _BbPersistentPageState extends State<BbPersistentPage> {
  final GlobalKey _primaryKey = GlobalKey();
  final GlobalKey _appBarKey = GlobalKey();

  /// Natural height of the primary block, measured wherever it is laid out.
  double _primaryH = 0;
  double _appBarH = 0;

  void _measure() {
    if (!mounted) return;
    final p = _primaryKey.currentContext?.size?.height ?? _primaryH;
    final a = _appBarKey.currentContext?.size?.height ?? _appBarH;
    if ((p - _primaryH).abs() > 0.5 || (a - _appBarH).abs() > 0.5) {
      setState(() {
        _primaryH = p;
        _appBarH = a;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final top = widget.useSafeTop ? mq.padding.top : 0.0;
    final gutter = widget.gutter;
    final hasPrimary = widget.primary != null;

    final fixedHeaderH =
        top +
        widget.topPadding +
        _appBarH +
        (hasPrimary ? 12 + _primaryH : 0) +
        10;
    final compact =
        BbPersistentPage.isCompact(context) ||
        (hasPrimary &&
            _primaryH > 0 &&
            fixedHeaderH > mq.size.height * BbPersistentPage.maxHeaderShare);

    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());

    final primaryBox = hasPrimary
        ? KeyedSubtree(key: _primaryKey, child: widget.primary!)
        : null;

    Widget scroll = CustomScrollView(
      controller: widget.controller,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (compact && primaryBox != null)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 12),
            sliver: SliverToBoxAdapter(child: primaryBox),
          ),
        ...widget.slivers,
        if (widget.bottomInset > 0)
          SliverToBoxAdapter(child: SizedBox(height: widget.bottomInset)),
      ],
    );
    if (widget.onRefresh != null) {
      scroll = RefreshIndicator(
        color: BbColors.forest,
        onRefresh: widget.onRefresh!,
        child: scroll,
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(gutter, widget.topPadding, gutter, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KeyedSubtree(key: _appBarKey, child: widget.appBar),
                if (!compact && primaryBox != null) ...[
                  const SizedBox(height: 12),
                  primaryBox,
                ],
                const SizedBox(height: 10),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: scroll),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: IgnorePointer(
                    child: _HeaderEdge(isDark: widget.isDark),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Delicate, static header/body boundary: a hairline highlight plus a short
/// soft shadow. No blur, no animation.
class _HeaderEdge extends StatelessWidget {
  final bool isDark;
  const _HeaderEdge({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final hairline = isDark ? const Color(0x14FFFFFF) : const Color(0xB3FFFFFF);
    final shade = isDark ? const Color(0x59000000) : const Color(0x0F0B3B34);
    return SizedBox(
      height: 9,
      child: DecoratedBox(
        key: const ValueKey('persistent_header_edge'),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: hairline, width: 1)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [shade, shade.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}
