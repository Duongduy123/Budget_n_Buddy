import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/entities/trip_split.dart';

class AddTripExpenseSheet extends StatefulWidget {
  final Trip trip;
  final String currentUserId;
  final Function(TripExpense) onSave;

  const AddTripExpenseSheet({
    super.key,
    required this.trip,
    required this.currentUserId,
    required this.onSave,
  });

  static Future<void> show(
    BuildContext context, {
    required Trip trip,
    required String currentUserId,
    required Function(TripExpense) onSave,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTripExpenseSheet(
        trip: trip,
        currentUserId: currentUserId,
        onSave: onSave,
      ),
    );
  }

  @override
  State<AddTripExpenseSheet> createState() => _AddTripExpenseSheetState();
}

class _AddTripExpenseSheetState extends State<AddTripExpenseSheet> {
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  late String _payerUserId;
  final Set<String> _selectedMembers = {};

  @override
  void initState() {
    super.initState();
    _payerUserId = widget.currentUserId;
    if (!widget.trip.members.any((m) => m.userId == _payerUserId) && widget.trip.members.isNotEmpty) {
      _payerUserId = widget.trip.members.first.userId;
    }
    _selectedMembers.addAll(widget.trip.members.map((m) => m.userId));
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleCtrl.text.trim();
    final amountText = _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final amount = int.tryParse(amountText) ?? 0;

    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập tên khoản chi')),
      );
      return;
    }

    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập số tiền hợp lệ')),
      );
      return;
    }

    if (_selectedMembers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn ít nhất 1 người chia tiền')),
      );
      return;
    }

    final payer = widget.trip.members.firstWhere(
      (m) => m.userId == _payerUserId,
      orElse: () => TripMember(userId: _payerUserId, name: 'Tôi'),
    );

    final expense = TripExpense(
      id: '',
      tripId: widget.trip.id,
      title: title,
      amount: amount,
      payerUserId: _payerUserId,
      payerName: payer.name,
      splitMembers: _selectedMembers.toList(),
      date: DateTime.now(),
    );

    widget.onSave(expense);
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
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Thêm khoản chi nhóm',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: 'Mục chi tiêu (ví dụ: Ăn tối, Vé xe...)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Số tiền (VNĐ)',
                suffixText: 'đ',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Ai là người đã trả tiền?', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _payerUserId,
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: widget.trip.members.map((m) {
                return DropdownMenuItem(
                  value: m.userId,
                  child: Text(m.name + (m.userId == widget.currentUserId ? ' (Bạn)' : '')),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _payerUserId = val);
              },
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Chia cho ai?', style: TextStyle(fontWeight: FontWeight.w600)),
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_selectedMembers.length == widget.trip.members.length) {
                        _selectedMembers.clear();
                      } else {
                        _selectedMembers.addAll(widget.trip.members.map((m) => m.userId));
                      }
                    });
                  },
                  child: Text(_selectedMembers.length == widget.trip.members.length ? 'Bỏ chọn hết' : 'Tất cả'),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: widget.trip.members.map((m) {
                final isSelected = _selectedMembers.contains(m.userId);
                return FilterChip(
                  label: Text(m.name),
                  selected: isSelected,
                  selectedColor: AppColors.primaryLight,
                  checkmarkColor: AppColors.primary,
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _selectedMembers.add(m.userId);
                      } else {
                        _selectedMembers.remove(m.userId);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Lưu khoản chi', style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}
