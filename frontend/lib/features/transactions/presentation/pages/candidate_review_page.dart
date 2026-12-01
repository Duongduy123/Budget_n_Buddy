import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/services/ai_parser_service.dart';
import '../controllers/transaction_controller.dart';
import 'record_expense_page.dart';

/// Outcome of ONE parser candidate during this review session.
enum CandidateStatus { pending, saved, skipped, uncertain }

/// A short list of EVERY candidate the parser returned. One existing expense
/// form opens at a time for the chosen row; nothing is saved automatically and
/// there is no batch request.
///
/// Per row: saved (confirmed), skipped (by the user) or uncertain (a submission
/// whose outcome is unknown: it is blocked, never offered again as fresh).
/// Remaining rows stay selectable. The statuses live only for this review
/// session.
class CandidateReviewPage extends StatefulWidget {
  final List<ParsedExpenseCandidate> candidates;
  final int? tripId;
  final int? groupBudgetId;
  final ExpenseInputMode mode;
  final Uint8List? receiptBytes;

  const CandidateReviewPage({
    super.key,
    required this.candidates,
    required this.mode,
    this.tripId,
    this.groupBudgetId,
    this.receiptBytes,
  });

  @override
  State<CandidateReviewPage> createState() => _CandidateReviewPageState();
}

class _CandidateReviewPageState extends State<CandidateReviewPage> {
  late final List<CandidateStatus> _status;

  @override
  void initState() {
    super.initState();
    _status = List.filled(widget.candidates.length, CandidateStatus.pending);
  }

  Future<void> _review(int i) async {
    if (_status[i] != CandidateStatus.pending) return;
    final tx = context.read<TransactionController>();
    final wasUnknown = tx.writeOutcomeUnknown;
    if (wasUnknown) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Một lần lưu trước chưa xác định kết quả. Hãy kiểm tra danh sách giao dịch và xác nhận trước khi lưu tiếp.',
          ),
        ),
      );
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RecordExpensePage(
          initialDraft: candidateDraft(
            widget.candidates[i],
            tripId: widget.tripId,
            groupBudgetId: widget.groupBudgetId,
            mode: widget.mode,
            receiptBytes: widget.receiptBytes,
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      if (saved == true) {
        _status[i] = CandidateStatus.saved;
      } else if (tx.writeOutcomeUnknown) {
        // The form attempted a submission whose outcome is unknown.
        _status[i] = CandidateStatus.uncertain;
      }
    });
  }

  String _label(CandidateStatus s) => switch (s) {
    CandidateStatus.pending => 'Chưa lưu',
    CandidateStatus.saved => 'Đã lưu',
    CandidateStatus.skipped => 'Đã bỏ qua',
    CandidateStatus.uncertain => 'Chưa xác định kết quả',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chọn khoản chi cần lưu')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Đã tìm thấy ${widget.candidates.length} khoản chi. Hãy xem lại từng khoản; chưa có khoản nào được lưu.',
            style: BbTypography.metadata(size: 13),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < widget.candidates.length; i++)
            Card(
              key: ValueKey('candidate_$i'),
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.candidates[i].title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${Formatters.formatVND(widget.candidates[i].amount)} • ${Formatters.formatDate(widget.candidates[i].date)}'
                      '${widget.candidates[i].categoryId == null ? ' • chưa có danh mục' : ''}',
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _label(_status[i]),
                      key: ValueKey('candidate_status_$i'),
                      style: TextStyle(
                        color: _status[i] == CandidateStatus.saved
                            ? BbColors.forest
                            : (_status[i] == CandidateStatus.uncertain
                                  ? BbColors.terracottaText
                                  : BbColors.muted),
                        fontSize: 12.5,
                      ),
                    ),
                    if (_status[i] == CandidateStatus.pending)
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () => setState(
                              () => _status[i] = CandidateStatus.skipped,
                            ),
                            child: const Text('Bỏ qua'),
                          ),
                          FilledButton(
                            onPressed: () => _review(i),
                            child: const Text('Xem lại & lưu'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
