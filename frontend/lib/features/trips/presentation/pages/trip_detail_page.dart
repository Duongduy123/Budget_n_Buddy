import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/budget_progress_bar.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../core/services/api_client.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../domain/entities/transaction.dart' as ledger;
import '../widgets/event_finance_panel.dart';
import '../../../transactions/presentation/widgets/add_transaction_sheet.dart';
import '../controllers/trip_controller.dart';
import '../widgets/add_trip_member_dialog.dart';

class TripDetailPage extends StatefulWidget {
  final int tripId;

  const TripDetailPage({super.key, required this.tripId});

  @override
  State<TripDetailPage> createState() => _TripDetailPageState();
}

class _TripDetailPageState extends State<TripDetailPage> {
  List<ledger.Transaction> _eventTransactions = [];
  String? _loadError;
  int get tripId => widget.tripId;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  Future<void> _reload() async {
    try {
      final data = await context.read<ApiClient>().get(
        ApiConstants.eventTransactions(tripId),
      ) as List;
      final transactions = data.map((raw) {
        final m = raw as Map<String, dynamic>;
        return ledger.Transaction(
          id: m['id'] as int,
          userId: m['userId'] as int,
          categoryId: m['categoryId'] as int,
          amount: m['amount'] as int,
          date: DateTime.parse(m['date'] as String),
          title: m['title'] as String? ?? '',
          paidByUserId: m['paidByUserId'] as int?,
          tripId: tripId,
          createdAt: DateTime.parse(m['createdAt'] as String),
        );
      }).toList();
      if (mounted) {
        setState(() {
          _eventTransactions = transactions;
          _loadError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = 'Không thể tải chi tiêu của nhóm');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripCtrl = context.watch<TripController>();
    final trip = tripCtrl.findById(tripId);

    if (trip == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết Event Budget')),
        body: const Center(
          child: Text('Không tìm thấy Event Budget này hoặc đã bị xóa.'),
        ),
      );
    }

    final durationDays = trip.endDate != null
        ? trip.endDate!.difference(trip.startDate).inDays + 1
        : 1;

    final budgetLimit = trip.budgetLimit ?? 0;
    final memberCount = trip.members.isEmpty ? 1 : trip.members.length;
    final perPersonBudget = budgetLimit > 0
        ? (budgetLimit / memberCount).round()
        : 0;

    final eventTxs = _eventTransactions;

    final totalSpent = eventTxs.fold<int>(0, (sum, tx) => sum + tx.amount);
    final spentPercent = budgetLimit > 0
        ? ((totalSpent / budgetLimit) * 100).round()
        : 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(trip.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_card_rounded, color: AppColors.primary),
            tooltip: 'Thêm chi tiêu sự kiện',
            onPressed: () async {
              await AddTransactionSheet.show(context, tripId: trip.id);
              await _reload();
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.error),
            tooltip: 'Xóa Event Budget',
            onPressed: () => _confirmDelete(context, trip, tripCtrl),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_loadError != null)
              TextButton(onPressed: _reload, child: Text(_loadError!)),
            EventFinancePanel(
              key: ValueKey(_eventTransactions),
              tripId: tripId,
              ownerId: trip.ownerId,
            ),
            const SizedBox(height: 16),
            // Header Overview Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.flight_takeoff_rounded,
                          color: AppColors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              trip.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              trip.endDate != null
                                  ? '${Formatters.formatDate(trip.startDate)} - ${Formatters.formatDate(trip.endDate!)} ($durationDays ngày)'
                                  : Formatters.formatDate(trip.startDate),
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$durationDays ngày',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (trip.description != null &&
                      trip.description!.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    Text(
                      trip.description!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Group Budget & Per-Person Allocation Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ngân sách & Định mức chi tiêu nhóm',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Tổng ngân sách',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            budgetLimit > 0
                                ? Formatters.formatVND(budgetLimit)
                                : 'Chưa đặt',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Dự kiến / người',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            perPersonBudget > 0
                                ? Formatters.formatVND(perPersonBudget)
                                : '—',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (budgetLimit > 0) ...[
                    const SizedBox(height: 14),
                    BudgetProgressBar(
                      percent: (spentPercent / 100.0).clamp(0.0, 1.0),
                      height: 8,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Đã chi: ${Formatters.formatVND(totalSpent)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          '$spentPercent% ngân sách',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: spentPercent > 100
                                ? AppColors.error
                                : AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Members Management Card
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Thành viên',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${trip.members.length}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              _showAddMember(context, trip, tripCtrl),
                          icon: const Icon(Icons.person_add_outlined, size: 16),
                          label: const Text(
                            'Thêm bạn',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (trip.members.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          'Chưa có thành viên nào trong nhóm.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: trip.members.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final member = trip.members[index];
                        final initial = member.name.isNotEmpty
                            ? member.name.substring(0, 1).toUpperCase()
                            : '?';

                        return ListTile(
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: member.isOwner
                                ? AppColors.primary
                                : const Color(0xFF6366F1),
                            child: Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          title: Row(
                            children: [
                              Text(
                                member.name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (member.isOwner) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryLight,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Trưởng nhóm',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Builder(
                            builder: (_) {
                              return Text(member.email ?? '');
                            },
                          ),
                          trailing: member.isOwner
                              ? null
                              : IconButton(
                                  icon: const Icon(
                                    Icons.remove_circle_outline,
                                    size: 20,
                                    color: AppColors.textHint,
                                  ),
                                  tooltip: 'Xóa khỏi nhóm',
                                  onPressed: () => _confirmRemoveMember(
                                    context,
                                    trip,
                                    member,
                                    tripCtrl,
                                  ),
                                ),
                        );
                      },
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Event Expenses & Per-Member Split Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Chi tiêu theo sự kiện',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          await AddTransactionSheet.show(
                            context,
                            tripId: trip.id,
                          );
                          await _reload();
                        },
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text(
                          'Thêm chi tiêu',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (eventTxs.isEmpty)
                    const Text(
                      'Chưa có giao dịch gắn với Event Budget này. Bấm "Thêm chi tiêu" để ghi nhận khoản chi và theo dõi đóng góp từng thành viên.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    )
                  else
                    ...eventTxs.map((tx) {
                      final payerId = tx.paidByUserId ?? tx.userId;
                      final payerName =
                          trip.members
                              .where((m) => m.userId == payerId)
                              .map((m) => m.name)
                              .firstOrNull ??
                          'Thành viên #$payerId';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.receipt_long_outlined,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tx.title.isNotEmpty
                                        ? tx.title
                                        : (tx.note ?? 'Chi tiêu sự kiện'),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    'Người trả: $payerName',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              Formatters.formatVND(tx.amount),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddMember(
    BuildContext context,
    Trip trip,
    TripController tripCtrl,
  ) async {
    final effectiveId = trip.id ?? tripId;
    final newMember = await AddTripMemberDialog.show(context, effectiveId);
    if (newMember != null) {
      final ok = await tripCtrl.addMemberByEmail(effectiveId, newMember);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok ? 'Đã thêm $newMember vào nhóm' : 'Không thể thêm thành viên',
            ),
            backgroundColor: ok ? AppColors.primary : AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _confirmRemoveMember(
    BuildContext context,
    Trip trip,
    TripMember member,
    TripController tripCtrl,
  ) async {
    final effectiveId = trip.id ?? tripId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa thành viên'),
        content: Text('Bạn có chắc muốn xóa "${member.name}" khỏi chuyến đi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await tripCtrl.removeMember(effectiveId, member.userId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã xóa ${member.name} khỏi nhóm')),
        );
      }
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    Trip trip,
    TripController tripCtrl,
  ) async {
    final effectiveId = trip.id ?? tripId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa chuyến đi'),
        content: Text('Bạn có chắc chắn muốn xóa chuyến đi "${trip.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final ok = await tripCtrl.deleteTrip(effectiveId);
      if (context.mounted) {
        if (ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Đã xóa chuyến đi "${trip.name}"'),
              backgroundColor: AppColors.primary,
            ),
          );
          Navigator.of(context).pop();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Không thể xóa chuyến đi'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }
}
