import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/utils/image_picker_helper.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../../domain/repos/avatar_repo.dart';
import '../controllers/auth_controller.dart';

/// Maximum accepted size (matches the server limit).
const int kAvatarMaxBytes = 5 * 1024 * 1024;

/// Image type from the actual bytes (JPEG, PNG or WebP), never from a file
/// name or a client-supplied MIME type. Null = unsupported/unreadable.
String? detectAvatarContentType(Uint8List b) {
  if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (b.length >= 8 &&
      b[0] == 0x89 &&
      b[1] == 0x50 &&
      b[2] == 0x4E &&
      b[3] == 0x47 &&
      b[4] == 0x0D &&
      b[5] == 0x0A &&
      b[6] == 0x1A &&
      b[7] == 0x0A) {
    return 'image/png';
  }
  if (b.length >= 12 &&
      b[0] == 0x52 && // R
      b[1] == 0x49 && // I
      b[2] == 0x46 && // F
      b[3] == 0x46 && // F
      b[8] == 0x57 && // W
      b[9] == 0x45 && // E
      b[10] == 0x42 && // B
      b[11] == 0x50) {
    // P
    return 'image/webp';
  }
  return null;
}

String avatarFileName(String contentType) => switch (contentType) {
  'image/png' => 'avatar.png',
  'image/webp' => 'avatar.webp',
  _ => 'avatar.jpg',
};

/// Bottom sheet to change or remove the signed-in user's avatar:
/// choose (gallery/camera) -> preview -> explicit confirmation -> upload.
/// The previous avatar stays visible and valid until the server confirms the
/// new profile; nothing here ever fabricates a success.
class AvatarSheet extends StatefulWidget {
  const AvatarSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AvatarSheet(),
    );
  }

  @override
  State<AvatarSheet> createState() => _AvatarSheetState();
}

class _AvatarSheetState extends State<AvatarSheet> {
  Uint8List? _bytes;
  String? _contentType;
  String? _localError;
  bool _picking = false;

  Future<void> _pick(ImageSource source) async {
    if (_picking) return;
    setState(() {
      _picking = true;
      _localError = null;
    });
    final picked = await ImagePickerHelper.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (!mounted) return;
    if (picked == null) {
      setState(() => _picking = false); // cancelled / not permitted
      return;
    }
    final type = detectAvatarContentType(picked.bytes);
    String? error;
    if (type == null) {
      error = 'Định dạng ảnh không được hỗ trợ. Hãy chọn ảnh JPEG, PNG hoặc WebP.';
    } else if (picked.bytes.length > kAvatarMaxBytes) {
      error = 'Ảnh quá lớn (tối đa 5 MB).';
    }
    context.read<AuthController>().clearAvatarStatus();
    setState(() {
      _picking = false;
      _localError = error;
      _bytes = error == null ? picked.bytes : null;
      _contentType = error == null ? type : null;
    });
  }

  Future<void> _save() async {
    final bytes = _bytes;
    final type = _contentType;
    if (bytes == null || type == null) return;
    final ctrl = context.read<AuthController>();
    final ok = await ctrl.uploadAvatar(
      bytes: bytes,
      filename: avatarFileName(type),
      contentType: type,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Đã cập nhật ảnh đại diện.')),
      );
    }
  }

  Future<void> _remove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa ảnh đại diện?'),
        content: const Text('Ảnh hiện tại sẽ được gỡ khỏi hồ sơ của bạn.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ctrl = context.read<AuthController>();
    final ok = await ctrl.removeAvatar();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Đã xóa ảnh đại diện.')),
      );
    }
  }

  String? _serverMessage(AuthController c) {
    switch (c.avatarFailure) {
      case null:
        return null;
      case AvatarFailure.notConfigured:
        return 'Chưa cấu hình lưu trữ ảnh trên máy chủ nên chưa thể đổi ảnh đại diện. '
            'Các tính năng khác vẫn dùng bình thường.';
      case AvatarFailure.outcomeUnknown:
        return '${c.avatarMessage ?? 'Không xác nhận được kết quả.'} '
            'Nhấn "Kiểm tra lại" để xem ảnh hiện tại — ứng dụng sẽ không tự gửi lại.';
      default:
        return c.avatarMessage ?? 'Không cập nhật được ảnh đại diện.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AuthController>();
    final user = ctrl.user;
    final busy = ctrl.avatarBusy;
    final serverMessage = _serverMessage(ctrl);
    final message = _localError ?? serverMessage;
    final notConfigured = ctrl.avatarFailure == AvatarFailure.notConfigured;
    final unknown = ctrl.avatarFailure == AvatarFailure.outcomeUnknown;
    final name = user?.name ?? '';
    final hasAvatar = UserAvatar.isDisplayable(user?.avatarUrl);

    const double preview = 112;
    Widget previewWidget;
    if (_bytes != null) {
      previewWidget = ClipOval(
        child: Image.memory(
          _bytes!,
          key: const ValueKey('avatar_preview'),
          width: preview,
          height: preview,
          fit: BoxFit.cover,
          cacheWidth: 224,
          gaplessPlayback: true,
        ),
      );
    } else {
      previewWidget = UserAvatar(
        avatarUrl: user?.avatarUrl,
        size: preview,
        fallback: UserInitialCircle(name: name, size: preview),
      );
    }

    return Material(
      color: BbColors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: BbColors.muted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Ảnh đại diện',
                  style: BbTypography.sectionTitle(size: 22),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Semantics(
                        label: _bytes != null
                            ? 'Xem trước ảnh đại diện mới'
                            : 'Ảnh đại diện hiện tại',
                        image: true,
                        child: previewWidget,
                      ),
                      if (busy)
                        const SizedBox(
                          width: 112,
                          height: 112,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _bytes != null
                      ? 'Xem trước — chưa lưu. Nhấn "Lưu ảnh đại diện" để xác nhận.'
                      : (hasAvatar
                            ? 'Chọn ảnh mới để thay thế ảnh hiện tại.'
                            : 'Chọn ảnh JPEG, PNG hoặc WebP (tối đa 5 MB).'),
                  style: BbTypography.metadata(size: 12.5),
                  textAlign: TextAlign.center,
                ),
                if (message != null) ...[
                  const SizedBox(height: 10),
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: const ValueKey('avatar_message'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        message,
                        style: BbTypography.body(size: 13, color: BbColors.ink),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('avatar_pick_gallery'),
                        onPressed: (busy || _picking || notConfigured)
                            ? null
                            : () => _pick(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('Thư viện'),
                      ),
                    ),
                    if (ImagePickerHelper.supportsCamera) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const ValueKey('avatar_pick_camera'),
                          onPressed: (busy || _picking || notConfigured)
                              ? null
                              : () => _pick(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera_outlined, size: 18),
                          label: const Text('Chụp ảnh'),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                if (unknown)
                  FilledButton(
                    key: const ValueKey('avatar_recheck'),
                    onPressed: busy
                        ? null
                        : () async {
                            final ok = await ctrl.reloadProfile();
                            if (!mounted) return;
                            if (ok) {
                              setState(() {
                                _bytes = null;
                                _contentType = null;
                              });
                            }
                          },
                    child: const Text('Kiểm tra lại'),
                  )
                else
                  FilledButton(
                    key: const ValueKey('avatar_save'),
                    onPressed: (_bytes == null || busy || notConfigured)
                        ? null
                        : _save,
                    child: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Lưu ảnh đại diện'),
                  ),
                if (hasAvatar && _bytes == null && !unknown)
                  TextButton(
                    key: const ValueKey('avatar_remove'),
                    onPressed: (busy || notConfigured) ? null : _remove,
                    child: const Text('Xóa ảnh đại diện'),
                  ),
                TextButton(
                  onPressed: busy ? null : () => Navigator.of(context).pop(),
                  child: const Text('Đóng'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
