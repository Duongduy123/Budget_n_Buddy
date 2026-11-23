import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/budget_progress_bar.dart';
import '../../../../domain/entities/trip.dart';
import '../controllers/trip_controller.dart';
import '../widgets/add_trip_member_dialog.dart';
import '../widgets/edit_trip_sheet.dart';
import 'trip_expenses_page.dart';

class TripDetailPage extends StatelessWidget {
  final int tripId;

  const TripDetailPage({super.key, required this.tripId});

  @override
  Widget build(BuildContext context) {
    final tripCtrl = context.watch<TripController>();
    final trip = tripCtrl.findById(tripId);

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
    final memberCount = trip.members.isEmpty ? 1 : trip.members.length;
    final perPersonBudget = budgetLimit > 0 ? (budgetLimit / memberCount).round() : 0;

    // Mock spent items for realistic prototype visualization
    final mockSpentItems = [
      {'title': 'Chỗ ở / Khách sạn', 'amount': (budgetLimit * 0.45).round(), 'icon': Icons.hotel_outlined},
      {'title': 'Di chuyển / Vé máy bay / Xe', 'amount': (budgetLimit * 0.20).round(), 'icon': Icons.directions_car_outlined},
      {'title': 'Ăn uống chung', 'amount': (budgetLimit * 0.15).round(), 'icon': Icons.restaurant_outlined},
    ];
    final totalMockSpent = mockSpentItems.fold<int>(0, (sum, i) => sum + (i['amount'] as int));
    final perPersonSpent = memberCount > 0 ? (totalMockSpent / memberCount).round() : 0;
    final spentPercent = budgetLimit > 0 ? ((totalMockSpent / budgetLimit) * 100).round() : 0;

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
                        content: Text(ok
                            ? 'Đã cập nhật thông tin chuyến đi'
                            : (tripCtrl.errorMessage ?? 'Không thể cập nhật')),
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Future Scope Disclaimer Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 20, color: Color(0xFF2563EB)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Bản thử nghiệm (Mock Prototype): Dữ liệu thành viên và chi tiêu nhóm được lưu trữ tạm thời trong bộ nhớ phiên làm việc.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF1E40AF), height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Shared expenses / split bill (real backend data)
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => TripExpensesPage(tripId: tripId)),
              ),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Chi tiêu & chia tiền nhóm'),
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

            // Group Budget & Per-Person Allocation Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ngân sách & Định mức chi tiêu nhóm',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Tổng ngân sách', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const SizedBox(height: 4),
                          Text(
                            budgetLimit > 0 ? Formatters.formatVND(budgetLimit) : 'Chưa đặt',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primary),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Dự kiến / người', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const SizedBox(height: 4),
                          Text(
                            perPersonBudget > 0 ? Formatters.formatVND(perPersonBudget) : '—',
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
                          'Ước tính đã chi: ${Formatters.formatVND(totalMockSpent)}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        Text(
                          '$spentPercent% ngân sách',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: spentPercent > 100 ? AppColors.error : AppColors.primaryDark,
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
                  if (trip.members.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          'Chưa có thành viên nào trong nhóm.',
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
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
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                              ),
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
                          subtitle: member.email != null
                              ? Text(
                                  member.email!.endsWith('@guest.invalid')
                                      ? 'Khách (chưa có tài khoản)'
                                      : member.email!,
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                )
                              : null,
                          trailing: member.isOwner
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.remove_circle_outline, size: 20, color: AppColors.textHint),
                                  tooltip: 'Xóa khỏi nhóm',
                                  onPressed: () => _confirmRemoveMember(context, trip, member, tripCtrl),
                                ),
                        );
                      },
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Mock Expense Allocation / Breakdown Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Phân bổ chi tiêu mẫu',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.orange.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Mô phỏng',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFC2410C)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Các khoản chi tiêu ước tính cho chuyến đi và cách chia đều cho từng thành viên:',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  ...mockSpentItems.map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Icon(item['icon'] as IconData, size: 18, color: AppColors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item['title'] as String,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                          ),
                          Text(
                            Formatters.formatVND(item['amount'] as int),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                          ),
                        ],
                      ),
                    );
                  }),
                  const Divider(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Mỗi thành viên đóng góp:',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                      Text(
                        Formatters.formatVND(perPersonSpent),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.primary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddMember(BuildContext context, Trip trip, TripController tripCtrl) async {
    final effectiveId = trip.id ?? tripId;
    final newMember = await AddTripMemberDialog.show(context, effectiveId);
    if (newMember != null) {
      final ok = await tripCtrl.addMember(effectiveId, newMember);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok
                ? 'Đã thêm ${newMember.name} vào nhóm'
                : (tripCtrl.errorMessage ?? 'Không thể thêm thành viên')),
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

  Future<void> _confirmDelete(BuildContext context, Trip trip, TripController tripCtrl) async {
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
