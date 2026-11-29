import '../../../../core/utils/vnd_amount.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/buddy_chat_message.dart';
import '../controllers/buddy_controller.dart';
import 'buddy_action_card.dart';
import 'buddy_itinerary_card.dart';
import 'buddy_place_card.dart';
import 'buddy_quick_chips.dart';

class BuddyChatSheet extends StatefulWidget {
  const BuddyChatSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const BuddyChatSheet(),
    );
  }

  @override
  State<BuddyChatSheet> createState() => _BuddyChatSheetState();
}

class _BuddyChatSheetState extends State<BuddyChatSheet> {
  final TextEditingController _textCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();

  String? _selectedImageBase64;

  @override
  void dispose() {
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _handleSend(BuddyController ctrl) {
    final text = _textCtrl.text.trim();
    final img = _selectedImageBase64;
    if (text.isEmpty && img == null) return;

    _textCtrl.clear();
    setState(() {
      _selectedImageBase64 = null;
    });

    ctrl.sendUserMessage(text, imageBase64: img);
    _scrollToBottom();
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        setState(() {
          _selectedImageBase64 = base64Encode(bytes);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Không thể chọn ảnh: $e')));
      }
    }
  }

  void _copyMessage(BuildContext context, String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text('Đã sao chép tin nhắn 📋'),
          ],
        ),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _startReply(BuddyController ctrl, BuddyChatMessage msg) {
    ctrl.setReplyingTo(msg);
    _inputFocusNode.requestFocus();
  }

  void _viewFullImage(BuildContext context, String base64Str) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(
                  base64Decode(base64Str),
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton(
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 28,
                ),
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showGroupActivityPlanner(
    BuildContext context,
    BuddyController ctrl,
  ) async {
    final budgetCtrl = TextEditingController(text: '800000');
    final groupCtrl = TextEditingController(text: '4');
    final prefCtrl = TextEditingController(text: 'board game, ăn uống');
    String setting = 'INDOOR';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('🎯 Gợi ý hoạt động nhóm'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: budgetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Tổng ngân sách nhóm (VND)',
                    prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: groupCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Số lượng thành viên',
                    prefixIcon: Icon(Icons.group_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: setting,
                  decoration: const InputDecoration(
                    labelText: 'Không gian hoạt động',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'INDOOR',
                      child: Text('Trong nhà (Indoor)'),
                    ),
                    DropdownMenuItem(
                      value: 'OUTDOOR',
                      child: Text('Ngoài trời (Outdoor)'),
                    ),
                    DropdownMenuItem(
                      value: 'ANY',
                      child: Text('Linh hoạt (Cả hai)'),
                    ),
                  ],
                  onChanged: (v) => setDlg(() => setting = v ?? 'INDOOR'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: prefCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Sở thích / Trò chơi mong muốn',
                    hintText: 'board game, cầu lông, lẩu, cafe...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Gợi ý ngay'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      final budget = tryParseVnd(budgetCtrl.text);
      final groupSize = int.tryParse(groupCtrl.text.trim());
      if (budget == null ||
          budget <= 0 ||
          groupSize == null ||
          groupSize <= 0) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Invalid budget or group size')),
          );
        }
        return;
      }
      await ctrl.recommendGroupActivities(
        budget: budget,
        groupSize: groupSize,
        setting: setting,
        preferences: prefCtrl.text.trim(),
      );
      _scrollToBottom();
    }
  }

  void _confirmReset(BuildContext context, BuddyController ctrl) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Làm mới kế hoạch?'),
        content: const Text(
          'Bạn có chắc muốn bắt đầu lại cuộc trò chuyện và lên kế hoạch mới từ đầu không?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              ctrl.resetSession();
              setState(() {
                _selectedImageBase64 = null;
              });
              _scrollToBottom();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF8B5CF6),
              foregroundColor: Colors.white,
            ),
            child: const Text('Làm mới'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<BuddyController>();
    final messages = ctrl.messages;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    _scrollToBottom();

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 6),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: const Center(
                    child: Text('🤖', style: TextStyle(fontSize: 20)),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Buddy Trợ Lý AI',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'Lên kế hoạch & tối ưu chi tiêu',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Gợi ý hoạt động nhóm theo ngân sách',
                  icon: const Icon(
                    Icons.groups_rounded,
                    color: Color(0xFF8B5CF6),
                  ),
                  onPressed: () => _showGroupActivityPlanner(context, ctrl),
                ),
                IconButton(
                  tooltip: 'Làm mới kế hoạch',
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: Color(0xFF8B5CF6),
                  ),
                  onPressed: () => _confirmReset(context, ctrl),
                ),
                IconButton(
                  tooltip: 'Đóng',
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Message List
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: messages.length + (ctrl.isThinking ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == messages.length && ctrl.isThinking) {
                  return _buildThinkingIndicator();
                }
                final msg = messages[index];
                return _buildMessageItem(context, msg, ctrl);
              },
            ),
          ),

          // Input Area (Includes Quoted Reply Bar & Image Preview Bar)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Quoted Reply Bar
                if (ctrl.replyingToMessage != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3E8FF),
                      borderRadius: BorderRadius.circular(12),
                      border: const Border(
                        left: BorderSide(color: Color(0xFF8B5CF6), width: 4),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.reply_rounded,
                          size: 18,
                          color: Color(0xFF8B5CF6),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Đang trả lời ${ctrl.replyingToMessage!.isBuddy ? "Buddy" : "Bạn"}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF7E22CE),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                ctrl.replyingToMessage!.text.replaceAll(
                                  '\n',
                                  ' ',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF4B5563),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: Color(0xFF6B7280),
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => ctrl.cancelReplying(),
                        ),
                      ],
                    ),
                  ),

                // 2. Selected Image Preview Bar
                if (_selectedImageBase64 != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            base64Decode(_selectedImageBase64!),
                            width: 68,
                            height: 68,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: -6,
                          right: -6,
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _selectedImageBase64 = null),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.redAccent,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // 3. Input Text Row
                Row(
                  children: [
                    // Image picker button
                    IconButton(
                      tooltip: 'Đính kèm ảnh',
                      icon: const Icon(
                        Icons.image_outlined,
                        color: Color(0xFF8B5CF6),
                      ),
                      onPressed: _pickImage,
                    ),
                    const SizedBox(width: 4),

                    // Text Field
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: TextField(
                          controller: _textCtrl,
                          focusNode: _inputFocusNode,
                          decoration: const InputDecoration(
                            hintText: 'Nhắn cho Buddy hoặc gửi ảnh hóa đơn...',
                            hintStyle: TextStyle(
                              fontSize: 13,
                              color: AppColors.textHint,
                            ),
                            border: InputBorder.none,
                          ),
                          onSubmitted: (_) => _handleSend(ctrl),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Send Button
                    IconButton.filled(
                      icon: const Icon(Icons.send_rounded, size: 18),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFF8B5CF6),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => _handleSend(ctrl),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThinkingIndicator() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF3E8FF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF8B5CF6),
                  ),
                ),
                SizedBox(width: 8),
                Text(
                  'Buddy đang suy nghĩ và tính toán...',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF7E22CE),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageActionMenu(
    BuildContext context,
    BuddyChatMessage msg,
    BuddyController ctrl,
  ) {
    return PopupMenuButton<String>(
      icon: const Icon(
        Icons.more_horiz_rounded,
        size: 18,
        color: Color(0xFF94A3B8),
      ),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 120),
      tooltip: 'Tùy chọn tin nhắn',
      onSelected: (val) {
        if (val == 'copy') {
          _copyMessage(context, msg.text);
        } else if (val == 'reply') {
          _startReply(ctrl, msg);
        }
      },
      itemBuilder: (ctx) => [
        const PopupMenuItem<String>(
          value: 'copy',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.copy_rounded, size: 15, color: Color(0xFF64748B)),
              SizedBox(width: 8),
              Text('Sao chép', style: TextStyle(fontSize: 13)),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'reply',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.reply_rounded, size: 15, color: Color(0xFF8B5CF6)),
              SizedBox(width: 8),
              Text('Trả lời', style: TextStyle(fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuotedPreviewInsideBubble(
    String text,
    String? sender,
    bool isUserBubble,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isUserBubble
            ? Colors.white.withValues(alpha: 0.2)
            : const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(
            color: isUserBubble ? Colors.white : const Color(0xFF8B5CF6),
            width: 3,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sender != null ? 'Trả lời $sender' : 'Trả lời tin nhắn',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isUserBubble
                  ? Colors.white.withValues(alpha: 0.9)
                  : const Color(0xFF7E22CE),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            text.replaceAll('\n', ' '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: isUserBubble
                  ? Colors.white.withValues(alpha: 0.85)
                  : const Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageItem(
    BuildContext context,
    BuddyChatMessage msg,
    BuddyController ctrl,
  ) {
    if (msg.isBuddy) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar
                Container(
                  width: 28,
                  height: 28,
                  margin: const EdgeInsets.only(top: 2, right: 8),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)],
                    ),
                  ),
                  child: const Center(
                    child: Text('🤖', style: TextStyle(fontSize: 14)),
                  ),
                ),

                // Bubble
                Flexible(
                  child: GestureDetector(
                    onLongPress: () => _startReply(ctrl, msg),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (msg.replyToText != null)
                            _buildQuotedPreviewInsideBubble(
                              msg.replyToText!,
                              msg.replyToSender,
                              false,
                            ),
                          if (msg.imageBase64 != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: GestureDetector(
                                onTap: () =>
                                    _viewFullImage(context, msg.imageBase64!),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.memory(
                                    base64Decode(msg.imageBase64!),
                                    fit: BoxFit.cover,
                                    width: 180,
                                  ),
                                ),
                              ),
                            ),
                          Text(
                            msg.text,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textPrimary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 3-dots action menu for PC / mouse clicks
                _buildMessageActionMenu(context, msg, ctrl),
              ],
            ),

            // Embedded Places
            if (msg.places.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 36, top: 4),
                child: Column(
                  children: msg.places
                      .map((p) => BuddyPlaceCard(place: p))
                      .toList(),
                ),
              ),

            // Embedded Itinerary
            if (msg.itinerary != null)
              Padding(
                padding: const EdgeInsets.only(left: 36, top: 4),
                child: BuddyItineraryCard(itinerary: msg.itinerary!),
              ),

            // Embedded Action Card
            if (msg.action != null)
              Padding(
                padding: const EdgeInsets.only(left: 36, top: 4),
                child: BuddyActionCard(action: msg.action!),
              ),

            // Embedded Quick Reply Chips
            if (msg.quickOptions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 36, top: 2),
                child: BuddyQuickChips(
                  options: msg.quickOptions,
                  onSelected: (opt) {
                    ctrl.sendUserMessage(opt);
                    _scrollToBottom();
                  },
                ),
              ),
          ],
        ),
      );
    } else {
      // User Message
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 3-dots action menu for PC / mouse clicks
            _buildMessageActionMenu(context, msg, ctrl),

            Flexible(
              child: GestureDetector(
                onLongPress: () => _startReply(ctrl, msg),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (msg.replyToText != null)
                        _buildQuotedPreviewInsideBubble(
                          msg.replyToText!,
                          msg.replyToSender,
                          true,
                        ),
                      if (msg.imageBase64 != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: GestureDetector(
                            onTap: () =>
                                _viewFullImage(context, msg.imageBase64!),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.memory(
                                base64Decode(msg.imageBase64!),
                                fit: BoxFit.cover,
                                width: 180,
                              ),
                            ),
                          ),
                        ),
                      if (msg.text.isNotEmpty)
                        Text(
                          msg.text,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.white,
                            height: 1.3,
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
    }
  }
}
