import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

class AddTripMemberDialog extends StatefulWidget {
  final int tripId;

  const AddTripMemberDialog({super.key, required this.tripId});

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
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              validator: (value) => value != null && value.contains('@')
                  ? null
                  : 'Nhập email tài khoản đã đăng ký',
              decoration: const InputDecoration(
                labelText: 'Email (không bắt buộc)',
                hintText: 'nam@example.com',
                prefixIcon: Icon(Icons.email_outlined),
              ),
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
