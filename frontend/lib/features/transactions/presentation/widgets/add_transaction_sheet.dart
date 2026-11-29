import '../../../../core/utils/vnd_amount.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../budgets/presentation/controllers/budget_controller.dart';
import '../../../categories/presentation/controllers/category_controller.dart';
import '../../../dashboard/presentation/controllers/dashboard_controller.dart';
import '../../../wallets/presentation/controllers/wallet_controller.dart';
import '../controllers/transaction_controller.dart';
import '../../../trips/presentation/widgets/group_expense_split_dialog.dart';
import '../../../../domain/repos/trip_repo.dart';
import '../../../../domain/entities/transaction.dart';

class AddTransactionSheet extends StatefulWidget {
  final Transaction? existingTransaction;
  final String? initialTitle;
  final int? initialAmount;
  final int? initialCategoryId;
  final String? initialNote;
  final DateTime? initialDate;
  final int? tripId;

  const AddTransactionSheet({
    super.key,
    this.existingTransaction,
    this.initialTitle,
    this.initialAmount,
    this.initialCategoryId,
    this.initialNote,
    this.initialDate,
    this.tripId,
  });

  static Future<bool?> show(
    BuildContext context, {
    Transaction? existingTransaction,
    String? initialTitle,
    int? initialAmount,
    int? initialCategoryId,
    String? initialNote,
    DateTime? initialDate,
    int? tripId,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTransactionSheet(
        existingTransaction: existingTransaction,
        initialTitle: initialTitle,
        initialAmount: initialAmount,
        initialCategoryId: initialCategoryId,
        initialNote: initialNote,
        initialDate: initialDate,
        tripId: tripId,
      ),
    );
  }

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  int? _selectedCategory;
  int? _selectedWalletId;
  late DateTime _selectedDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(
      text: widget.existingTransaction?.title ?? widget.initialTitle ?? '',
    );
    _amountCtrl = TextEditingController(
      text:
          (widget.existingTransaction?.amount ?? widget.initialAmount ?? 0) > 0
          ? (widget.existingTransaction?.amount ?? widget.initialAmount)
                .toString()
          : '',
    );
    _noteCtrl = TextEditingController(
      text: widget.existingTransaction?.note ?? widget.initialNote ?? '',
    );
    _selectedCategory =
        widget.existingTransaction?.categoryId ?? widget.initialCategoryId;
    _selectedWalletId = widget.existingTransaction?.walletId;
    _selectedDate =
        widget.existingTransaction?.date ??
        widget.initialDate ??
        DateTime.now();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final rawAmount = tryParseVnd(_amountCtrl.text.trim());
    if (rawAmount == null || rawAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập số tiền hợp lệ lớn hơn 0'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final authCtrl = context.read<AuthController>();
    final user = authCtrl.user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng đăng nhập để thêm giao dịch'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final catCtrl = context.read<CategoryController>();
    final validCategory = catCtrl.findById(_selectedCategory ?? 0);
    if (_selectedCategory == null || validCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn danh mục chi tiêu hợp lệ'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    final userId = user.id;

    ExpenseAllocation? allocation;
    final eventId = widget.existingTransaction?.tripId ?? widget.tripId;
    if (eventId != null) {
      try {
        final members = await context.read<TripRepo>().getMembers(eventId);
        if (!mounted) return;
        allocation = await chooseExpenseAllocation(context, members, rawAmount);
        if (allocation == null || !mounted) return;
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cannot load event members')),
          );
        }
        return;
      }
    }
    setState(() => _isSaving = true);

    final txCtrl = context.read<TransactionController>();
    final existing = widget.existingTransaction;
    final success = existing != null
        ? await txCtrl.updateTransaction(
            Transaction(
              id: existing.id,
              userId: existing.userId,
              participantUserIds: allocation?.participants,
              splitAmounts: allocation?.amounts,
              categoryId: _selectedCategory!,
              amount: rawAmount,
              date: _selectedDate,
              title: _titleCtrl.text.trim(),
              note: _noteCtrl.text.trim().isEmpty
                  ? null
                  : _noteCtrl.text.trim(),
              walletId: _selectedWalletId,
              tripId: existing.tripId,
              paidByUserId: existing.paidByUserId,
              paymentMethod: existing.paymentMethod,
              createdAt: existing.createdAt,
            ),
          )
        : await txCtrl.addTransaction(
            userId: userId,
            participantUserIds: allocation?.participants,
            splitAmounts: allocation?.amounts,
            categoryId: _selectedCategory!,
            amount: rawAmount,
            date: _selectedDate,
            title: _titleCtrl.text.trim(),
            note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
            walletId: _selectedWalletId,
            tripId: widget.tripId,
            paidByUserId: widget.tripId != null ? userId : null,
          );

    if (mounted) {
      setState(() => _isSaving = false);
      if (success) {
        // Refresh dashboard, budgets, and wallets
        context.read<DashboardController>().load(userId);
        context.read<BudgetController>().refreshProgress(userId);
        try {
          context.read<WalletController?>()?.loadWallets(userId);
        } catch (_) {}

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã thêm chi tiêu: ${_titleCtrl.text.trim()} (${Formatters.formatVND(rawAmount)})',
            ),
            backgroundColor: AppColors.primary,
          ),
        );
        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(txCtrl.errorMessage ?? 'Không thể thêm chi tiêu'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Grab handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Sheet Title
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Thêm chi tiêu mới',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Amount field (prominent)
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,

                autofocus:
                    widget.initialAmount == null || widget.initialAmount == 0,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
                decoration: InputDecoration(
                  labelText: 'Số tiền (₫)',
                  hintText: '0',
                  suffixText: '₫',
                  suffixStyle: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                  prefixIcon: const Icon(
                    Icons.payments_outlined,
                    color: AppColors.primary,
                  ),
                  fillColor: AppColors.primaryLight.withValues(alpha: 0.5),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Vui lòng nhập số tiền';
                  }
                  final num = int.tryParse(val.trim());
                  if (num == null || num <= 0) return 'Số tiền phải lớn hơn 0';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Title field
              TextFormField(
                controller: _titleCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Mô tả / Tên chi tiêu',
                  hintText: 'Ví dụ: Ăn trưa, Xăng xe, Cà phê...',
                  prefixIcon: Icon(Icons.edit_outlined),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Vui lòng nhập tên chi tiêu';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Category Selector
              const Text(
                'Danh mục',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final catCtrl = context.watch<CategoryController>();

                  if (catCtrl.isLoading && !catCtrl.isLoaded) {
                    return const SizedBox(
                      height: 40,
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    );
                  }

                  if (catCtrl.errorMessage != null && !catCtrl.isLoaded) {
                    return SizedBox(
                      height: 40,
                      child: Row(
                        children: [
                          const Text(
                            'Không tải được danh mục',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.error,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: catCtrl.refreshCategories,
                            child: const Text(
                              'Thử lại',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  final categories = catCtrl.visibleCategories;
                  if (categories.isEmpty) {
                    return const SizedBox(
                      height: 40,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Chưa có danh mục khả dụng',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }

                  return SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final cat = categories[index];
                        return CategoryChip(
                          category: cat,
                          isSelected: _selectedCategory == cat.id,
                          onTap: () =>
                              setState(() => _selectedCategory = cat.id),
                        );
                      },
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // Date picker
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Ngày: ${Formatters.formatFullDate(_selectedDate)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Wallet selector (if user has wallets)
              Builder(
                builder: (context) {
                  WalletController? walletCtrl;
                  try {
                    walletCtrl = context.watch<WalletController?>();
                  } catch (_) {}
                  final wallets = walletCtrl?.wallets ?? const [];
                  if (wallets.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: DropdownButtonFormField<int?>(
                      initialValue: _selectedWalletId,
                      decoration: const InputDecoration(
                        labelText: 'Ví thanh toán (tùy chọn)',
                        prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Không chọn ví'),
                        ),
                        ...wallets.map(
                          (w) => DropdownMenuItem<int?>(
                            value: w.id,
                            child: Text(
                              '${w.name} (${Formatters.formatVND(w.balance)})',
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _selectedWalletId = v),
                    ),
                  );
                },
              ),

              // Note field
              TextFormField(
                controller: _noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú thêm (không bắt buộc)',
                  hintText: 'Địa điểm, người đi cùng...',
                  prefixIcon: Icon(Icons.sticky_note_2_outlined),
                ),
              ),
              const SizedBox(height: 24),

              // Submit Button
              AppButton(
                label: 'Lưu giao dịch',
                isLoading: _isSaving,
                icon: Icons.check_circle_outline,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
