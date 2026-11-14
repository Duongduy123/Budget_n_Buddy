import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Configuration options for Firebase Cloud Messaging in Budget&Buddy.
///
/// Values can be supplied at build/run time using:
///   --dart-define=FIREBASE_API_KEY=...
///   --dart-define=FIREBASE_APP_ID=...
///   --dart-define=FIREBASE_MESSAGING_SENDER_ID=...
///   --dart-define=FIREBASE_PROJECT_ID=...
///   --dart-define=FIREBASE_AUTH_DOMAIN=...
///   --dart-define=FIREBASE_STORAGE_BUCKET=...
///   --dart-define=FIREBASE_VAPID_KEY=...
class FirebaseConfigOptions {
  FirebaseConfigOptions._();

  static const String apiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: '',
  );

  static const String appId = String.fromEnvironment(
    'FIREBASE_APP_ID',
    defaultValue: '',
  );

  static const String messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
    defaultValue: '',
  );

  static const String projectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: '',
  );

  static const String authDomain = String.fromEnvironment(
    'FIREBASE_AUTH_DOMAIN',
    defaultValue: '',
  );

  static const String storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
    defaultValue: '',
  );

  /// Web Push VAPID key (paired with Firebase Cloud Messaging Web Push certificate)
  static const String vapidKey = String.fromEnvironment(
    'FIREBASE_VAPID_KEY',
    defaultValue: '',
  );

  /// Whether the required Firebase credentials have been supplied at build/runtime.
  /// If false, Firebase initialization enters a clean disabled state without bogus network attempts.
  static bool get isConfigured {
    return apiKey.trim().isNotEmpty &&
        projectId.trim().isNotEmpty &&
        messagingSenderId.trim().isNotEmpty &&
        appId.trim().isNotEmpty;
  }

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return const FirebaseOptions(
        apiKey: apiKey,
        appId: appId,
        messagingSenderId: messagingSenderId,
        projectId: projectId,
        authDomain: authDomain,
        storageBucket: storageBucket,
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return const FirebaseOptions(
          apiKey: apiKey,
          appId: appId,
          messagingSenderId: messagingSenderId,
          projectId: projectId,
        );
      case TargetPlatform.iOS:
        return const FirebaseOptions(
          apiKey: apiKey,
          appId: appId,
          messagingSenderId: messagingSenderId,
          projectId: projectId,
        );
      default:
        throw UnsupportedError(
          'Default FirebaseOptions have not been configured for $defaultTargetPlatform',
        );
    }
  }
}
