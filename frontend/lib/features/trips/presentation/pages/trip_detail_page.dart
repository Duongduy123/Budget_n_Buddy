import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/budget_progress_bar.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/entities/trip_split.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/trip_controller.dart';
import '../widgets/add_trip_expense_sheet.dart';
import '../widgets/add_trip_member_dialog.dart';
import '../widgets/edit_trip_sheet.dart';
import '../widgets/receipt_viewer_dialog.dart';
import '../widgets/settlement_sheet.dart';

class TripDetailPage extends StatefulWidget {
  final String tripId;

  const TripDetailPage({super.key, required this.tripId});

  @override
  State<TripDetailPage> createState() => _TripDetailPageState();
}

class _TripDetailPageState extends State<TripDetailPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TripController>().loadTripExpensesAndSplit(widget.tripId);
    });
  }

  IconData _getCategoryIcon(String cat) {
    switch (cat) {
      case 'hotel':
        return Icons.hotel_outlined;
      case 'transport':
        return Icons.directions_car_outlined;
      case 'activity':
        return Icons.attractions_outlined;
      case 'shopping':
        return Icons.shopping_bag_outlined;
      case 'other':
        return Icons.more_horiz_outlined;
      case 'dining':
      default:
        return Icons.restaurant_outlined;
    }
  }

  Color _getCategoryColor(String cat) {
    switch (cat) {
      case 'hotel':
        return AppColors.primary;
      case 'transport':
        return AppColors.catTransport;
      case 'activity':
        return AppColors.catEntertainment;
      case 'shopping':
        return AppColors.catShopping;
      case 'other':
        return AppColors.catOther;
      case 'dining':
      default:
        return AppColors.catFood;
    }
  }

  String _getCategoryName(String cat) {
    switch (cat) {
      case 'hotel':
        return 'Chỗ ở';
      case 'transport':
        return 'Di chuyển';
      case 'activity':
        return 'Vui chơi';
      case 'shopping':
        return 'Mua sắm';
      case 'other':
        return 'Khác';
      case 'dining':
      default:
        return 'Ăn uống';
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripCtrl = context.watch<TripController>();
    final trip = tripCtrl.findById(widget.tripId);
    final currentUserId = context.read<AuthController>().user?.id ?? 'demo_user_001';

    if (trip == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết chuyến đi')),
        body: const Center(
          child: Text('Không tìm thấy chuyến đi này hoặc đã bị xóa.'),
        ),
      );
    }

    final durationDays = trip.endDate != null
        ? trip.endDate!.difference(trip.startDate).inDays + 1
        : 1;

    final budgetLimit = trip.budgetLimit ?? 0;
    final splitSummary = tripCtrl.splitSummary;
    final actualTotalSpent = splitSummary?.totalSpent ?? 0;
    final spentPercent = budgetLimit > 0 ? ((actualTotalSpent / budgetLimit) * 100).round() : 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(trip.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Chỉnh sửa',
            onPressed: () {
              EditTripSheet.show(
                context,
                trip: trip,
                onSave: (updated) async {
                  final ok = await tripCtrl.updateTrip(updated);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(ok ? 'Đã cập nhật thông tin chuyến đi' : 'Không thể cập nhật'),
                        backgroundColor: ok ? AppColors.primary : AppColors.error,
                      ),
                    );
                  }
                },
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.error),
            tooltip: 'Xóa chuyến đi',
            onPressed: () => _confirmDelete(context, trip, tripCtrl),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () {
          AddTripExpenseSheet.show(
            context,
            trip: trip,
            currentUserId: currentUserId,
            onSave: (expense) async {
              final ok = await tripCtrl.addTripExpense(trip.id, expense);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(ok ? 'Đã thêm khoản chi' : 'Lỗi khi lưu khoản chi'),
                    backgroundColor: ok ? AppColors.primary : AppColors.error,
                  ),
                );
              }
            },
          );
        },
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Thêm chi tiêu', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                        child: const Icon(Icons.flight_takeoff_rounded, color: AppColors.primary, size: 24),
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
                              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                  if (trip.description != null && trip.description!.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    Text(
                      trip.description!,
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Group Budget Overview
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ngân sách & Tổng chi tiêu nhóm',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Đã chi thực tế', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const SizedBox(height: 4),
                          Text(
                            Formatters.formatVND(actualTotalSpent),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primary),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Ngân sách dự kiến', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const SizedBox(height: 4),
                          Text(
                            budgetLimit > 0 ? Formatters.formatVND(budgetLimit) : 'Chưa đặt',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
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
                          '$spentPercent% ngân sách',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: spentPercent > 100 ? AppColors.error : AppColors.primaryDark,
                          ),
                        ),
                        Text(
                          budgetLimit >= actualTotalSpent
                              ? 'Còn lại: ${Formatters.formatVND(budgetLimit - actualTotalSpent)}'
                              : 'Vượt: ${Formatters.formatVND(actualTotalSpent - budgetLimit)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: budgetLimit >= actualTotalSpent ? AppColors.success : AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],

                  // Category Breakdown in Trip
                  if (tripCtrl.tripExpenses.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    const Text(
                      'Phân bổ chi tiêu theo danh mục',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    Builder(
                      builder: (_) {
                        final Map<String, int> catAmounts = {};
                        for (final exp in tripCtrl.tripExpenses) {
                          catAmounts[exp.category] = (catAmounts[exp.category] ?? 0) + exp.amount;
                        }
                        return Column(
                          children: catAmounts.entries.map((entry) {
                            final pct = actualTotalSpent > 0 ? (entry.value / actualTotalSpent * 100).round() : 0;
                            final color = _getCategoryColor(entry.key);
                            final icon = _getCategoryIcon(entry.key);
                            final name = _getCategoryName(entry.key);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  Icon(icon, size: 16, color: color),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      name,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                  Text(
                                    '$pct% (${Formatters.formatVND(entry.value)})',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Splitwise Settlement (Quyết toán & Tối ưu nợ nhóm)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.handshake_outlined, color: AppColors.primary, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Quyết toán công nợ (Smart Splitwise)',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Thuật toán tự động tối ưu hóa số lượt chuyển khoản giữa các thành viên:',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  if (tripCtrl.isSplitLoading)
                    const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
                  else if (splitSummary == null || splitSummary.settlementDebts.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.check_circle_outline, color: Colors.green, size: 20),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Tất cả thành viên đã cân bằng chi phí! Không còn khoản nợ nào.',
                              style: TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...splitSummary.settlementDebts.map((debt) {
                      final isMeDebtor = debt.fromUserId == currentUserId;
                      final isMeCreditor = debt.toUserId == currentUserId;

                      return InkWell(
                        onTap: () {
                          SettlementSheet.show(
                            context,
                            trip: trip,
                            debt: debt,
                            currentUserId: currentUserId,
                            onSettled: () async {
                              // Record a settlement expense in the group
                              final settleExpense = TripExpense(
                                id: '',
                                tripId: trip.id,
                                title: 'Thanh toán nợ: ${debt.fromUserName} trả ${debt.toUserName}',
                                amount: debt.amount,
                                payerUserId: debt.fromUserId,
                                payerName: debt.fromUserName,
                                splitMembers: [debt.toUserId],
                                date: DateTime.now(),
                              );
                              await tripCtrl.addTripExpense(trip.id, settleExpense);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Đã ghi nhận thanh toán quyết toán thành công!'),
                                    backgroundColor: AppColors.success,
                                  ),
                                );
                              }
                            },
                          );
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isMeDebtor
                              ? Colors.red.shade50
                              : (isMeCreditor ? Colors.green.shade50 : AppColors.background),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isMeDebtor
                                ? Colors.red.shade200
                                : (isMeCreditor ? Colors.green.shade200 : Colors.grey.shade200),
                          ),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: isMeDebtor ? Colors.red.shade100 : Colors.grey.shade200,
                              child: Text(
                                debt.fromUserName.isNotEmpty ? debt.fromUserName[0] : '?',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  RichText(
                                    text: TextSpan(
                                      style: const TextStyle(fontSize: 13, color: Colors.black87),
                                      children: [
                                        TextSpan(
                                          text: isMeDebtor ? 'Bạn' : debt.fromUserName,
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        const TextSpan(text: ' cần trả cho '),
                                        TextSpan(
                                          text: isMeCreditor ? 'Bạn' : debt.toUserName,
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    Formatters.formatVND(debt.amount),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      color: isMeDebtor ? AppColors.error : AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
                          ],
                        ),
                      ),
                    );
                    }),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Members Card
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
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${trip.members.length}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () => _showAddMember(context, trip, tripCtrl),
                          icon: const Icon(Icons.person_add_outlined, size: 16),
                          label: const Text('Thêm bạn', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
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
                      final paid = splitSummary?.paidByUser[member.userId] ?? 0;
                      final net = splitSummary?.netBalanceByUser[member.userId] ?? 0;

                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: member.isOwner ? AppColors.primary : const Color(0xFF6366F1),
                              child: Text(
                                initial,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(member.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                      if (member.isOwner) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.primaryLight,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: const Text(
                                            'Trưởng nhóm',
                                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text('Đã chi: ${Formatters.formatVND(paid)}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  net >= 0 ? '+${Formatters.formatVND(net)}' : Formatters.formatVND(net),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: net >= 0 ? AppColors.success : AppColors.error,
                                  ),
                                ),
                                Text(
                                  net >= 0 ? 'nhận lại' : 'còn nợ',
                                  style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Actual Group Expenses List
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Danh sách chi tiêu',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                        Text(
                          '${tripCtrl.tripExpenses.length} khoản chi',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (tripCtrl.tripExpenses.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'Chưa có khoản chi tiêu nào trong chuyến đi.',
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: tripCtrl.tripExpenses.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final exp = tripCtrl.tripExpenses[index];
                        final catColor = _getCategoryColor(exp.category);
                        final catIcon = _getCategoryIcon(exp.category);
                        final hasReceipt = exp.receiptImageBase64 != null && exp.receiptImageBase64!.isNotEmpty;

                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: catColor.withValues(alpha: 0.15),
                                child: Icon(catIcon, color: catColor, size: 20),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            exp.title,
                                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (hasReceipt)
                                          InkWell(
                                            onTap: () {
                                              ReceiptViewerDialog.show(
                                                context,
                                                title: exp.title,
                                                receiptBase64: exp.receiptImageBase64!,
                                              );
                                            },
                                            borderRadius: BorderRadius.circular(4),
                                            child: const Padding(
                                              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                              child: Icon(Icons.receipt_long, size: 18, color: AppColors.primary),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${exp.payerName} đã trả • ${_getCategoryName(exp.category)} • ${exp.splitMembers.length} người chia',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                Formatters.formatVND(exp.amount),
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.primary),
                                tooltip: 'Chỉnh sửa khoản chi',
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(6),
                                onPressed: () {
                                  AddTripExpenseSheet.show(
                                    context,
                                    trip: trip,
                                    currentUserId: currentUserId,
                                    existingExpense: exp,
                                    onSave: (updatedExp) async {
                                      final ok = await tripCtrl.updateTripExpense(trip.id, updatedExp);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(ok ? 'Đã cập nhật khoản chi' : 'Lỗi khi cập nhật'),
                                            backgroundColor: ok ? AppColors.primary : AppColors.error,
                                          ),
                                        );
                                      }
                                    },
                                  );
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                                tooltip: 'Xóa khoản chi',
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(6),
                                onPressed: () => tripCtrl.deleteTripExpense(trip.id, exp.id),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddMember(BuildContext context, Trip trip, TripController tripCtrl) async {
    final newMember = await AddTripMemberDialog.show(context, trip.id);
    if (newMember != null) {
      final ok = await tripCtrl.addMember(trip.id, newMember);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? 'Đã thêm ${newMember.name} vào nhóm' : 'Không thể thêm thành viên'),
            backgroundColor: ok ? AppColors.primary : AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context, Trip trip, TripController tripCtrl) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa chuyến đi'),
        content: Text('Bạn có chắc muốn xóa chuyến đi "${trip.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final ok = await tripCtrl.deleteTrip(trip.id);
      if (context.mounted) {
        if (ok) {
          Navigator.of(context).pop();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không thể xóa chuyến đi'), backgroundColor: AppColors.error),
          );
        }
      }
    }
  }
}
