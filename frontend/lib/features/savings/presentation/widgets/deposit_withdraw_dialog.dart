import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../domain/entities/savings_goal.dart';

class DepositWithdrawDialog extends StatefulWidget {
  final SavingsGoal goal;
  final bool isDeposit;
  final Function(int amount) onConfirm;

  const DepositWithdrawDialog({
    super.key,
    required this.goal,
    required this.isDeposit,
    required this.onConfirm,
  });

  static Future<void> show(
    BuildContext context, {
    required SavingsGoal goal,
    required bool isDeposit,
    required Function(int amount) onConfirm,
  }) {
    return showDialog(
      context: context,
      builder: (_) => DepositWithdrawDialog(
        goal: goal,
        isDeposit: isDeposit,
        onConfirm: onConfirm,
      ),
    );
  }

  @override
  State<DepositWithdrawDialog> createState() => _DepositWithdrawDialogState();
}

class _DepositWithdrawDialogState extends State<DepositWithdrawDialog> {
  final _amountCtrl = TextEditingController();

  final List<int> _quickAmounts = [50000, 100000, 200000, 500000, 1000000];

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final amount = int.tryParse(text) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập số tiền hợp lệ')),
      );
      return;
    }

    if (!widget.isDeposit && amount > widget.goal.currentAmount) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Số tiền rút không được vượt quá số dư hiện tại')),
      );
      return;
    }

    widget.onConfirm(amount);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.isDeposit ? 'Nạp tiền vào hũ' : 'Rút tiền từ hũ'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.goal.name} (Hiện có: ${Formatters.formatVND(widget.goal.currentAmount)})',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Số tiền (VNĐ)',
                suffixText: 'đ',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _quickAmounts.map((amt) {
                return ActionChip(
                  label: Text('+${Formatters.formatVND(amt)}', style: const TextStyle(fontSize: 11)),
                  onPressed: () {
                    final current = int.tryParse(_amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                    _amountCtrl.text = (current + amt).toString();
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.isDeposit ? AppColors.success : AppColors.error,
          ),
          onPressed: _submit,
          child: Text(
            widget.isDeposit ? 'Nạp tiền' : 'Rút tiền',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ],
    );
  }
}
