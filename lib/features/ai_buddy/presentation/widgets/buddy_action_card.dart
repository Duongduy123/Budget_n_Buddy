import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/buddy_chat_message.dart';
import '../controllers/buddy_controller.dart';

class BuddyActionCard extends StatefulWidget {
  final BuddyActionData action;

  const BuddyActionCard({super.key, required this.action});

  @override
  State<BuddyActionCard> createState() => _BuddyActionCardState();
}

class _BuddyActionCardState extends State<BuddyActionCard> {
  bool _isLoading = false;

  Future<void> _handleConfirm() async {
    setState(() => _isLoading = true);
    final ctrl = context.read<BuddyController>();
    await ctrl.executeAction(widget.action);
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDone = widget.action.isExecuted;
    // Submitted but outcome unknown: shown, never executable again.
    final isPending = widget.action.isUnresolved;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDone ? const Color(0xFFF0FDF4) : const Color(0xFFFAF5FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDone ? const Color(0xFFBBF7D0) : const Color(0xFFE9D5FF),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isDone ? Icons.check_circle_rounded : Icons.auto_awesome_rounded,
                size: 18,
                color: isDone ? const Color(0xFF16A34A) : const Color(0xFF8B5CF6),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isDone
                      ? 'Đã hoàn tất hành động'
                      : (isPending
                          ? 'Đã gửi yêu cầu, chưa xác nhận kết quả'
                          : 'Hành động đề xuất từ Buddy'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: isDone ? const Color(0xFF15803D) : const Color(0xFF7E22CE),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            widget.action.description,
            style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 10),
          if (!isDone && !isPending)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _handleConfirm,
                icon: _isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_rounded, size: 16),
                label: const Text(
                  'Xác nhận tạo chi tiêu ngay',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF8B5CF6),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
