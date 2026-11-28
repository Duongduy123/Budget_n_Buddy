import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/amount_text.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../domain/entities/wallet.dart';

/// Maximum number of cards stored per user in the Wallet Card Stack.
const int kMaxWalletStackCards = 8;

/// Maximum visible depth level from the focused card (0 = focus, 1 = adjacent, 2 = distant).
const double kMaxVisibleCardDepth = 2.0;

/// Cards beyond this continuous distance are omitted completely (hidden & non-interactive).
const double _kExitDepthThreshold = 2.65;

/// Interactive Apple-Wallet-inspired vertical card stack.
///
/// Supports:
/// - Vertical drag with momentum/snap
/// - Mouse wheel / trackpad vertical scroll
/// - Tap any card to smoothly bring it into the foremost focus layer
/// - Dynamic z-index sorting so the focused card always occupies the top layer
///   while surrounding cards progressively recede in scale and opacity.
class WalletCardStack extends StatefulWidget {
  final List<Wallet> wallets;
  final int focusedIndex;
  final ValueChanged<int> onFocusedIndexChanged;
  final ValueChanged<Wallet>? onFocusedCardTap;

  const WalletCardStack({
    super.key,
    required this.wallets,
    required this.focusedIndex,
    required this.onFocusedIndexChanged,
    this.onFocusedCardTap,
  });

  @override
  State<WalletCardStack> createState() => _WalletCardStackState();
}

class _WalletCardStackState extends State<WalletCardStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _snapCtrl;
  Animation<double>? _snapAnim;
  late double _scrollPos;
  bool _isDragging = false;

  List<Wallet> get _visibleWallets =>
      widget.wallets.take(kMaxWalletStackCards).toList(growable: false);

  @override
  void initState() {
    super.initState();
    final maxIdx = math.max(0, _visibleWallets.length - 1);
    _scrollPos = widget.focusedIndex.clamp(0, maxIdx).toDouble();
    _snapCtrl =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 340),
        )..addListener(() {
          if (_snapAnim != null) {
            setState(() => _scrollPos = _snapAnim!.value);
          }
        });
  }

  @override
  void didUpdateWidget(covariant WalletCardStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    final maxIdx = math.max(0, _visibleWallets.length - 1);
    if (_scrollPos > maxIdx) {
      _scrollPos = maxIdx.toDouble();
    }
    if (!_isDragging &&
        !_snapCtrl.isAnimating &&
        widget.focusedIndex != oldWidget.focusedIndex &&
        widget.focusedIndex >= 0 &&
        widget.focusedIndex <= maxIdx) {
      _animateTo(widget.focusedIndex.toDouble());
    }
  }

  @override
  void dispose() {
    _snapCtrl.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    final maxIdx = math.max(0, _visibleWallets.length - 1).toDouble();
    final clamped = target.clamp(0.0, maxIdx);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final targetIndex = clamped.round();
    if (targetIndex != widget.focusedIndex) {
      widget.onFocusedIndexChanged(targetIndex);
    }

    if (reduceMotion) {
      _snapCtrl.stop();
      setState(() => _scrollPos = clamped);
      return;
    }

    _snapAnim = Tween<double>(begin: _scrollPos, end: clamped).animate(
      CurvedAnimation(parent: _snapCtrl, curve: BbMotion.expansionCurve),
    );
    _snapCtrl.forward(from: 0);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_visibleWallets.length <= 1) return;
    _snapCtrl.stop();
    _isDragging = true;
    final maxIdx = (_visibleWallets.length - 1).toDouble();
    // Dragging down moves earlier cards toward focus; dragging up advances forward.
    final delta = -details.delta.dy / 78.0;
    setState(() {
      _scrollPos = (_scrollPos + delta).clamp(-0.25, maxIdx + 0.25);
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    _isDragging = false;
    if (_visibleWallets.isEmpty) return;
    final velocity = details.velocity.pixelsPerSecond.dy;
    final momentumShift = (-velocity / 1100.0).clamp(-1.6, 1.6);
    final target = (_scrollPos + momentumShift).roundToDouble();
    _animateTo(target);
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent && _visibleWallets.length > 1) {
      final step = event.scrollDelta.dy > 0 ? 1 : -1;
      final target = (_scrollPos.round() + step).clamp(
        0,
        _visibleWallets.length - 1,
      );
      _animateTo(target.toDouble());
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = _visibleWallets;
    if (cards.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final cardHeight = maxWidth < 340 ? 168.0 : 182.0;
        const double step1 = 46.0;
        const double step2 = 28.0;
        const shadowTopPad = 14.0;
        const shadowBottomPad = 18.0;

        // Viewport height adapts tightly to 1, 2, or 3+ cards without wasting space
        final double maxReach = cards.length >= 3
            ? (step1 + step2)
            : (cards.length == 2 ? step1 : 0.0);
        final viewportHeight =
            cardHeight + maxReach * 2 + shadowTopPad + shadowBottomPad;
        final centerTop = shadowTopPad + maxReach;

        // Only build cards within the 3 visible depth levels (+ smooth exit margin)
        final orderedIndices =
            [
              for (var i = 0; i < cards.length; i++)
                if ((i - _scrollPos).abs() < _kExitDepthThreshold) i,
            ]..sort((a, b) {
              final distA = (a - _scrollPos).abs();
              final distB = (b - _scrollPos).abs();
              final cmp = distB.compareTo(distA);
              return cmp != 0 ? cmp : a.compareTo(b);
            });

        final activeRoundIndex = _scrollPos.round().clamp(0, cards.length - 1);

        return ClipRect(
          child: Listener(
            onPointerSignal: _handlePointerSignal,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: _handleDragUpdate,
              onVerticalDragEnd: _handleDragEnd,
              child: SizedBox(
                height: viewportHeight,
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.topCenter,
                  clipBehavior: Clip.hardEdge,
                  children: [
                    for (final i in orderedIndices)
                      _buildPositionedCard(
                        index: i,
                        wallet: cards[i],
                        isFocused: i == activeRoundIndex,
                        cardHeight: cardHeight,
                        centerTop: centerTop,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPositionedCard({
    required int index,
    required Wallet wallet,
    required bool isFocused,
    required double cardHeight,
    required double centerTop,
  }) {
    final distance = index - _scrollPos;
    final absDist = distance.abs();

    // Bidirectional depth fan: Level 1 at ±46dp, Level 2 at ±74dp
    final signedStep = distance >= 0 ? 1.0 : -1.0;
    final offsetY =
        signedStep *
        (math.min(absDist, 1.0) * 46.0 + math.max(0.0, absDist - 1.0) * 28.0);

    // Level 0 = 1.00, Level 1 = 0.93, Level 2 = 0.86
    final scale = (1.0 - absDist * 0.07).clamp(0.80, 1.0);

    // Keep Level 0..2 fully opaque so underlying text/balances never bleed through;
    // smoothly fade only while exiting beyond Level 2.
    final opacity = absDist <= kMaxVisibleCardDepth
        ? 1.0
        : (1.0 -
                  (absDist - kMaxVisibleCardDepth) /
                      (_kExitDepthThreshold - kMaxVisibleCardDepth))
              .clamp(0.0, 1.0);

    return Positioned(
      top: centerTop + offsetY,
      left: 6,
      right: 6,
      child: IgnorePointer(
        ignoring: absDist > kMaxVisibleCardDepth + 0.1,
        child: Opacity(
          opacity: opacity,
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.center,
            child: _PhysicalWalletCard(
              key: ValueKey('wallet_stack_card_${wallet.id ?? index}'),
              wallet: wallet,
              index: index,
              height: cardHeight,
              isFocused: isFocused,
              onTap: () {
                if (!isFocused) {
                  _animateTo(index.toDouble());
                } else {
                  widget.onFocusedCardTap?.call(wallet);
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Maps a [Wallet] and its deck position to a canonical P3.1 [BbCardMaterial].
BbCardMaterial resolveWalletCardMaterial(Wallet wallet, int index) {
  final type = wallet.walletType.toUpperCase();
  final provider = (wallet.provider ?? '').toUpperCase();
  final nameLower = wallet.name.toLowerCase();

  if (type == 'CREDIT_CARD') {
    return BbCardMaterial.glacierPlatinum;
  }
  if (type == 'E_WALLET' ||
      provider.contains('MOMO') ||
      provider.contains('ZALO') ||
      provider.contains('VNPAY')) {
    return BbCardMaterial.lavenderTitanium;
  }
  if (type == 'BANK' ||
      provider.contains('TECH') ||
      provider.contains('VIETCOM') ||
      provider.contains('MBBANK')) {
    if (wallet.defaultWallet ||
        provider.contains('TECH') ||
        provider.contains('VIETCOM') ||
        index.isEven) {
      return BbCardMaterial.emeraldObsidian;
    }
    return BbCardMaterial.glacierPlatinum;
  }
  if (nameLower.contains('tiết kiệm') || nameLower.contains('saving')) {
    return BbCardMaterial.savingsPearl;
  }

  const cashMaterials = [
    BbCardMaterial.savingsPearl,
    BbCardMaterial.glacierPlatinum,
    BbCardMaterial.lavenderTitanium,
    BbCardMaterial.emeraldObsidian,
  ];
  return cashMaterials[index % cashMaterials.length];
}

class _PhysicalWalletCard extends StatelessWidget {
  final Wallet wallet;
  final int index;
  final double height;
  final bool isFocused;
  final VoidCallback onTap;

  const _PhysicalWalletCard({
    super.key,
    required this.wallet,
    required this.index,
    required this.height,
    required this.isFocused,
    required this.onTap,
  });

  bool _usesPhysicalChip() {
    final type = wallet.walletType.toUpperCase();
    return type == 'BANK' || type == 'CREDIT_CARD';
  }

  String _subtitleLabel() {
    final masked = wallet.maskedAccount?.trim() ?? '';
    final typeLabel = switch (wallet.walletType.toUpperCase()) {
      'BANK' => 'Tài khoản ngân hàng',
      'E_WALLET' => 'Ví điện tử',
      'CREDIT_CARD' => 'Thẻ tín dụng',
      _ => 'Tiền mặt',
    };
    final provider = (wallet.provider ?? '').trim();
    if (masked.isNotEmpty) {
      return provider.isNotEmpty && provider.toUpperCase() != 'MANUAL'
          ? '$provider • $masked'
          : masked;
    }
    if (provider.isNotEmpty && provider.toUpperCase() != 'MANUAL') {
      return '$typeLabel • $provider';
    }
    return typeLabel;
  }

  @override
  Widget build(BuildContext context) {
    final material = resolveWalletCardMaterial(wallet, index);
    final spec = BbFinancialCardSpec.resolve(material);
    final ambient = material == BbCardMaterial.glacierPlatinum
        ? BbAmbientAccent.aqua
        : null;
    final isPhysical = _usesPhysicalChip();
    final subtitle = _subtitleLabel();

    return SizedBox(
      height: height,
      child: FinancialCardSurface(
        material: material,
        ambientAccent: ambient,
        borderRadius: 20,
        padding: const EdgeInsets.fromLTRB(18, 15, 18, 15),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BUDGET&BUDDY',
                        style: BbTypography.metadata(
                          size: 10,
                          color: spec.mutedInk,
                          weight: FontWeight.w600,
                        ).copyWith(letterSpacing: 1.15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 1),
                      Text(
                        wallet.name,
                        style: BbTypography.label(
                          size: 17.5,
                          color: spec.primaryInk,
                          weight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (wallet.defaultWallet) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: spec.badgeBg,
                      borderRadius: BorderRadius.circular(BbRadii.pill),
                    ),
                    child: Text(
                      'Mặc định',
                      style: BbTypography.metadata(
                        size: 10.5,
                        color: spec.badgeFg,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (isPhysical)
                  BbEmvChipGraphic(
                    baseColor: spec.chipFill,
                    width: 32,
                    height: 22,
                  )
                else
                  BbWalletOutlineSymbol(
                    color: spec.primaryInk,
                    width: 30,
                    height: 21,
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    subtitle,
                    style: BbTypography.metadata(
                      size: 11.5,
                      color: spec.mutedInk,
                      weight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Số dư khả dụng',
                        style: BbTypography.metadata(
                          size: 11,
                          color: spec.mutedInk,
                          weight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 1),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: AmountText(
                          amount: wallet.balance,
                          style: BbTypography.secondaryAmount(
                            size: 22.5,
                            color: spec.primaryInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                BbCardLeafWatermark(color: spec.watermarkColor, size: 26),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
