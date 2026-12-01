import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

/// Asks for the exact email of an EXISTING account. The display name and
/// identity come from the server after the member is added; nothing is invented
/// or collected locally.
class AddTripMemberDialog extends StatefulWidget {
  final int tripId;

  const AddTripMemberDialog({super.key, required this.tripId});

  /// Completes with the trimmed email the user entered, or null if cancelled.
  static Future<String?> show(BuildContext context, int tripId) {
    return showDialog<String>(
      context: context,
      builder: (_) => AddTripMemberDialog(tripId: tripId),
    );
  }

  @override
  State<AddTripMemberDialog> createState() => _AddTripMemberDialogState();
}

class _AddTripMemberDialogState extends State<AddTripMemberDialog> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_emailCtrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.person_add_alt_1_rounded, color: AppColors.primary),
          SizedBox(width: 10),
          Text(
            'Thêm thành viên',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nhập email chính xác của tài khoản Budget&Buddy đã tồn tại:',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _emailCtrl,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email *',
                hintText: 'nam@example.com',
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: (val) {
                final v = val?.trim() ?? '';
                if (v.isEmpty) return 'Vui lòng nhập email';
                if (!_email.hasMatch(v)) return 'Email không hợp lệ';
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
