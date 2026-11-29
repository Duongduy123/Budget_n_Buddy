import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/transaction_tile.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../categories/presentation/controllers/category_controller.dart';
import '../controllers/transaction_controller.dart';
import '../../../dashboard/presentation/controllers/dashboard_controller.dart';
import '../../../budgets/presentation/controllers/budget_controller.dart';
import '../../../wallets/presentation/controllers/wallet_controller.dart';
import '../widgets/add_transaction_sheet.dart';
import '../widgets/ai_expense_sheet.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authCtrl = context.read<AuthController>();
      final user = authCtrl.user;
      if (user != null) {
        context.read<TransactionController>().loadTransactions(user.id);
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final txCtrl = context.watch<TransactionController>();
    final authCtrl = context.watch<AuthController>();
    final user = authCtrl.user;
    if (user == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Lịch sử giao dịch')),
        body: const Center(
          child: Text(
            'Vui lòng đăng nhập để xem lịch sử giao dịch',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
          ),
        ),
      );
    }
    final userId = user.id;

    final totalFiltered = txCtrl.transactions.fold<int>(
      0,
      (sum, t) => sum + t.amount,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Lịch sử giao dịch'),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome, color: AppColors.primary),
            tooltip: 'Ghi chép AI',
            onPressed: () => AiExpenseSheet.show(context),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Thêm thủ công',
            onPressed: () => AddTransactionSheet.show(context),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search & Filter header
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                // Search Input
                TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Tìm kiếm theo tên hoặc ghi chú...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: txCtrl.searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              txCtrl.updateSearch('');
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  onChanged: (val) => txCtrl.updateSearch(val),
                ),
                const SizedBox(height: 10),

                // Category Filter Chips
                Builder(
                  builder: (context) {
                    final catCtrl = context.watch<CategoryController>();
                    final categories = catCtrl.visibleCategories;

                    return SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              label: const Text('Tất cả'),
                              selected: txCtrl.filterCategory == null,
                              onSelected: (_) =>
                                  txCtrl.updateCategoryFilter(null),
                              selectedColor: AppColors.primary,
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: txCtrl.filterCategory == null
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                              backgroundColor: AppColors.background,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              side: BorderSide.none,
                            ),
                          ),
                          if (catCtrl.isLoading && !catCtrl.isLoaded)
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Center(
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            )
                          else if (catCtrl.errorMessage != null &&
                              !catCtrl.isLoaded)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Center(
                                child: TextButton(
                                  onPressed: catCtrl.refreshCategories,
                                  child: const Text(
                                    'Thử lại',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                            )
                          else
                            ...categories.map((cat) {
                              final isSel = txCtrl.filterCategory == cat.id;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilterChip(
                                  label: Text(cat.name),
                                  selected: isSel,
                                  onSelected: (_) =>
                                      txCtrl.updateCategoryFilter(
                                        isSel ? null : cat.id,
                                      ),
                                  selectedColor: cat.color,
                                  avatar: Icon(
                                    cat.icon,
                                    size: 14,
                                    color: isSel ? Colors.white : cat.color,
                                  ),
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: isSel
                                        ? Colors.white
                                        : AppColors.textPrimary,
                                  ),
                                  backgroundColor: cat.color.withValues(
                                    alpha: 0.1,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  side: BorderSide.none,
                                ),
                              );
                            }),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // Total bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            color: AppColors.primaryLight.withValues(alpha: 0.4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${txCtrl.transactions.length} giao dịch',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  'Tổng: ${Formatters.formatVND(totalFiltered)}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
              ],
            ),
          ),

          // Transaction List
          Expanded(
            child: txCtrl.state == TransactionLoadState.loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : txCtrl.transactions.isEmpty
                ? EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: txCtrl.hasActiveFilters
                        ? 'Không tìm thấy giao dịch nào'
                        : 'Chưa có giao dịch',
                    subtitle: txCtrl.hasActiveFilters
                        ? 'Thử thay đổi bộ lọc hoặc từ khóa tìm kiếm.'
                        : 'Ghi lại chi tiêu đầu tiên của bạn ngay bây giờ!',
                    actionLabel: txCtrl.hasActiveFilters
                        ? 'Xóa bộ lọc'
                        : 'Thêm chi tiêu',
                    onAction: () {
                      if (txCtrl.hasActiveFilters) {
                        _searchCtrl.clear();
                        txCtrl.clearFilters();
                      } else {
                        AddTransactionSheet.show(context);
                      }
                    },
                  )
                : RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: () => txCtrl.loadTransactions(userId),
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: txCtrl.transactions.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final tx = txCtrl.transactions[index];
                        return Dismissible(
                          key: ValueKey(tx.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            color: AppColors.error,
                            child: const Icon(
                              Icons.delete_outline,
                              color: Colors.white,
                            ),
                          ),
                          confirmDismiss: (_) async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Xác nhận xóa'),
                                content: Text(
                                  'Bạn có chắc muốn xóa giao dịch "${tx.title}" không?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('Hủy'),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.error,
                                    ),
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text('Xóa'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed != true || tx.id == null) {
                              return false;
                            }
                            final deleted = await txCtrl.deleteTransaction(
                              tx.id!,
                            );
                            if (deleted && context.mounted) {
                              final userId = context
                                  .read<AuthController>()
                                  .user
                                  ?.id;
                              if (userId != null) {
                                context.read<DashboardController>().load(
                                  userId,
                                );
                                context
                                    .read<BudgetController>()
                                    .refreshProgress(userId);
                                context.read<WalletController>().loadWallets(
                                  userId,
                                );
                              }
                            }
                            return deleted;
                          },
                          onDismissed: (_) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Đã xóa giao dịch "${tx.title}"'),
                              ),
                            );
                          },
                          child: TransactionTile(
                            transaction: tx,
                            onTap: () {
                              AddTransactionSheet.show(
                                context,
                                existingTransaction: tx,
                                initialTitle: tx.title,
                                initialAmount: tx.amount,
                                initialCategoryId: tx.categoryId,
                                initialNote: tx.note,
                                initialDate: tx.date,
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
