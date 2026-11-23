import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/entities/trip_split.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/trip_controller.dart';
import '../controllers/trip_expense_controller.dart';
import '../widgets/add_trip_expense_sheet.dart';
import '../widgets/receipt_viewer_dialog.dart';
import '../widgets/settlement_sheet.dart';

/// Shared expenses, split bill and settlement of one trip.
/// Added as a separate page so the existing TripDetailPage logic stays untouched.
class TripExpensesPage extends StatefulWidget {
  final int tripId;

  const TripExpensesPage({super.key, required this.tripId});

  @override
  State<TripExpensesPage> createState() => _TripExpensesPageState();
}

class _TripExpensesPageState extends State<TripExpensesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<TripExpenseController>().load(widget.tripId);
    });
  }

  static IconData _categoryIcon(String c) {
    switch (c) {
      case 'hotel':
        return Icons.hotel_outlined;
      case 'transport':
        return Icons.directions_car_outlined;
      case 'activity':
        return Icons.local_activity_outlined;
      case 'shopping':
        return Icons.shopping_bag_outlined;
      case 'dining':
        return Icons.restaurant_outlined;
      default:
        return Icons.receipt_long_outlined;
    }
  }

  static Color _categoryColor(String c) {
    switch (c) {
      case 'hotel':
        return AppColors.catHousing;
      case 'transport':
        return AppColors.catTransport;
      case 'activity':
        return AppColors.catEntertainment;
      case 'shopping':
        return AppColors.catShopping;
      case 'dining':
        return AppColors.catFood;
      default:
        return AppColors.catOther;
    }
  }

  String _nameOf(Trip trip, int userId) {
    for (final m in trip.members) {
      if (m.userId == userId) return m.name;
    }
    return 'Thành viên #$userId';
  }

  Future<void> _save(TripExpenseController ctrl, Trip trip, TripExpense e) async {
    final ok = e.id == 0
        ? await ctrl.addExpense(trip.id!, e)
        : await ctrl.updateExpense(trip.id!, e);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ctrl.errorMessage ?? 'Không thể lưu khoản chi')),
      );
    }
  }

  Future<void> _confirmDelete(TripExpenseController ctrl, Trip trip, TripExpense e) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa khoản chi?'),
        content: Text('Xóa "${e.title}" (${Formatters.formatVND(e.amount)})?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final ok = await ctrl.deleteExpense(trip.id!, e.id);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ctrl.errorMessage ?? 'Không thể xóa khoản chi')),
      );
    }
  }

  void _openAdd(TripExpenseController ctrl, Trip trip, int userId, [TripExpense? existing]) {
    AddTripExpenseSheet.show(
      context,
      trip: trip,
      currentUserId: userId,
      existingExpense: existing,
      onSave: (e) => _save(ctrl, trip, e),
    );
  }

  void _openSettle(TripExpenseController ctrl, Trip trip, int userId, SettlementDebt debt) {
    SettlementSheet.show(
      context,
      trip: trip,
      debt: debt,
      currentUserId: userId,
      onSettled: () {
        // A settlement is recorded as an expense: the debtor "pays" the creditor.
        _save(
          ctrl,
          trip,
          TripExpense(
            id: 0,
            tripId: trip.id!,
            title: 'Thanh toán: ${debt.fromUserName} → ${debt.toUserName}',
            amount: debt.amount,
            category: 'other',
            payerUserId: debt.fromUserId,
            payerName: debt.fromUserName,
            splitMembers: [debt.toUserId],
            date: DateTime.now(),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final trip = context.watch<TripController>().findById(widget.tripId);
    final ctrl = context.watch<TripExpenseController>();
    final userId = context.watch<AuthController>().user?.id ?? 0;

    if (trip == null || trip.id == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiêu chuyến đi')),
        body: const Center(child: Text('Không tìm thấy chuyến đi này.')),
      );
    }

    final loadedForThisTrip = ctrl.tripId == trip.id;
    final expenses = loadedForThisTrip ? ctrl.expenses : const <TripExpense>[];
    final summary = loadedForThisTrip ? ctrl.summary : SplitSummary.empty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text('Chi tiêu • ${trip.name}')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: userId == 0 ? null : () => _openAdd(ctrl, trip, userId),
        icon: const Icon(Icons.add),
        label: const Text('Thêm khoản chi'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ctrl.load(trip.id!),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            if (ctrl.isLoading && expenses.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (ctrl.errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(ctrl.errorMessage!, style: const TextStyle(color: AppColors.error)),
              ),
            _SummaryCard(trip: trip, summary: summary, nameOf: (id) => _nameOf(trip, id)),
            const SizedBox(height: 16),
            _debtsSection(ctrl, trip, userId, summary),
            const SizedBox(height: 16),
            const Text('Các khoản chi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (!ctrl.isLoading && expenses.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text('Chưa có khoản chi nào.', style: TextStyle(color: AppColors.textSecondary)),
                ),
              ),
            for (final e in expenses) _expenseTile(ctrl, trip, userId, e),
          ],
        ),
      ),
    );
  }

  Widget _debtsSection(TripExpenseController ctrl, Trip trip, int userId, SplitSummary summary) {
    if (summary.settlementDebts.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: AppColors.success),
            SizedBox(width: 10),
            Expanded(child: Text('Mọi người đã cân bằng, không còn khoản nợ.')),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Cần thanh toán', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        for (final d in summary.settlementDebts)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.swap_horiz, color: AppColors.warning),
              title: Text('${d.fromUserName} → ${d.toUserName}'),
              subtitle: Text(Formatters.formatVND(d.amount)),
              trailing: const Icon(Icons.chevron_right),
              onTap: userId == 0 ? null : () => _openSettle(ctrl, trip, userId, d),
            ),
          ),
      ],
    );
  }

  Widget _expenseTile(TripExpenseController ctrl, Trip trip, int userId, TripExpense e) {
    final color = _categoryColor(e.category);
    final payer = e.payerName.isNotEmpty ? e.payerName : _nameOf(trip, e.payerUserId);
    final hasReceipt = e.receiptImageBase64 != null && e.receiptImageBase64!.isNotEmpty;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(_categoryIcon(e.category), color: color),
        ),
        title: Text(e.title),
        subtitle: Text(
          '$payer trả • ${e.splitMembers.isEmpty ? trip.members.length : e.splitMembers.length} người chia • ${Formatters.formatDate(e.date.toLocal())}',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(Formatters.formatVND(e.amount), style: const TextStyle(fontWeight: FontWeight.bold)),
            if (hasReceipt) const Icon(Icons.image_outlined, size: 16, color: AppColors.textSecondary),
          ],
        ),
        onTap: hasReceipt
            ? () => ReceiptViewerDialog.show(context, title: e.title, receiptBase64: e.receiptImageBase64!)
            : null,
        onLongPress: () => showModalBottomSheet<void>(
          context: context,
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Sửa'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openAdd(ctrl, trip, userId, e);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: AppColors.error),
                  title: const Text('Xóa'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _confirmDelete(ctrl, trip, e);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final Trip trip;
  final SplitSummary summary;
  final String Function(int) nameOf;

  const _SummaryCard({required this.trip, required this.summary, required this.nameOf});

  @override
  Widget build(BuildContext context) {
    final ids = <int>{...trip.members.map((m) => m.userId), ...summary.netBalanceByUser.keys}.toList()..sort();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tổng chi', style: TextStyle(color: AppColors.textSecondary)),
            Text(
              Formatters.formatVND(summary.totalSpent),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            if (ids.isNotEmpty) const Divider(height: 24),
            for (final id in ids)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(child: Text(nameOf(id))),
                    Text(
                      _net(summary.netBalanceByUser[id] ?? 0),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: (summary.netBalanceByUser[id] ?? 0) < 0 ? AppColors.error : AppColors.success,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _net(int v) => v > 0 ? '+${Formatters.formatVND(v)}' : Formatters.formatVND(v);
}
