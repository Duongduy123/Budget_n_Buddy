import 'package:flutter/material.dart';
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

  @override
  void dispose() {
    _textCtrl.dispose();
    _scrollCtrl.dispose();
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
    if (text.isEmpty) return;
    _textCtrl.clear();
    ctrl.sendUserMessage(text);
    _scrollToBottom();
  }

  void _confirmReset(BuildContext context, BuddyController ctrl) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Làm mới kế hoạch?'),
        content: const Text('Bạn có chắc muốn bắt đầu lại cuộc trò chuyện và lên kế hoạch mới từ đầu không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              ctrl.resetSession();
              _scrollToBottom();
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6), foregroundColor: Colors.white),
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
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                      ),
                      Text(
                        'Lên kế hoạch & tối ưu chi tiêu',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Làm mới kế hoạch',
                  icon: const Icon(Icons.refresh_rounded, color: Color(0xFF8B5CF6)),
                  onPressed: () => _confirmReset(context, ctrl),
                ),
                IconButton(
                  tooltip: 'Đóng',
                  icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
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

          // Input Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: TextField(
                      controller: _textCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Nhắn cho Buddy hoặc chọn gợi ý...',
                        hintStyle: TextStyle(fontSize: 13, color: AppColors.textHint),
                        border: InputBorder.none,
                      ),
                      onSubmitted: (_) => _handleSend(ctrl),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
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
                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF8B5CF6)),
                ),
                SizedBox(width: 8),
                Text(
                  'Buddy đang suy nghĩ và tính toán...',
                  style: TextStyle(fontSize: 12, color: Color(0xFF7E22CE), fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageItem(BuildContext context, BuddyChatMessage msg, BuddyController ctrl) {
    if (msg.isBuddy) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      msg.text,
                      style: const TextStyle(fontSize: 14, color: AppColors.textPrimary, height: 1.4),
                    ),
                  ),
                ),
              ],
            ),

            // Embedded Places
            if (msg.places.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 36, top: 4),
                child: Column(
                  children: msg.places.map((p) => BuddyPlaceCard(place: p)).toList(),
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
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  msg.text,
                  style: const TextStyle(fontSize: 14, color: Colors.white, height: 1.3),
                ),
              ),
            ),
          ],
        ),
      );
    }
  }
}

