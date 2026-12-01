import '../../../../core/utils/vnd_amount.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/ivory_panel.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../core/widgets/mascot_avatar.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../budgets/presentation/controllers/budget_controller.dart';
import '../../../notifications/presentation/controllers/notification_controller.dart';
import '../../../notifications/presentation/pages/notifications_sheet.dart';
import '../../data/models/buddy_chat_message.dart';
import '../controllers/buddy_controller.dart';
import '../widgets/buddy_action_card.dart';
import '../widgets/buddy_itinerary_card.dart';
import '../widgets/buddy_place_card.dart';

/// R06 — Buddy Chat full tab screen (also reusable inside BuddyChatSheet).
class BuddyChatPage extends StatefulWidget {
  final bool embeddedInSheet;
  const BuddyChatPage({super.key, this.embeddedInSheet = false});

  @override
  State<BuddyChatPage> createState() => _BuddyChatPageState();
}

class _BuddyChatPageState extends State<BuddyChatPage> {
  final TextEditingController _textCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final FocusNode _focusNode = FocusNode();
  final stt.SpeechToText _speech = stt.SpeechToText();

  String? _selectedImageBase64;
  bool _isListening = false;
  int _lastMessageCount = 0;

  static const _suggestedPrompts = [
    'Tổng kết tuần này',
    'Chia tiền sự kiện',
    'Lập ngân sách 200k',
    'Phân tích hóa đơn',
    'Gợi ý hoạt động nhóm',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<BuddyController>().initSession();
    });
  }

  @override
  void dispose() {
    _speech.stop();
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      final max = _scrollCtrl.position.maxScrollExtent;
      final current = _scrollCtrl.position.pixels;
      if (force || (max - current) < 180) {
        _scrollCtrl.animateTo(
          max,
          duration: const Duration(milliseconds: 280),
          curve: BbMotion.defaultCurve,
        );
      }
    });
  }

  Future<void> _send(BuddyController ctrl, {String? overrideText}) async {
    final text = (overrideText ?? _textCtrl.text).trim();
    final img = _selectedImageBase64;
    if (text.isEmpty && img == null) return;

    if (overrideText == null) _textCtrl.clear();
    setState(() => _selectedImageBase64 = null);
    await ctrl.sendUserMessage(text, imageBase64: img);
    _scrollToBottom(force: true);
  }

  Future<void> _pickImage() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (mounted) {
          setState(() => _selectedImageBase64 = base64Encode(bytes));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể chọn ảnh trên thiết bị này.'),
          ),
        );
      }
    }
  }

  Future<void> _toggleMic() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (!ok) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Micro chưa sẵn sàng hoặc chưa được cấp quyền.'),
            ),
          );
        }
        return;
      }
      if (!mounted) return;
      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(localeId: 'vi_VN'),
        onResult: (res) {
          if (mounted) {
            setState(() => _textCtrl.text = res.recognizedWords);
          }
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  Future<void> _openGroupPlanner(BuddyController ctrl) async {
    // No hidden defaults: the budget and group size start empty and are only
    // used when they are valid whole numbers the user typed.
    final budgetCtrl = TextEditingController();
    final groupCtrl = TextEditingController();
    final prefCtrl = TextEditingController();
    String setting = 'INDOOR';
    String? budgetError;
    String? groupError;
    int? budgetValue;
    int? groupValue;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: BbColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            'Gợi ý hoạt động nhóm',
            style: BbTypography.sectionTitle(size: 22),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: budgetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Ngân sách nhóm (₫)',
                    hintText: 'Ví dụ: 800000',
                    errorText: budgetError,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: groupCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Số thành viên',
                    errorText: groupError,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: setting,
                  decoration: const InputDecoration(labelText: 'Không gian'),
                  items: const [
                    DropdownMenuItem(value: 'INDOOR', child: Text('Trong nhà')),
                    DropdownMenuItem(
                      value: 'OUTDOOR',
                      child: Text('Ngoài trời'),
                    ),
                    DropdownMenuItem(value: 'ANY', child: Text('Linh hoạt')),
                  ],
                  onChanged: (v) => setDlg(() => setting = v ?? 'INDOOR'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: prefCtrl,
                  decoration: const InputDecoration(labelText: 'Sở thích'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () {
                final b = VndAmount.parse(budgetCtrl.text);
                final g = VndAmount.parse(groupCtrl.text);
                final gv = g.value;
                if (!b.isValid || !g.isValid || gv == null || gv > 200) {
                  setDlg(() {
                    budgetError = b.message;
                    groupError = (!g.isValid)
                        ? g.message
                        : (gv != null && gv > 200
                              ? 'Số thành viên tối đa 200.'
                              : null);
                  });
                  return;
                }
                budgetValue = b.value;
                groupValue = gv;
                Navigator.pop(ctx, true);
              },
              child: const Text('Gợi ý ngay'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && budgetValue != null && groupValue != null) {
      await ctrl.recommendGroupActivities(
        budget: budgetValue!,
        groupSize: groupValue!,
        setting: setting,
        preferences: prefCtrl.text.trim(),
      );
      _scrollToBottom(force: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<BuddyController>();
    final user = context.watch<AuthController>().user;
    final notifCtrl = context.watch<NotificationController>();
    final messages = ctrl.messages;

    if (messages.length != _lastMessageCount) {
      _lastMessageCount = messages.length;
      _scrollToBottom();
    }

    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 20;
    final dockReserve = (!widget.embeddedInSheet && !keyboardOpen)
        ? (BbSpacing.dockHeight +
              BbSpacing.dockBottomMargin +
              MediaQuery.paddingOf(context).bottom +
              8)
        : 8.0;

    final innerContent = SafeArea(
      bottom: widget.embeddedInSheet,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(metrics.gutter, 12, metrics.gutter, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.embeddedInSheet)
                  EditorialHeaderBlock(
                    headline: 'Buddy',
                    subtitle: 'Người bạn đồng hành tài chính dịu nhẹ.',
                    userName: user?.name,
                    unreadCount: notifCtrl.unreadCount,
                    onNotificationsTap: () => NotificationsSheet.show(context),
                  ),
                const SizedBox(height: 10),

                // Greeting Card (sage -> ivory -> lavender)
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(BbRadii.card),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        BbColors.sageSoft,
                        BbColors.surface,
                        BbColors.lavenderSoft,
                      ],
                    ),
                    border: Border.all(color: BbColors.white, width: 1.2),
                    boxShadow: BbShadows.card,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Builder(
                        builder: (context) {
                          BudgetController? budgetCtrl;
                          try {
                            budgetCtrl = context.watch<BudgetController>();
                          } catch (_) {}
                          final progress = budgetCtrl?.currentProgress;
                          final mood = ctrl.isThinking
                              ? BuddyMood.thinking
                              : (progress != null &&
                                    (progress.isNearLimit ||
                                        progress.isExceeded))
                              ? BuddyMood.nearLimit
                              : BuddyMood.calm;
                          return BudgetMascotAvatar(
                            size: 56,
                            mood: mood,
                            animateAura: true,
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Xin chào, mình là Buddy',
                                  style: BbTypography.label(size: 14.5),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ctrl.isThinking
                                        ? BbColors.peachSoft
                                        : BbColors.sageSoft,
                                    borderRadius: BorderRadius.circular(
                                      BbRadii.pill,
                                    ),
                                  ),
                                  child: Text(
                                    ctrl.isThinking
                                        ? 'Đang suy nghĩ'
                                        : 'Sẵn sàng',
                                    style: BbTypography.metadata(
                                      size: 10.5,
                                      color: BbColors.forest,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Hỏi mình về ngân sách, chia tiền sự kiện hoặc bóc tách hóa đơn.',
                              style: BbTypography.metadata(size: 12),
                              maxLines: 2,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.refresh_rounded,
                          size: 20,
                          color: BbColors.muted,
                        ),
                        tooltip: 'Bắt đầu cuộc trò chuyện mới',
                        onPressed: () => ctrl.resetSession(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Horizontal Suggested Prompt Pills (44-48dp, never shrunk)
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _suggestedPrompts.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final prompt = _suggestedPrompts[index];
                      return ActionChip(
                        backgroundColor: BbColors.surface,
                        side: const BorderSide(color: BbColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(BbRadii.pill),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        label: Text(
                          prompt,
                          style: BbTypography.label(
                            size: 13,
                            weight: FontWeight.w500,
                          ),
                        ),
                        onPressed: () {
                          if (prompt == 'Gợi ý hoạt động nhóm') {
                            _openGroupPlanner(ctrl);
                          } else {
                            _send(ctrl, overrideText: prompt);
                          }
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // Chat Messages
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Text(
                      'Hãy nhắn cho Buddy để bắt đầu lên kế hoạch.',
                      style: BbTypography.body(color: BbColors.muted),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: EdgeInsets.fromLTRB(
                      metrics.gutter,
                      6,
                      metrics.gutter,
                      12,
                    ),
                    itemCount: messages.length + (ctrl.isThinking ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == messages.length) {
                        return _buildTypingBubble();
                      }
                      return _buildMessageBubble(messages[index], ctrl);
                    },
                  ),
          ),

          // Image attachment preview if any
          if (_selectedImageBase64 != null)
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: metrics.gutter,
                vertical: 4,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        base64Decode(_selectedImageBase64!),
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: -6,
                      right: -6,
                      child: InkWell(
                        onTap: () =>
                            setState(() => _selectedImageBase64 = null),
                        child: const CircleAvatar(
                          radius: 11,
                          backgroundColor: BbColors.ink,
                          child: Icon(
                            Icons.close,
                            size: 13,
                            color: BbColors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Composer above dock / keyboard
          Padding(
            padding: EdgeInsets.fromLTRB(
              metrics.gutter,
              6,
              metrics.gutter,
              dockReserve,
            ),
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: BbColors.surface,
                borderRadius: BorderRadius.circular(BbRadii.pill),
                border: Border.all(color: BbColors.border),
                boxShadow: BbShadows.card,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.attach_file_rounded,
                      color: BbColors.muted,
                      size: 21,
                    ),
                    tooltip: 'Đính kèm ảnh',
                    onPressed: _pickImage,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _textCtrl,
                      focusNode: _focusNode,
                      style: BbTypography.body(size: 15),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(ctrl),
                      decoration: const InputDecoration(
                        hintText: 'Nhắn cho Buddy...',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                      color: _isListening ? BbColors.forest : BbColors.muted,
                      size: 21,
                    ),
                    tooltip: 'Nhập bằng giọng nói',
                    onPressed: _toggleMic,
                  ),
                  Material(
                    color: BbColors.forest,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _send(ctrl),
                      child: const SizedBox(
                        width: 42,
                        height: 42,
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          color: BbColors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: widget.embeddedInSheet
          ? BbColors.canvas
          : Colors.transparent,
      body: widget.embeddedInSheet
          ? innerContent
          : BbCanvasShell(child: innerContent),
    );
  }

  Widget _buildTypingBubble() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const BudgetMascotAvatar(size: 30, mood: BuddyMood.thinking),
          const SizedBox(width: 8),
          IvoryPanel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            borderRadius: 18,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _LivingTypingDots(),
                const SizedBox(width: 8),
                Text(
                  'Buddy đang suy nghĩ...',
                  style: BbTypography.body(size: 13.5, color: BbColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(BuddyChatMessage msg, BuddyController ctrl) {
    final isBuddy = msg.isBuddy;
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.80;

    final bubble = Container(
      constraints: BoxConstraints(maxWidth: maxBubbleWidth.clamp(220.0, 410.0)),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        gradient: isBuddy
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [BbColors.forestLight, BbColors.forest],
              ),
        color: isBuddy ? BbColors.surface : null,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isBuddy ? 6 : 18),
          bottomRight: Radius.circular(isBuddy ? 18 : 6),
        ),
        border: isBuddy
            ? Border.all(color: BbColors.border.withValues(alpha: 0.9))
            : null,
        boxShadow: isBuddy ? BbShadows.card : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (msg.imageBase64 != null && msg.imageBase64!.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                base64Decode(msg.imageBase64!),
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (msg.text.isNotEmpty)
            Text(
              msg.text,
              style: BbTypography.body(
                size: 15,
                color: isBuddy ? BbColors.ink : BbColors.white,
                height: 1.5,
              ),
            ),
          if (msg.places.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final p in msg.places)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: BuddyPlaceCard(place: p),
              ),
          ],
          if (msg.itinerary != null) ...[
            const SizedBox(height: 10),
            BuddyItineraryCard(itinerary: msg.itinerary!),
          ],
          if (msg.action != null) ...[
            const SizedBox(height: 10),
            BuddyActionCard(action: msg.action!),
          ],
          if (msg.quickOptions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: msg.quickOptions
                  .map(
                    (opt) => ActionChip(
                      backgroundColor: BbColors.sageSoft,
                      side: const BorderSide(color: BbColors.sage),
                      label: Text(
                        opt,
                        style: BbTypography.metadata(
                          size: 12,
                          color: BbColors.forest,
                          weight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => _send(ctrl, overrideText: opt),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: isBuddy
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: [
          Row(
            mainAxisAlignment: isBuddy
                ? MainAxisAlignment.start
                : MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (isBuddy) ...[
                const BudgetMascotAvatar(size: 30),
                const SizedBox(width: 8),
              ],
              Flexible(child: bubble),
            ],
          ),
          Padding(
            padding: EdgeInsets.only(
              top: 4,
              left: isBuddy ? 40 : 0,
              right: isBuddy ? 0 : 4,
            ),
            child: Text(
              Formatters.formatTime(msg.timestamp),
              style: BbTypography.metadata(size: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _LivingTypingDots extends StatefulWidget {
  const _LivingTypingDots();

  @override
  State<_LivingTypingDots> createState() => _LivingTypingDotsState();
}

class _LivingTypingDotsState extends State<_LivingTypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = ((_ctrl.value + i * 0.22) % 1.0);
            final dy = reduceMotion
                ? 0.0
                : (phase < 0.5 ? -3.0 * (phase * 2) : -3.0 * (2 - phase * 2));
            return Transform.translate(
              offset: Offset(0, dy),
              child: Container(
                margin: EdgeInsets.only(right: i < 2 ? 4 : 0),
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == 1 ? BbColors.lavenderStrong : BbColors.forest,
                  shape: BoxShape.circle,
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
