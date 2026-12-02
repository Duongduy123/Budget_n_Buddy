import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../design/app_typography.dart';
import '../navigation/header_actions.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import 'persistent_page_layout.dart';
import '../design/design_tokens.dart';
import 'landscape/landscape_config.dart';
import 'landscape/landscape_time.dart';
import 'landscape/landscape_time_controller.dart';
import 'landscape/living_landscape_painter.dart';
import 'luminous_surfaces.dart';

/// Shared emerald leaf brand mark delegating to the canonical [BbLeafMark].
class BrandLogoMark extends StatelessWidget {
  final double width;
  final double height;
  final Color color;

  const BrandLogoMark({
    super.key,
    this.width = 24,
    this.height = 24,
    this.color = BbColors.brand,
  });

  @override
  Widget build(BuildContext context) {
    return BbLeafMark(size: height);
  }
}

class BrandWordmark extends StatelessWidget {
  final double? fontSize;
  final Color? color;

  const BrandWordmark({super.key, this.fontSize, this.color});

  @override
  Widget build(BuildContext context) {
    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedSize = fontSize ?? metrics.brandSize;
    final textColor = color ?? (isDark ? BbColors.darkInk : BbColors.brand);
    final leafSize = (resolvedSize * 1.22).clamp(22.0, 26.0);

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BbLeafMark(size: leafSize),
          const SizedBox(width: 7),
          Text(
            'Budget&Buddy',
            style: BbTypography.brand(size: resolvedSize, color: textColor),
          ),
        ],
      ),
    );
  }
}

/// Top navigation header matching the canonical Activity bar:
/// emerald leaf + Georgia wordmark and 36x36 luminous glass utility buttons.
class BrandHeader extends StatelessWidget {
  final VoidCallback? onBack;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onAvatarTap;
  final int unreadCount;
  final String? userName;
  final bool showActions;

  const BrandHeader({
    super.key,
    this.onBack,
    this.onNotificationsTap,
    this.onAvatarTap,
    this.unreadCount = 0,
    this.userName,
    this.showActions = true,
  });

  @override
  Widget build(BuildContext context) {
    // The signed-in account's server-confirmed avatar (null without a provider,
    // e.g. isolated widget tests; a null/absent avatar keeps the person icon).
    final avatarUrl = Provider.of<AuthController?>(context)?.user?.avatarUrl;
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          if (onBack != null) ...[
            BbUtilityCircleButton(
              icon: Icons.arrow_back_rounded,
              semanticLabel: 'Quay lại',
              onTap: onBack,
              soft: true,
            ),
            const SizedBox(width: 6),
          ],
          const Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: BrandWordmark(),
            ),
          ),
          if (showActions) ...[
            BbUtilityCircleButton(
              icon: Icons.notifications_none_rounded,
              semanticLabel: unreadCount > 0
                  ? 'Thông báo, $unreadCount chưa đọc'
                  : 'Thông báo',
              onTap:
                  onNotificationsTap ??
                  () => HeaderActions.openNotifications(context),
              showDot: unreadCount > 0,
              soft: true,
            ),
            BbUtilityCircleButton(
              icon: Icons.person_outline_rounded,
              semanticLabel: 'Hồ sơ cá nhân',
              onTap: onAvatarTap ?? () => HeaderActions.openProfile(context),
              avatarUrl: avatarUrl,
            ),
          ],
        ],
      ),
    );
  }
}

/// Time-adaptive top atmosphere backdrop.
/// Uses Cool Luminous diffused sky glow when [coolAtmosphere] is enabled.
class LivingLandscape extends StatelessWidget {
  final double phase;
  final double? height;
  final Color fadeTarget;
  final LandscapeTimeController? timeController;
  final DateTime? timeOverride;
  final bool featherTop;
  final bool coolAtmosphere;

  const LivingLandscape({
    super.key,
    this.phase = 0,
    this.height = 176,
    this.fadeTarget = BbColors.canvas,
    this.timeController,
    this.timeOverride,
    this.featherTop = false,
    this.coolAtmosphere = false,
  });

  Widget _buildCanvas(DateTime effectiveTime) {
    final CustomPainter painter;
    if (coolAtmosphere) {
      final phase = LandscapeTimeCalculator.phaseForTime(effectiveTime);
      painter = _CoolAtmospherePainter(phase: phase);
    } else {
      final config = LandscapeConfigResolver.resolve(effectiveTime);
      final sunProgress = LandscapeTimeCalculator.sunProgress(effectiveTime);
      final moonProgress = LandscapeTimeCalculator.moonProgress(effectiveTime);
      painter = LivingLandscapePainter(
        config: config,
        sunProgress: sunProgress,
        moonProgress: moonProgress,
        fadeTarget: fadeTarget,
        phaseOffset: phase,
        featherTop: featherTop,
      );
    }

    final paint = CustomPaint(painter: painter);

    return ClipRect(
      child: height != null
          ? SizedBox(height: height, width: double.infinity, child: paint)
          : SizedBox.expand(child: paint),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: timeController != null
            ? ListenableBuilder(
                listenable: timeController!,
                builder: (_, _) =>
                    _buildCanvas(timeOverride ?? timeController!.currentTime),
              )
            : _buildCanvas(timeOverride ?? DateTime.now()),
      ),
    );
  }
}

class _CoolAtmospherePainter extends CustomPainter {
  final LandscapePhase phase;
  const _CoolAtmospherePainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final Color accentTint = switch (phase) {
      LandscapePhase.dawn || LandscapePhase.sunset => const Color(0xFFD9CEE8),
      LandscapePhase.night => const Color(0xFFC5DCE6),
      LandscapePhase.morning ||
      LandscapePhase.noon ||
      LandscapePhase.afternoon => const Color(0xFFCDE9E6),
    };

    // Soft feathered atmospheric bloom from top-right fading seamlessly to transparent
    canvas.save();
    canvas.translate(w * 0.78, h * 0.10);
    canvas.scale(w * 0.85, h * 0.90);
    final bloomPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.9,
        colors: [
          accentTint.withValues(alpha: 0.42),
          BbColors.white.withValues(alpha: 0.24),
          accentTint.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 0.9));
    canvas.drawCircle(Offset.zero, 0.9, bloomPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CoolAtmospherePainter oldDelegate) =>
      oldDelegate.phase != phase;
}

/// Clean editorial header combining [BrandHeader] and quiet typography on routine pages.
class EditorialHeaderBlock extends StatelessWidget {
  final String? eyebrow;
  final Widget? eyebrowTrailing;
  final String headline;
  final String? subtitle;
  final Widget? trailingAction;
  final VoidCallback? onBack;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onAvatarTap;
  final int unreadCount;
  final String? userName;
  final bool showActions;
  final double landscapePhase;
  final LandscapeTimeController? landscapeTimeController;
  final bool italicHeadline;

  /// P3-FINAL-06C: render the whole block, only the app bar, or only the
  /// title content (used by the persistent header layout).
  final BbHeaderPart part;

  const EditorialHeaderBlock({
    super.key,
    this.eyebrow,
    this.eyebrowTrailing,
    required this.headline,
    this.subtitle,
    this.trailingAction,
    this.onBack,
    this.onNotificationsTap,
    this.onAvatarTap,
    this.unreadCount = 0,
    this.userName,
    this.showActions = true,
    this.landscapePhase = 0,
    this.landscapeTimeController,
    this.italicHeadline = false,
    this.part = BbHeaderPart.all,
  });

  @override
  Widget build(BuildContext context) {
    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? BbColors.darkInk : BbColors.ink;
    final subtitleColor = isDark ? BbColors.darkMuted : BbColors.muted;

    final appBar = BrandHeader(
      onBack: onBack,
      onNotificationsTap: onNotificationsTap,
      onAvatarTap: onAvatarTap,
      unreadCount: unreadCount,
      userName: userName,
      showActions: showActions,
    );
    if (part == BbHeaderPart.appBar) return appBar;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (part == BbHeaderPart.all) ...[appBar, const SizedBox(height: 12)],
        if (eyebrow != null) ...[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  eyebrow!.toUpperCase(),
                  style: BbTypography.metadata(
                    size: 11,
                    color: subtitleColor,
                    weight: FontWeight.w600,
                  ).copyWith(letterSpacing: 0.9),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (eyebrowTrailing != null) ...[
                const SizedBox(width: 6),
                eyebrowTrailing!,
              ],
            ],
          ),
          const SizedBox(height: 5),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                headline,
                style: BbTypography.pageDisplay(
                  size: metrics.pageTitleSize,
                  color: titleColor,
                  italic: italicHeadline,
                ),
              ),
            ),
            ?trailingAction,
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitle!,
            style: BbTypography.subtitle(size: 13, color: subtitleColor),
          ),
        ],
      ],
    );
  }
}

/// Unified Home Dashboard hero header contained within the same responsive
/// dashboard column as all foreground cards.
class HomeHeroHeader extends StatelessWidget {
  final String? eyebrow;
  final String Function(DateTime time)? eyebrowBuilder;
  final Widget? eyebrowTrailing;
  final String headline;
  final String Function(DateTime time)? headlineBuilder;
  final String? subtitle;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onAvatarTap;
  final int unreadCount;
  final String? userName;
  final LandscapeTimeController landscapeTimeController;
  final Widget? bottomOverlapCard;
  final double topPadding;

  /// P3-FINAL-06C: `content` omits the brand row (rendered fixed by the page);
  /// `appBar` renders only the brand row.
  final BbHeaderPart part;

  const HomeHeroHeader({
    super.key,
    this.eyebrow,
    this.eyebrowBuilder,
    this.eyebrowTrailing,
    required this.headline,
    this.headlineBuilder,
    this.subtitle,
    this.onNotificationsTap,
    this.onAvatarTap,
    this.unreadCount = 0,
    this.userName,
    required this.landscapeTimeController,
    this.bottomOverlapCard,
    this.topPadding = 12,
    this.part = BbHeaderPart.all,
  });

  @override
  Widget build(BuildContext context) {
    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? BbColors.darkInk : BbColors.ink;
    final subtitleColor = isDark ? BbColors.darkMuted : BbColors.mutedStrong;

    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: bottomOverlapCard != null ? 56 : 0,
          child: LivingLandscape(
            height: null,
            timeController: landscapeTimeController,
            coolAtmosphere: true,
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: topPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (part != BbHeaderPart.content) ...[
                BrandHeader(
                  onNotificationsTap: onNotificationsTap,
                  onAvatarTap: onAvatarTap,
                  unreadCount: unreadCount,
                  userName: userName,
                ),
                const SizedBox(height: 14),
              ],
              if (part != BbHeaderPart.appBar)
                ListenableBuilder(
                  listenable: landscapeTimeController,
                  builder: (context, _) {
                    final effectiveTime = landscapeTimeController.currentTime;
                    final resolvedEyebrow =
                        eyebrowBuilder?.call(effectiveTime) ?? eyebrow;
                    final resolvedHeadline =
                        headlineBuilder?.call(effectiveTime) ?? headline;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (resolvedEyebrow != null) ...[
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  resolvedEyebrow.toUpperCase(),
                                  style: BbTypography.metadata(
                                    size: 11,
                                    color: subtitleColor,
                                    weight: FontWeight.w600,
                                  ).copyWith(letterSpacing: 0.9),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (eyebrowTrailing != null) ...[
                                const SizedBox(width: 6),
                                eyebrowTrailing!,
                              ],
                            ],
                          ),
                          const SizedBox(height: 5),
                        ],
                        Text(
                          resolvedHeadline,
                          style: BbTypography.pageDisplay(
                            size: metrics.isCompact ? 26 : 28,
                            color: titleColor,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              if (part != BbHeaderPart.appBar && subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: BbTypography.subtitle(
                    size: 13.5,
                    color: subtitleColor,
                  ),
                ),
              ],
              if (part == BbHeaderPart.appBar)
                const SizedBox(height: 0)
              else if (bottomOverlapCard != null) ...[
                // This header is fixed: on a short viewport (e.g. 1280x800) the
                // gap above the hero card tightens (12 dp, was 16) so the header
                // stays under half the height; taller viewports keep 16 dp.
                SizedBox(
                  height: MediaQuery.sizeOf(context).height < 820 ? 12 : 16,
                ),
                bottomOverlapCard!,
              ] else
                const SizedBox(height: 14),
            ],
          ),
        ),
      ],
    );
  }
}
