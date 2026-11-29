import '../../../../core/utils/vnd_amount.dart';

import 'package:flutter/material.dart';

import '../../../../domain/entities/trip.dart';

class ExpenseAllocation {
  final List<int> participants;
  final Map<int, int>? amounts;
  const ExpenseAllocation(this.participants, this.amounts);
}

Future<ExpenseAllocation?> chooseExpenseAllocation(
  BuildContext context,
  List<TripMember> members,
  int amount,
) async {
  final selected = members.map((member) => member.userId).toSet();
  final controllers = {
    for (final member in members) member.userId: TextEditingController(),
  };
  var manual = false;
  String? error;
  final route = DialogRoute<ExpenseAllocation>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Chia khoản chi'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  title: const Text('Nhập số tiền từng người'),
                  value: manual,
                  onChanged: (value) => setState(() => manual = value),
                ),
                for (final member in members) ...[
                  CheckboxListTile(
                    title: Text(member.name),
                    value: selected.contains(member.userId),
                    onChanged: (value) => setState(() {
                      if (value == true) {
                        selected.add(member.userId);
                      } else {
                        selected.remove(member.userId);
                      }
                    }),
                  ),
                  if (manual && selected.contains(member.userId))
                    TextField(
                      controller: controllers[member.userId],
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Số tiền VND',
                      ),
                    ),
                ],
                if (error != null)
                  Text(error!, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              final shares = <int, int>{};
              if (manual) {
                for (final id in selected) {
                  final value = tryParseVnd(controllers[id]!.text);
                  if (value == null || value < 0) {
                    setState(() => error = 'Nhập số tiền nguyên không âm');
                    return;
                  }
                  shares[id] = value;
                }
              }
              if (selected.isEmpty ||
                  (manual &&
                      shares.values.fold<int>(0, (a, b) => a + b) != amount)) {
                setState(
                  () => error =
                      'Chọn người tham gia và kiểm tra tổng bằng $amount VND',
                );
                return;
              }
              Navigator.pop(
                dialogContext,
                ExpenseAllocation(selected.toList(), manual ? shares : null),
              );
            },
            child: const Text('Áp dụng'),
          ),
        ],
      ),
    ),
  );
  try {
    return await Navigator.of(context).push(route);
  } finally {
    await route.completed;
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }
}
