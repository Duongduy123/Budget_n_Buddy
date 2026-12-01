import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/entities/category.dart';
import '../../domain/entities/transaction.dart';
import '../../features/categories/presentation/controllers/category_controller.dart';
import '../constants/formatters.dart';
import '../design/app_typography.dart';
import '../design/design_tokens.dart';

class TransactionTile extends StatelessWidget {
  final Transaction transaction;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const TransactionTile({
    super.key,
    required this.transaction,
    this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    Category? cat;
    try {
      cat = context.watch<CategoryController>().resolve(transaction.categoryId);
    } catch (_) {
      cat = null;
    }

    final catName = cat?.name ?? 'Danh mục không khả dụng';
    final catIcon = cat?.icon ?? Icons.receipt_outlined;
    final catColor = cat?.color ?? BbColors.muted;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: catColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(BbRadii.tile),
              ),
              child: Icon(catIcon, color: catColor, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.title,
                    style: BbTypography.body(
                      size: 14.5,
                      weight: FontWeight.w600,
                      height: 1.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$catName • ${Formatters.formatDate(transaction.date)}'
                    '${transaction.groupBudgetId != null || transaction.tripId != null ? (transaction.tripId != null ? ' • Sự kiện' : ' • Nhóm') : ''}',
                    style: BbTypography.metadata(size: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '−${Formatters.formatVND(transaction.amount)}',
                  style: BbTypography.uiAmount(size: 14.5),
                ),
                if (transaction.note != null && transaction.note!.isNotEmpty)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: Text(
                      transaction.note!,
                      style: BbTypography.metadata(size: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
