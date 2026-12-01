import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../transactions/presentation/pages/record_expense_page.dart';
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
    final ctrl = context.read<BuddyController>();
    final a = widget.action;
    if (a.actionType == 'CREATE_EVENT_BUDGET') {
      // Typed preview of exactly what will be created, then an explicit confirm.
      final preview = BuddyEventBudgetPreview.tryParse(a.payload);
      if (preview == null) return;
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Xác nhận tạo sự kiện'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tên: ${preview.name}'),
              Text(
                'Từ ${Formatters.formatDate(preview.startDate)} đến ${Formatters.formatDate(preview.endDate)}',
              ),
              Text('Hạn mức: ${Formatters.formatVND(preview.totalLimit)}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Tạo sự kiện'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    setState(() => _isLoading = true);
    await ctrl.executeAction(a);
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  /// Opens the ORDINARY expense form prefilled from the proposal. Nothing is sent
  /// until the user saves there; cancelling leaves the proposal untouched.
  Future<void> _handleReview() async {
    final ctrl = context.read<BuddyController>();
    final a = widget.action;
    final draft = BuddyExpenseDraft.tryParse(a.payload, a.description);
    if (draft == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RecordExpensePage(
          initialDraft: ExpenseDraft(
            date: DateTime.now(),
            amount: draft.amount,
            vendor: draft.title,
            notes: draft.note ?? '',
            sourceMode: ExpenseInputMode.text, // AI-proposed => provenance AI
            isUncertain: true,
            reviewMessage:
                'Buddy đề xuất khoản chi này. Hãy chọn danh mục, ví, ngày và kiểm tra số tiền trước khi lưu.',
          ),
          hooks: ExpenseSubmitHooks(
            beforeSubmit: () => ctrl.beginReviewedSubmit(a),
            afterSubmit: ({int? transactionId, bool rejected = false}) =>
                ctrl.finishReviewedSubmit(
                  a,
                  transactionId: transactionId,
                  rejected: rejected,
                ),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  bool get _reviewable =>
      BuddyExpenseDraft.tryParse(
        widget.action.payload,
        widget.action.description,
      ) !=
      null;

  bool get _eventBudgetValid =>
      BuddyEventBudgetPreview.tryParse(widget.action.payload) != null;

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
          if (!isDone &&
              !isPending &&
              widget.action.needsReview &&
              _reviewable)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const ValueKey('buddy_review_expense'),
                onPressed: _handleReview,
                icon: const Icon(Icons.fact_check_outlined, size: 16),
                label: const Text('Xem lại & lưu chi tiêu'),
              ),
            ),
          if (!isDone &&
              !isPending &&
              !widget.action.canExecuteDirectly &&
              !(widget.action.needsReview && _reviewable))
            Text(
              widget.action.needsReview
                  ? 'Đề xuất chi tiêu này thiếu hoặc sai số tiền nên chưa thể xem lại. Hãy tự ghi trong mục Chi tiêu.'
                  : 'Hành động này chưa được hỗ trợ, nên Buddy không thực hiện thay bạn.',
              key: const ValueKey('buddy_action_unavailable'),
              style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
          if (!isDone &&
              !isPending &&
              widget.action.canExecuteDirectly &&
              !_eventBudgetValid)
            const Text(
              'Đề xuất tạo sự kiện thiếu tên, ngày hoặc hạn mức hợp lệ nên chưa thể xác nhận.',
              key: ValueKey('buddy_action_unavailable'),
              style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
          if (!isDone &&
              !isPending &&
              widget.action.canExecuteDirectly &&
              _eventBudgetValid)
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
                  'Xác nhận thực hiện',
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
