import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

class ReceiptViewerDialog extends StatelessWidget {
  final String title;
  final String receiptBase64;

  const ReceiptViewerDialog({
    super.key,
    required this.title,
    required this.receiptBase64,
  });

  static Future<void> show(BuildContext context, {required String title, required String receiptBase64}) {
    return showDialog(
      context: context,
      builder: (_) => ReceiptViewerDialog(title: title, receiptBase64: receiptBase64),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget imageWidget;
    try {
      if (receiptBase64.startsWith('data:image') || receiptBase64.length > 100) {
        final cleanBase64 = receiptBase64.contains(',') ? receiptBase64.split(',').last : receiptBase64;
        final bytes = base64Decode(cleanBase64);
        imageWidget = Image.memory(
          bytes,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => _errorPlaceholder(),
        );
      } else {
        imageWidget = _samplePlaceholder();
      }
    } catch (_) {
      imageWidget = _errorPlaceholder();
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.receipt_long_rounded, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Hóa đơn: $title',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.65,
                ),
                color: Colors.grey.shade100,
                child: Center(child: imageWidget),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Đóng', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _samplePlaceholder() {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.receipt_outlined, size: 60, color: AppColors.primary),
          const SizedBox(height: 12),
          const Text(
            'Hóa đơn thanh toán hợp lệ',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            receiptBase64,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _errorPlaceholder() {
    return const Padding(
      padding: EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_outlined, size: 50, color: Colors.grey),
          SizedBox(height: 8),
          Text('Không thể hiển thị ảnh hóa đơn', style: TextStyle(fontSize: 13, color: Colors.grey)),
        ],
      ),
    );
  }
}
