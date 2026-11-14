import 'dart:js_interop';

@JS('registerBudgetBuddyServiceWorker')
external void _registerSW(
  JSString apiKey,
  JSString projectId,
  JSString messagingSenderId,
  JSString appId,
);

/// Web implementation of service worker registrator passing compile-time Firebase configuration.
void registerServiceWorkerWithConfig({
  required String apiKey,
  required String projectId,
  required String messagingSenderId,
  required String appId,
}) {
  try {
    _registerSW(
      apiKey.toJS,
      projectId.toJS,
      messagingSenderId.toJS,
      appId.toJS,
    );
  } catch (_) {
    // Non-critical, ignore if window helper is not present
  }
}
