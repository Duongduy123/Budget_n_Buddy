import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../constants/app_colors.dart';

class PickedImageData {
  final String base64;
  final String mimeType;
  final Uint8List bytes;
  final String name;

  const PickedImageData({
    required this.base64,
    required this.mimeType,
    required this.bytes,
    required this.name,
  });
}

class ImagePickerHelper {
  ImagePickerHelper._();

  static final ImagePicker _picker = ImagePicker();

  /// Prompts the user with a dialog to choose between Camera and Gallery
  static Future<PickedImageData?> showImageSourceDialog(BuildContext context) async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Chọn nguồn ảnh hóa đơn',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: AppColors.primary, size: 24),
                ),
                title: const Text(
                  'Chụp ảnh bằng Camera',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                subtitle: const Text(
                  'Chụp trực tiếp biên lai, hóa đơn giấy',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textHint),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.photo_library_rounded, color: Color(0xFF3B82F6), size: 24),
                ),
                title: const Text(
                  'Chọn từ Thư viện ảnh',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                subtitle: const Text(
                  'Chọn ảnh chụp màn hình ngân hàng, e-bill',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textHint),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return null;
    return pickImage(source: source);
  }

  /// Whether this platform can take a photo with the camera (false on most
  /// desktop targets). Gallery selection is always available.
  static bool get supportsCamera {
    try {
      return _picker.supportsImageSource(ImageSource.camera);
    } catch (_) {
      return false;
    }
  }

  /// Picks an image from the specified source, compresses it, and returns [PickedImageData]
  static Future<PickedImageData?> pickImage({
    required ImageSource source,
    double maxWidth = 1024,
    double maxHeight = 1024,
    int imageQuality = 80,
  }) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
        imageQuality: imageQuality,
      );
      if (picked == null) return null;

      final bytes = await picked.readAsBytes();
      final base64Str = base64Encode(bytes);

      // Determine mime type from filename extension
      final name = picked.name.toLowerCase();
      String mime = 'image/jpeg';
      if (name.endsWith('.png')) {
        mime = 'image/png';
      } else if (name.endsWith('.webp')) {
        mime = 'image/webp';
      }

      return PickedImageData(
        base64: base64Str,
        mimeType: mime,
        bytes: bytes,
        name: picked.name,
      );
    } catch (e) {
      debugPrint('[ImagePickerHelper] Error picking image: $e');
      return null;
    }
  }
}
