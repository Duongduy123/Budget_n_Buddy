import 'package:flutter/material.dart';

import '../design/app_typography.dart';
import '../design/design_tokens.dart';
import 'mascot_avatar.dart';

/// Cool Luminous Soft Glass floating navigation dock [Trang chủ | Hoạt động | + | Cài đặt]
/// paired with a matching detached Buddy Assistant capsule [Trợ lý].
///
/// Derives its width and gutters from parent layout constraints so it always
/// aligns cleanly inside `BbCanvasShell`.
class FloatingNavigationDock extends StatelessWidget {
  final int activeIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onAddPressed;

  const FloatingNavigationDock({
    super.key,
    required this.activeIndex,
    required this.onSelectTab,
    required this.onAddPressed,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isBuddyActive = activeIndex == 3;

    final surfaceColor = isDark
        ? BbColors.darkSurface.withValues(alpha: 0.94)
        : BbColors.popupBg.withValues(alpha: 0.94);
    final surfaceBorder = isDark
        ? BbColors.darkBorder
        : BbColors.glassBorderHover;
    final activePillColor = isDark
        ? BbColors.emeraldActive
        : BbColors.selectedOptionFill;
    final activeInk = isDark ? BbColors.white : BbColors.emeraldActive;
    final inactiveInk = isDark ? BbColors.darkMuted : BbColors.inkControl;
    final dockShadows = isDark ? BbShadows.dock : BbShadows.floatingCard;

    return LayoutBuilder(
      builder: (context, constraints) {
        final parentWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final metrics = BbLayoutMetrics.fromWidth(parentWidth);
        final isCompact = metrics.isCompact;
        final assistantWidth = isCompact ? 62.0 : 66.0;
        final addSize = isCompact ? 44.0 : 46.0;
        final capsuleGap = isCompact ? 6.0 : 8.0;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            metrics.gutter,
            0,
            metrics.gutter,
            bottomInset + BbSpacing.dockBottomMargin,
          ),
          child: Row(
            children: [
              // Main 4-item pill: Trang chủ | Hoạt động | (+) | Cài đặt
              Expanded(
                child: Container(
                  height: BbSpacing.dockHeight,
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(BbRadii.pill),
                    border: Border.all(color: surfaceBorder, width: 1.0),
                    boxShadow: dockShadows,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 5,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _DockItem(
                          label: 'Trang chủ',
                          icon: Icons.home_outlined,
                          activeIcon: Icons.home_rounded,
                          isActive: activeIndex == 0,
                          isCompact: isCompact,
                          activeBg: activePillColor,
                          activeColor: activeInk,
                          inactiveColor: inactiveInk,
                          onTap: () => onSelectTab(0),
                        ),
                      ),
                      Expanded(
                        child: _DockItem(
                          label: 'Hoạt động',
                          icon: Icons.receipt_long_outlined,
                          activeIcon: Icons.receipt_long_rounded,
                          isActive: activeIndex == 1,
                          isCompact: isCompact,
                          activeBg: activePillColor,
                          activeColor: activeInk,
                          inactiveColor: inactiveInk,
                          onTap: () => onSelectTab(1),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompact ? 3 : 4,
                        ),
                        child: Semantics(
                          label: 'Thêm chi tiêu mới',
                          button: true,
                          child: Material(
                            color: BbColors.emeraldActive,
                            shape: const CircleBorder(),
                            elevation: 0,
                            child: InkWell(
                              onTap: onAddPressed,
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: addSize,
                                height: addSize,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: BbColors.white.withValues(
                                      alpha: 0.82,
                                    ),
                                    width: 1.2,
                                  ),
                                  boxShadow: BbShadows.activeCapsule,
                                ),
                                child: const Icon(
                                  Icons.add_rounded,
                                  color: BbColors.white,
                                  size: 24,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _DockItem(
                          label: 'Cài đặt',
                          icon: Icons.settings_outlined,
                          activeIcon: Icons.settings_rounded,
                          isActive: activeIndex == 2,
                          isCompact: isCompact,
                          activeBg: activePillColor,
                          activeColor: activeInk,
                          inactiveColor: inactiveInk,
                          onTap: () => onSelectTab(2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              SizedBox(width: capsuleGap),

              // Detached AI Assistant Buddy Capsule with Mascot Icon
              Semantics(
                selected: isBuddyActive,
                button: true,
                label: 'Trợ lý',
                child: InkWell(
                  onTap: () => onSelectTab(3),
                  borderRadius: BorderRadius.circular(BbRadii.pill),
                  child: AnimatedContainer(
                    duration: reduceMotion ? Duration.zero : BbMotion.control,
                    curve: BbMotion.defaultCurve,
                    height: BbSpacing.dockHeight,
                    width: assistantWidth,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(BbRadii.pill),
                      color: isBuddyActive ? activePillColor : surfaceColor,
                      border: Border.all(
                        color: isBuddyActive
                            ? BbColors.emeraldActive.withValues(alpha: 0.72)
                            : surfaceBorder,
                        width: isBuddyActive ? 1.2 : 1.0,
                      ),
                      boxShadow: dockShadows,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const BudgetMascotAvatar(size: 24),
                        const SizedBox(height: 2),
                        Text(
                          'Trợ lý',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BbTypography.navLabel(
                            size: isCompact ? 10.5 : 11,
                            color: isBuddyActive ? activeInk : inactiveInk,
                            weight: isBuddyActive
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DockItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool isActive;
  final bool isCompact;
  final Color activeBg;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  const _DockItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.isActive,
    required this.isCompact,
    required this.activeBg,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      selected: isActive,
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BbRadii.pill),
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : BbMotion.control,
          curve: BbMotion.defaultCurve,
          height: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 2 : 4,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: isActive ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(BbRadii.pill),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isActive ? activeIcon : icon,
                size: 20,
                color: isActive ? activeColor : inactiveColor,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BbTypography.navLabel(
                  size: isCompact ? 10.5 : 11,
                  color: isActive ? activeColor : inactiveColor,
                  weight: isActive ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
