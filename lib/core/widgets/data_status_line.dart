import 'package:flutter/material.dart';

import '../design/app_typography.dart';
import '../design/design_tokens.dart';

/// One-line status for a financial surface whose latest read failed while it
/// still shows earlier same-account data: the data is labelled possibly stale
/// and the retry is READ-ONLY. Renders nothing when [failed] is false.
class DataStatusLine extends StatelessWidget {
  final bool failed;
  final VoidCallback onRetry;
  final String message;

  const DataStatusLine({
    super.key,
    required this.failed,
    required this.onRetry,
    this.message = 'Làm mới thất bại, số liệu có thể đã cũ.',
  });

  @override
  Widget build(BuildContext context) {
    if (!failed) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        key: const ValueKey('data_status_stale'),
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: BbColors.terracottaText,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              style: BbTypography.metadata(
                size: 12,
                color: BbColors.terracottaText,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Tải lại')),
        ],
      ),
    );
  }
}
