import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/amount_text.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../domain/entities/wallet.dart';

/// Maximum number of cards stored per user in the Wallet deck.
const int kMaxWalletStackCards = 8;

/// Design 3 geometry (VISUAL_COMPOSITION_GUIDELINES.md, "Wallet horizontal deck").
const double kWalletDeckWidthFactor = 0.72;
const double kWalletDeckAspect = 1.66;
const double kWalletDeckNeighborScale = 0.84;
const double kWalletDeckSpacingFactor = 0.60;
const double kWalletDeckStageExtra = 18.0;
const Duration kWalletDeckDuration = Duration(milliseconds: 230);

/// Cards farther than this (in card slots) from the focus are not built.
const double _kExitDistance = 1.65;

/// Design 3 horizontal wallet deck.
///
/// Selected card = 0.72 of the stage width, aspect 1.66; immediate neighbors
/// are scaled 0.84 and centered +-0.60w away on the SAME horizontal centerline.
/// Every card renders the real wallet through the locked P3.2
/// [FinancialCardSurface]; nothing is faded or replaced by placeholders.
/// Supports horizontal swipe / mouse drag with snap, tap-to-select neighbors,
/// previous / next buttons, pagination dots and keyboard arrows. Vertical
/// gestures are untouched so the page keeps scrolling.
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
  late final AnimationController _ctrl;
  Animation<double>? _anim;

  /// Continuous scroll position in card slots. Only the stage subscribes.
  late final ValueNotifier<double> _pos;
  bool _isDragging = false;
  int _dragStartIdx = 0;
  final FocusNode _focus = FocusNode(debugLabel: 'wallet_deck');
  double _slotPx = 1;

  /// All wallets are shown (never silently truncated; the 8-wallet limit is a
  /// business rule enforced where wallets are created, not a render cap).
  List<Wallet> get _cards => widget.wallets;

  int get _maxIdx => math.max(0, _cards.length - 1);

  /// 3+ wallets wrap around; 2 wallets clamp (no duplicated cards); 1 is static.
  bool get _circular => _cards.length >= 3;

  int _wrap(int i) {
    final n = _cards.length;
    return n == 0 ? 0 : ((i % n) + n) % n;
  }

  /// Signed shortest slot distance of card [i] from [pos].
  double _rel(int i, double pos) {
    if (!_circular) return i - pos;
    final n = _cards.length;
    var d = (i - pos) % n;
    if (d > n / 2) d -= n;
    return d;
  }

  /// Unbounded scroll target that lands on card [index] by the shortest way.
  double _targetFor(int index) {
    final base = _pos.value.round();
    if (!_circular) return index.toDouble();
    return base + _rel(index, base.toDouble());
  }

  @override
  void initState() {
    super.initState();
    _pos = ValueNotifier<double>(
      widget.focusedIndex.clamp(0, _maxIdx).toDouble(),
    );
    _ctrl = AnimationController(vsync: this, duration: kWalletDeckDuration)
      ..addListener(() {
        final a = _anim;
        if (a != null) _pos.value = a.value;
      });
  }

  @override
  void didUpdateWidget(covariant WalletCardStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_cards.isEmpty) return;
    if (!_circular && _pos.value > _maxIdx) _pos.value = _maxIdx.toDouble();
    final focus = widget.focusedIndex.clamp(0, _maxIdx);
    if (!_isDragging &&
        !_ctrl.isAnimating &&
        (_wrap(_pos.value.round()) != focus ||
            (_pos.value - _pos.value.round()).abs() > 0.001)) {
      _settleTo(_targetFor(focus), notify: false);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _pos.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Animates (or jumps, when reduced motion is on) to [target].
  void _settleTo(double target, {bool notify = true}) {
    final dest = _circular ? target : target.clamp(0.0, _maxIdx.toDouble());
    final idx = _wrap(dest.round());
    if (notify && idx != widget.focusedIndex) {
      widget.onFocusedIndexChanged(idx);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctrl.stop();
      _pos.value = dest;
      return;
    }
    _anim = Tween<double>(
      begin: _pos.value,
      end: dest,
    ).animate(CurvedAnimation(parent: _ctrl, curve: BbMotion.easeCurve));
    _ctrl.forward(from: 0);
  }

  void _step(int delta) {
    if (_cards.length < 2) return;
    _settleTo(_pos.value.round() + delta.toDouble());
  }

  void _onDragStart(DragStartDetails _) {
    _ctrl.stop();
    _isDragging = true;
    _dragStartIdx = _pos.value.round();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (_cards.length < 2) return;
    final next = _pos.value - d.delta.dx / _slotPx;
    _pos.value = _circular ? next : next.clamp(-0.2, _maxIdx + 0.2);
  }

  void _onDragEnd(DragEndDetails d) {
    _isDragging = false;
    if (_cards.isEmpty) return;
    // Page-style snap: nearest slot, or one slot in the flick direction.
    var target = _pos.value.round();
    final vx = d.velocity.pixelsPerSecond.dx;
    if (target == _dragStartIdx && vx.abs() > 450) {
      target += vx < 0 ? 1 : -1;
    }
    _settleTo(target.toDouble());
  }

  void _onCardTap(int index) {
    if (index == _wrap(_pos.value.round())) {
      widget.onFocusedCardTap?.call(_cards[index]);
    } else {
      _settleTo(_targetFor(index));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    if (cards.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final stageW = constraints.maxWidth;
        final cardW = stageW * kWalletDeckWidthFactor;
        final cardH = cardW / kWalletDeckAspect;
        final stageH = cardH + kWalletDeckStageExtra;
        _slotPx = cardW * kWalletDeckSpacingFactor;

        // Built once per data/layout change; the stage only re-positions them.
        final built = <int, Widget>{
          for (var i = 0; i < cards.length; i++)
            i: KeyedSubtree(
              key: ValueKey('wallet_stack_card_${cards[i].id ?? i}'),
              child: _PhysicalWalletCard(
                wallet: cards[i],
                index: i,
                height: cardH,
                onTap: () => _onCardTap(i),
              ),
            ),
        };

        final stage = GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: _onDragStart,
          onHorizontalDragUpdate: _onDragUpdate,
          onHorizontalDragEnd: _onDragEnd,
          child: SizedBox(
            width: stageW,
            height: stageH,
            child: ClipRect(
              clipper: _DeckClipper(),
              child: ValueListenableBuilder<double>(
                valueListenable: _pos,
                builder: (context, pos, _) {
                  final order =
                      [
                        for (var i = 0; i < cards.length; i++)
                          if (_rel(i, pos).abs() < _kExitDistance) i,
                      ]..sort((a, b) {
                        final c = _rel(
                          b,
                          pos,
                        ).abs().compareTo(_rel(a, pos).abs());
                        return c != 0 ? c : a.compareTo(b);
                      });
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final i in order)
                        _positioned(
                          i,
                          pos,
                          built[i]!,
                          stageW,
                          stageH,
                          cardW,
                          cardH,
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                    _step(-1),
                const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                    _step(1),
              },
              child: Focus(
                focusNode: _focus,
                child: Listener(
                  onPointerDown: (_) => _focus.requestFocus(),
                  child: stage,
                ),
              ),
            ),
            if (cards.length > 1) ...[
              const SizedBox(height: 2),
              _DeckControls(
                count: cards.length,
                position: _pos,
                onPrev: () => _step(-1),
                onNext: () => _step(1),
                circular: _circular,
                onDot: (i) => _settleTo(_targetFor(i)),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _positioned(
    int i,
    double pos,
    Widget card,
    double stageW,
    double stageH,
    double cardW,
    double cardH,
  ) {
    final d = _rel(i, pos);
    final absD = d.abs();
    final scale = 1.0 - (1.0 - kWalletDeckNeighborScale) * math.min(absD, 1.0);
    // Same centerline (y) for every card; only x differs.
    final centerX = stageW / 2 + d * cardW * kWalletDeckSpacingFactor;
    return Positioned(
      key: ValueKey('wallet_slot_$i'),
      left: centerX - cardW / 2,
      top: (stageH - cardH) / 2,
      width: cardW,
      height: cardH,
      child: IgnorePointer(
        ignoring: absD > 1.25,
        child: Transform.scale(scale: scale, child: card),
      ),
    );
  }
}

/// Clips only horizontally (edge peeks); keeps card shadows vertically.
class _DeckClipper extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -48, size.width, size.height + 48);

  @override
  bool shouldReclip(covariant CustomClipper<Rect> oldClipper) => false;
}

class _DeckControls extends StatelessWidget {
  final int count;
  final ValueListenable<double> position;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final ValueChanged<int> onDot;
  final bool circular;

  const _DeckControls({
    required this.count,
    required this.circular,
    required this.position,
    required this.onPrev,
    required this.onNext,
    required this.onDot,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: position,
      builder: (context, pos, _) {
        final r = pos.round();
        final active = circular
            ? ((r % count) + count) % count
            : r.clamp(0, count - 1);
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: 'Ví trước',
              onPressed: (circular || active > 0) ? onPrev : null,
              icon: const Icon(Icons.chevron_left_rounded),
              color: BbColors.brand,
            ),
            const SizedBox(width: 22),
            for (var i = 0; i < count; i++)
              Semantics(
                button: true,
                selected: i == active,
                label: 'Chọn ví ${i + 1} trên $count',
                child: InkResponse(
                  onTap: () => onDot(i),
                  radius: 16,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 12,
                    ),
                    child: AnimatedContainer(
                      duration: kWalletDeckDuration,
                      width: i == active ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: i == active
                            ? BbColors.emeraldActive
                            : BbColors.mutedStrong.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 22),
            IconButton(
              tooltip: 'Ví sau',
              onPressed: (circular || active < count - 1) ? onNext : null,
              icon: const Icon(Icons.chevron_right_rounded),
              color: BbColors.brand,
            ),
          ],
        );
      },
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
  final VoidCallback onTap;

  const _PhysicalWalletCard({
    required this.wallet,
    required this.index,
    required this.height,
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

    // Card geometry is dictated by the deck (aspect 1.66); small decks use a
    // tighter inner rhythm instead of scaling text.
    final compact = height < 142;
    final nameSize = compact ? 15.5 : 17.5;
    final amountSize = compact ? 19.0 : 22.5;
    final gap = compact ? 6.0 : 12.0;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: compact ? 1.0 : 1.15,
      child: SizedBox(
        height: height,
        child: FinancialCardSurface(
          material: material,
          ambientAccent: ambient,
          borderRadius: 20,
          padding: EdgeInsets.fromLTRB(
            18,
            compact ? 12 : 15,
            18,
            compact ? 12 : 15,
          ),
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
                        if (!compact) ...[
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
                        ],
                        Text(
                          wallet.name,
                          style: BbTypography.label(
                            size: nameSize,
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
              SizedBox(height: gap),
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
                              size: amountSize,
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
      ),
    );
  }
}
