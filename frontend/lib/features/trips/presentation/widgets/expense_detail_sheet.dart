import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../domain/entities/expense_allocation.dart';
import '../../../../domain/entities/transaction.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/repos/trip_repo.dart';

/// Read-only detail of one event expense: amount, payer, date, category, note
/// and how it was split between members (read from the server, never guessed).
class ExpenseDetailSheet extends StatefulWidget {
  final Trip trip;
  final Transaction tx;
  final String? categoryName;
  final String payerName;

  const ExpenseDetailSheet({
    super.key,
    required this.trip,
    required this.tx,
    required this.categoryName,
    required this.payerName,
  });

  static Future<void> show(
    BuildContext context, {
    required Trip trip,
    required Transaction tx,
    required String? categoryName,
    required String payerName,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: BbColors.surface,
      builder: (_) => ExpenseDetailSheet(
        trip: trip,
        tx: tx,
        categoryName: categoryName,
        payerName: payerName,
      ),
    );
  }

  @override
  State<ExpenseDetailSheet> createState() => _ExpenseDetailSheetState();
}

class _ExpenseDetailSheetState extends State<ExpenseDetailSheet> {
  List<ExpenseSplitShare>? _splits;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final groupBudgetId = widget.trip.groupBudgetId;
    final txId = widget.tx.id;
    if (groupBudgetId == null || txId == null) {
      setState(() {
        _loading = false;
        _splits = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final splits = await context.read<TripRepo>().getTransactionSplits(groupBudgetId, txId);
      if (!mounted) return;
      setState(() {
        _splits = splits;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không tải được phần chia của khoản chi này.';
        _loading = false;
      });
    }
  }

  String _nameOf(int userId) {
    for (final m in widget.trip.members) {
      if (m.userId == userId && m.name.trim().isNotEmpty) return m.name.trim();
    }
    return 'Thành viên #$userId';
  }

  @override
  Widget build(BuildContext context) {
    final tx = widget.tx;
    final title = tx.title.isNotEmpty
        ? tx.title
        : (tx.note != null && tx.note!.isNotEmpty ? tx.note! : 'Chi tiêu sự kiện');

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: BbTypography.metadata(size: 12.5)),
          ),
          Expanded(
            child: Text(
              value,
              style: BbTypography.label(size: 13.5, color: BbColors.ink),
            ),
          ),
        ],
      ),
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            key: const ValueKey('expense_detail_sheet'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: BbTypography.sectionTitle(size: 20, color: BbColors.ink),
              ),
              const SizedBox(height: 4),
              Text(
                Formatters.formatVND(tx.amount),
                style: BbTypography.uiAmount(
                  size: 24,
                  color: BbColors.brand,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              row('Người trả', widget.payerName),
              row('Ngày', Formatters.formatDate(tx.date)),
              row('Danh mục', widget.categoryName ?? 'Chưa phân loại'),
              row('Sự kiện', widget.trip.name),
              if (tx.note != null && tx.note!.isNotEmpty && tx.note != title)
                row('Ghi chú', tx.note!),
              const Divider(height: 24),
              Text(
                'Phần chia cho từng người',
                style: BbTypography.label(size: 14, color: BbColors.ink),
              ),
              const SizedBox(height: 8),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(_error!, style: BbTypography.metadata(size: 12.5)),
                    ),
                    TextButton(onPressed: _load, child: const Text('Thử lại')),
                  ],
                )
              else if (_splits == null || _splits!.isEmpty)
                Text(
                  'Khoản chi này chưa được chia cho thành viên nào.',
                  style: BbTypography.metadata(size: 12.5),
                )
              else
                for (final s in _splits!)
                  Padding(
                    key: ValueKey('expense_split_${s.userId}'),
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _nameOf(s.userId),
                            style: BbTypography.label(size: 13.5, color: BbColors.ink),
                          ),
                        ),
                        Text(
                          Formatters.formatVND(s.shareAmount),
                          style: BbTypography.label(size: 13.5, color: BbColors.ink),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: s.settled ? BbColors.sageSoft : const Color(0xFFF3E6C8),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            s.settled ? 'Đã xong' : 'Chưa xong',
                            style: BbTypography.metadata(size: 10.5),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
