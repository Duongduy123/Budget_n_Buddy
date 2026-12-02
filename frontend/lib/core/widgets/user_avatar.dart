import 'package:flutter/material.dart';

import '../design/app_typography.dart';
import '../design/design_tokens.dart';

/// Circular user avatar. Renders the server-confirmed HTTPS avatar URL and
/// falls back to [fallback] (the existing placeholder) when there is no avatar,
/// while the image loads, or when it cannot be loaded. Only `https://` URLs are
/// ever requested: an `http:` or otherwise odd value from the profile is never
/// fetched.
///
/// Cache behaviour: Cloudinary delivery URLs carry a version segment that
/// changes on replacement, so a new avatar is a new URL; the image widget is
/// keyed by the URL so the previous picture is never reused for it. The image
/// is decoded at display size (no full-resolution decode).
class UserAvatar extends StatelessWidget {
  final String? avatarUrl;
  final double size;
  final Widget fallback;

  const UserAvatar({
    super.key,
    required this.avatarUrl,
    required this.size,
    required this.fallback,
  });

  static bool isDisplayable(String? url) =>
      url != null && url.startsWith('https://') && url.length > 'https://'.length;

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl;
    if (!isDisplayable(url)) return SizedBox(width: size, height: size, child: fallback);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: Image.network(
          url!,
          key: ValueKey<String>(url),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: (size * dpr).ceil(),
          errorBuilder: (_, _, _) => fallback,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
              (wasSynchronouslyLoaded || frame != null) ? child : fallback,
        ),
      ),
    );
  }
}

/// The existing profile placeholder: a forest-gradient circle with the user's
/// initial (also shown while an avatar loads or when none is configured).
class UserInitialCircle extends StatelessWidget {
  final String name;
  final double size;

  const UserInitialCircle({super.key, required this.name, required this.size});

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? 'B' : trimmed.substring(0, 1).toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BbColors.forestLight, BbColors.forest],
        ),
        border: Border.all(color: BbColors.white, width: size >= 56 ? 2 : 1),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: BbTypography.pageDisplay(size: size * 0.44, color: BbColors.white),
      ),
    );
  }
}
