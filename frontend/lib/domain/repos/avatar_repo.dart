import 'dart:typed_data';

import '../entities/user.dart';

/// Why an avatar operation did not complete.
enum AvatarFailure {
  /// Cloudinary storage is not configured on the server (HTTP 503
  /// `AVATAR_STORAGE_NOT_CONFIGURED`): the app is fine, avatar upload is not
  /// available.
  notConfigured,

  /// The server refused the image (HTTP 400 `INVALID_IMAGE`) or the client
  /// detected an unsupported/oversized image before sending.
  invalidImage,

  /// HTTP 413 `IMAGE_TOO_LARGE`.
  tooLarge,

  /// The storage provider failed (HTTP 502 `AVATAR_UPLOAD_FAILED`); the
  /// previous avatar is unchanged.
  uploadFailed,

  /// Session ended / not permitted (401/403).
  unauthorized,

  /// The request was sent but its answer is unknown (timeout, network loss,
  /// unreadable 2xx). The write may have committed; it is never replayed
  /// automatically. Reload the profile to learn the real state.
  outcomeUnknown,

  /// Any other rejection.
  other,
}

class AvatarException implements Exception {
  final AvatarFailure failure;
  final String message;
  const AvatarException(this.failure, this.message);

  @override
  String toString() => 'AvatarException(${failure.name}): $message';
}

/// Avatar capability of an authentication repository. Kept separate from
/// [AuthRepo] so that existing repository fakes stay valid.
abstract interface class AvatarRepo {
  /// Uploads [bytes] (JPEG, PNG or WebP) as the current user's avatar and
  /// returns the profile exactly as the server confirmed it.
  Future<User> uploadAvatar({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  });

  /// Removes the current user's avatar; returns the confirmed profile.
  Future<User> removeAvatar();

  /// Re-reads the profile from the server (also used to resolve an unknown
  /// upload outcome). Returns null when there is no session.
  Future<User?> reloadProfile();
}
