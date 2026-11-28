import 'package:flutter/material.dart';

class BuddyQuickChips extends StatelessWidget {
  final List<String> options;
  final ValueChanged<String> onSelected;

  const BuddyQuickChips({
    super.key,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: options.map((opt) {
          return ActionChip(
            label: Text(
              opt,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF8B5CF6),
              ),
            ),
            backgroundColor: const Color(0xFFF3E8FF),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFDDD6FE)),
            ),
            onPressed: () => onSelected(opt),
          );
        }).toList(),
      ),
    );
  }
}

