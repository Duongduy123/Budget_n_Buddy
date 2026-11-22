import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../domain/entities/savings_goal.dart';

class AddGoalSheet extends StatefulWidget {
  final String userId;
  final Function(SavingsGoal) onSave;

  const AddGoalSheet({
    super.key,
    required this.userId,
    required this.onSave,
  });

  static Future<void> show(BuildContext context, {required String userId, required Function(SavingsGoal) onSave}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddGoalSheet(userId: userId, onSave: onSave),
    );
  }

  @override
  State<AddGoalSheet> createState() => _AddGoalSheetState();
}

class _AddGoalSheetState extends State<AddGoalSheet> {
  final _nameCtrl = TextEditingController();
  final _targetAmountCtrl = TextEditingController();
  final _initialAmountCtrl = TextEditingController();
  DateTime? _targetDate;
  String _selectedCategory = 'Khẩn cấp';
  String _selectedColor = '#10B981';

  final List<Map<String, dynamic>> _categories = [
    {'name': 'Khẩn cấp', 'icon': 'shield', 'color': '#10B981'},
    {'name': 'Thiết bị', 'icon': 'laptop', 'color': '#4F46E5'},
    {'name': 'Du lịch', 'icon': 'flight', 'color': '#F59E0B'},
    {'name': 'Phương tiện', 'icon': 'directions_car', 'color': '#3B82F6'},
    {'name': 'Mua sắm', 'icon': 'shopping_bag', 'color': '#EC4899'},
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetAmountCtrl.dispose();
    _initialAmountCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final targetStr = _targetAmountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final targetAmount = int.tryParse(targetStr) ?? 0;
    final initialStr = _initialAmountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final initialAmount = int.tryParse(initialStr) ?? 0;

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng nhập tên mục tiêu')));
      return;
    }
    if (targetAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng nhập số tiền mục tiêu hợp lệ')));
      return;
    }

    final catMeta = _categories.firstWhere((c) => c['name'] == _selectedCategory, orElse: () => _categories.first);

    final goal = SavingsGoal(
      id: '',
      userId: widget.userId,
      name: name,
      targetAmount: targetAmount,
      currentAmount: initialAmount,
      targetDate: _targetDate,
      category: _selectedCategory,
      icon: catMeta['icon'] as String,
      color: _selectedColor,
      createdAt: DateTime.now(),
    );

    widget.onSave(goal);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Tạo hũ mục tiêu tiết kiệm mới', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'Tên mục tiêu (ví dụ: Quỹ khẩn cấp, Mua xe máy...)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _targetAmountCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Mục tiêu cần tiết kiệm (VNĐ)',
                suffixText: 'đ',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _initialAmountCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Số tiền đã có sẵn (tùy chọn)',
                suffixText: 'đ',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Danh mục mục tiêu', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _categories.map((c) {
                final isSelected = _selectedCategory == c['name'];
                return ChoiceChip(
                  label: Text(c['name'] as String),
                  selected: isSelected,
                  selectedColor: AppColors.primaryLight,
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _selectedCategory = c['name'] as String;
                        _selectedColor = c['color'] as String;
                      });
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined, color: AppColors.primary),
              title: Text(
                _targetDate != null
                    ? 'Ngày dự kiến: ${_targetDate!.day}/${_targetDate!.month}/${_targetDate!.year}'
                    : 'Chọn ngày dự kiến hoàn thành (tùy chọn)',
                style: const TextStyle(fontSize: 14),
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 14),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now().add(const Duration(days: 90)),
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
                );
                if (picked != null) setState(() => _targetDate = picked);
              },
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size.fromHeight(52),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Bắt đầu tiết kiệm', style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}
