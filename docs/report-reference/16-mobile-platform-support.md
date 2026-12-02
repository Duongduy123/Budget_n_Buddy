# 16 — Mobile platform support

**Scope:** Android and iOS compatibility of the Flutter app: configuration, networking, authentication, permissions, notifications, image picking, and what could or could not be built and run. Detailed prerequisites: [HARDENING_SHARED_INTERFACE.md](../HARDENING_SHARED_INTERFACE.md) section 4. State: 2026-12-02, Product tree, uncommitted.

## 1. Result in one paragraph

Mobile support is **source-level only**. This Windows machine has **no Android SDK** (`flutter doctor`: unable to locate the Android SDK; no `adb`, emulator, AVD or device), so the Android build, emulator and device journeys are **NOT RUN**; iOS **cannot be built on Windows**. The configuration fixes below were validated statically (manifests and plist parse, `flutter analyze` clean), not by running the app. The release-engineering track reached the same blocker (its Android debug build is BLOCKED, see [17](17-integration-and-testing-evidence.md)).

## 2. Configuration and defects fixed (all in `frontend/android/**` and `frontend/ios/Runner/Info.plist`; no Dart change)

| Area | Fix / fact |
|---|---|
| Release permissions | `INTERNET` was missing from the main manifest (a release build could not reach the network): added; `POST_NOTIFICATIONS` (Android 13+), `RECORD_AUDIO` (voice entry); `USE_BIOMETRIC` merged from `local_auth`; no camera/storage permission (`image_picker` uses system intents/photo picker); `<queries>` for the speech recognizer |
| Biometric login | `MainActivity` now extends `FlutterFragmentActivity` (required by `local_auth`; it was unusable with `FlutterActivity`) |
| Network security | release (`src/main`) declares no cleartext allowance: HTTPS only; the loopback/emulator cleartext configuration exists only in `src/debug` and `src/profile` and lists just `10.0.2.2`, `localhost`, `127.0.0.1`; a LAN IP over HTTP is intentionally not allowed (use `adb reverse` or HTTPS) |
| API address | build-time `--dart-define=API_BASE_URL`; development defaults (`http://10.0.2.2:8081/api` on Android, `http://localhost:8081/api` elsewhere) exist only for dev; **release builds must pass an `https://` URL** |
| Signing | reads git-ignored `android/key.properties`; without it the build falls back to the debug key and must not be distributed; CI injects the keystore from secrets |
| Firebase/FCM | initialised only when `FIREBASE_*` dart-defines are supplied (otherwise push is cleanly disabled, no `google-services.json` needed); real delivery needs credentials and a device |
| iOS `Info.plist` | Vietnamese usage strings for camera, photo library, microphone, speech recognition and Face ID; `UIBackgroundModes` = `remote-notification`; display name `Budget&Buddy`; no ATS exception (HTTPS only) |
| Rotation and layout | Android handles `orientation|screenSize|fontScale|density` changes in place; iOS allows portrait and landscape (the app has a landscape layout); widget tests at 360 dp with 1.5x text cover several pages; on-device behaviour unverified |

Toolchain seen: Flutter 3.47.6 (stable), Dart 3.13.5, JDK 21; AGP 9.1.0, Gradle 9.3.1, Kotlin 2.4.0, Java/Kotlin target 17; Android `applicationId` `com.budgetbuddy.budget_buddy`; iOS deployment target 15.0, bundle id `com.budgetbuddy.budgetBuddy`.

## 3. Authentication and credentials on native

Bearer token persisted **only in platform secure storage** (`flutter_secure_storage` 11.2: Android Keystore, iOS Keychain; Android `allowBackup="false"`); Flutter Web persists no token (HttpOnly cookie + CSRF); the old plaintext key is deleted and never migrated; a storage failure never falls back to plaintext; session cookies kept in memory only; FE-SEC rules apply (single configured origin, no redirects, no automatic replay) ([10](10-authentication-authorization-csrf.md)). Verified by `flutter analyze` and 9 scratch cases; **real Keystore/Keychain not run**. A distributable native release build must carry an explicit `https://` `API_BASE_URL` or the app refuses to start (fail-closed guard in `main()`); CI enforcement is the release track's. The avatar flow reuses `image_picker` and `ApiClient.postMultipart` ([14](14-cloudinary-avatar-storage.md)); it was not run on a device.

## 4. Build and run status

| Check | Status |
|---|---|
| Android debug/release build | **NOT RUN / BLOCKED** (no Android SDK) |
| Emulator or device journeys (login, groups, finance, profile/avatar) | **NOT RUN** |
| iOS build or device test | **Not possible on Windows**; configuration inspected and plist updated only |
| Static validation (manifest/plist parse, `flutter analyze`) | PASS |
| Web (Chrome release build) | Implemented & verified (browser smoke; see [15](15-ui-design-system-and-performance.md), [17](17-integration-and-testing-evidence.md)) |

## 5. Prerequisites for a real mobile check

Android SDK (platform and build-tools matching `flutter.compileSdkVersion`, platform-tools, accepted licences) and `flutter config --android-sdk <path>`; then `flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:<port>/api` (emulator) or `adb reverse` plus `http://127.0.0.1:<port>/api` (device), and for release `flutter build appbundle --release --dart-define=API_BASE_URL=https://<host>/api` with the keystore from secrets. iOS needs macOS and Xcode (unsigned `flutter build ios --no-codesign` in CI), the APNs key in Firebase and a `Runner.entitlements` (`aps-environment`), none of which exist.

## 6. Known limitations and testing-track items

iOS push entitlement and a debug-only ATS local-network exception not configured (owner decisions); Bluetooth permission for headset voice entry and Android predictive-back opt-in not changed; no CI Android job yet. Tests the testing track should add (Android manifest policy test, `API_BASE_URL` guard, Android CI job) are listed in the shared interface section 5; the release-engineering branch's CI has no Android job at the time of writing.
