import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/entities/trip_split.dart';

class AddTripExpenseSheet extends StatefulWidget {
  final Trip trip;
  final String currentUserId;
  final TripExpense? existingExpense;
  final Function(TripExpense) onSave;

  const AddTripExpenseSheet({
    super.key,
    required this.trip,
    required this.currentUserId,
    this.existingExpense,
    required this.onSave,
  });

  static Future<void> show(
    BuildContext context, {
    required Trip trip,
    required String currentUserId,
    TripExpense? existingExpense,
    required Function(TripExpense) onSave,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTripExpenseSheet(
        trip: trip,
        currentUserId: currentUserId,
        existingExpense: existingExpense,
        onSave: onSave,
      ),
    );
  }

  @override
  State<AddTripExpenseSheet> createState() => _AddTripExpenseSheetState();
}

class _AddTripExpenseSheetState extends State<AddTripExpenseSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late String _payerUserId;
  late String _selectedCategory;
  String? _receiptBase64;
  final Set<String> _selectedMembers = {};
  final ImagePicker _picker = ImagePicker();

  final List<Map<String, dynamic>> _categories = [
    {'id': 'dining', 'name': 'Ăn uống', 'icon': Icons.restaurant_outlined, 'color': AppColors.catFood},
    {'id': 'hotel', 'name': 'Chỗ ở', 'icon': Icons.hotel_outlined, 'color': AppColors.primary},
    {'id': 'transport', 'name': 'Di chuyển', 'icon': Icons.directions_car_outlined, 'color': AppColors.catTransport},
    {'id': 'activity', 'name': 'Vui chơi', 'icon': Icons.attractions_outlined, 'color': AppColors.catEntertainment},
    {'id': 'shopping', 'name': 'Mua sắm', 'icon': Icons.shopping_bag_outlined, 'color': AppColors.catShopping},
    {'id': 'other', 'name': 'Khác', 'icon': Icons.more_horiz_outlined, 'color': AppColors.catOther},
  ];

  @override
  void initState() {
    super.initState();
    final exp = widget.existingExpense;
    _titleCtrl = TextEditingController(text: exp?.title ?? '');
    _amountCtrl = TextEditingController(text: exp != null ? exp.amount.toString() : '');
    _payerUserId = exp?.payerUserId ?? widget.currentUserId;
    if (!widget.trip.members.any((m) => m.userId == _payerUserId) && widget.trip.members.isNotEmpty) {
      _payerUserId = widget.trip.members.first.userId;
    }
    _selectedCategory = exp?.category ?? 'dining';
    _receiptBase64 = exp?.receiptImageBase64;

    if (exp != null && exp.splitMembers.isNotEmpty) {
      _selectedMembers.addAll(exp.splitMembers);
    } else {
      _selectedMembers.addAll(widget.trip.members.map((m) => m.userId));
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        final base64String = base64Encode(bytes);
        setState(() {
          _receiptBase64 = base64String;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Đã chọn ảnh hóa đơn thành công!'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Không thể chọn ảnh: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
              title: const Text('Chụp ảnh bằng Camera'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
              title: const Text('Chọn ảnh từ Thư viện / Tệp máy'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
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
      id: widget.existingExpense?.id ?? '',
      tripId: widget.trip.id,
      title: title,
      amount: amount,
      category: _selectedCategory,
      payerUserId: _payerUserId,
      payerName: payer.name,
      splitMembers: _selectedMembers.toList(),
      receiptImageBase64: _receiptBase64,
      date: widget.existingExpense?.date ?? DateTime.now(),
    );

    widget.onSave(expense);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingExpense != null;
    final validPayerId = widget.trip.members.any((m) => m.userId == _payerUserId)
        ? _payerUserId
        : (widget.trip.members.isNotEmpty ? widget.trip.members.first.userId : null);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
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
            Text(
              isEditing ? 'Chỉnh sửa khoản chi nhóm' : 'Thêm khoản chi nhóm',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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

            // Danh mục chi tiêu
            const Text('Danh mục chi tiêu', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _categories.map((cat) {
                final isSelected = _selectedCategory == cat['id'];
                final color = cat['color'] as Color;
                return ChoiceChip(
                  avatar: Icon(cat['icon'] as IconData, size: 16, color: isSelected ? Colors.white : color),
                  label: Text(cat['name'] as String),
                  selected: isSelected,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textPrimary,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 12,
                  ),
                  onSelected: (selected) {
                    if (selected) {
                      setState(() => _selectedCategory = cat['id'] as String);
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Hóa đơn đính kèm
            const Text('Ảnh hóa đơn / Chứng từ', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  Icon(
                    _receiptBase64 != null ? Icons.receipt_long : Icons.add_photo_alternate_outlined,
                    color: _receiptBase64 != null ? AppColors.primary : Colors.grey,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _receiptBase64 != null
                          ? 'Đã đính kèm ảnh hóa đơn thực tế'
                          : 'Chưa có hóa đơn đính kèm',
                      style: TextStyle(
                        fontSize: 13,
                        color: _receiptBase64 != null ? AppColors.primary : AppColors.textSecondary,
                        fontWeight: _receiptBase64 != null ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ),
                  if (_receiptBase64 != null)
                    IconButton(
                      icon: const Icon(Icons.close, size: 18, color: Colors.grey),
                      tooltip: 'Xóa ảnh',
                      onPressed: () => setState(() => _receiptBase64 = null),
                    )
                  else
                    ElevatedButton.icon(
                      onPressed: _showImageSourceDialog,
                      icon: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                      label: const Text('Chụp / Chọn ảnh', style: TextStyle(fontSize: 12, color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        minimumSize: const Size(0, 36),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            const Text('Ai là người đã trả tiền?', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(12),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: validPayerId,
                  items: widget.trip.members.map((m) {
                    return DropdownMenuItem<String>(
                      value: m.userId,
                      child: Text(m.name + (m.userId == widget.currentUserId ? ' (Bạn)' : '')),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _payerUserId = val);
                  },
                ),
              ),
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
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size.fromHeight(52),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                isEditing ? 'Lưu cập nhật khoản chi' : 'Lưu khoản chi',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
