import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../domain/entities/trip.dart';

class AddTripMemberDialog extends StatefulWidget {
  final int tripId;

  const AddTripMemberDialog({super.key, required this.tripId});

  static Future<TripMember?> show(BuildContext context, int tripId) {
    return showDialog<TripMember>(
      context: context,
      builder: (_) => AddTripMemberDialog(tripId: tripId),
    );
  }

  @override
  State<AddTripMemberDialog> createState() => _AddTripMemberDialogState();
}

class _AddTripMemberDialogState extends State<AddTripMemberDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    // Name is required. Email is optional: if it matches a registered account the server adds that
    // account, otherwise the person is added as a guest (no account needed).
    // userId is only a unique placeholder (> 0); the trip is reloaded from the server afterwards.
    final email = _emailCtrl.text.trim();
    final member = TripMember(
      userId: DateTime.now().millisecondsSinceEpoch % 1000000 + 100,
      name: _nameCtrl.text.trim(),
      email: email.isEmpty ? null : email,
      isOwner: false,
    );

    Navigator.of(context).pop(member);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.person_add_alt_1_rounded, color: AppColors.primary),
          SizedBox(width: 10),
          Text('Thêm thành viên', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Không cần có tài khoản. Nếu nhập email của người đã đăng ký, họ sẽ được liên kết với tài khoản đó.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Họ và tên *',
                hintText: 'Ví dụ: Hoàng Nam',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Vui lòng nhập tên thành viên';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email (không bắt buộc)',
                hintText: 'nam@example.com',
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: (val) {
                final v = val?.trim() ?? '';
                if (v.isNotEmpty && !v.contains('@')) return 'Email không hợp lệ';
                return null;
              },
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
          onPressed: _submit,
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          child: const Text('Thêm vào nhóm'),
        ),
      ],
    );
  }
}
