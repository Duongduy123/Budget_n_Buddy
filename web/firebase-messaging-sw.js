// ==============================================================================
// Budget&Buddy Branch B — Firebase Messaging Web Push Service Worker
// Description: Receives and presents background push notifications on Web (Chrome/Edge)
// ==============================================================================

importScripts('https://www.gstatic.com/firebasejs/10.14.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.14.0/firebase-messaging-compat.js');

// 1. Resolve Firebase configuration from registration query parameters
let config = null;

try {
  const params = new URL(self.location.href).searchParams;
  const apiKey = params.get('apiKey');
  const projectId = params.get('projectId');
  const messagingSenderId = params.get('messagingSenderId');
  const appId = params.get('appId');
  const authDomain = params.get('authDomain');
  const storageBucket = params.get('storageBucket');

  if (apiKey && projectId && messagingSenderId && appId) {
    config = {
      apiKey: apiKey,
      projectId: projectId,
      messagingSenderId: messagingSenderId,
      appId: appId,
      authDomain: authDomain || `${projectId}.firebaseapp.com`,
      storageBucket: storageBucket || `${projectId}.appspot.com`
    };
  }
} catch (e) {
  console.warn('[firebase-messaging-sw.js] Failed to parse URL parameters:', e);
}

// 2. Fallback to global config if injected by host page
if (!config && self.firebaseConfig && self.firebaseConfig.apiKey && self.firebaseConfig.projectId) {
  config = self.firebaseConfig;
}

// 3. Initialize Firebase if valid configuration is present
if (config) {
  try {
    firebase.initializeApp(config);
    const messaging = firebase.messaging();

    // Background message handler
    messaging.onBackgroundMessage((payload) => {
      console.log('[firebase-messaging-sw.js] Received background push message:', payload);

      // Avoid double-display: if payload contains a notification object,
      // the browser/Firebase Web SDK displays it automatically.
      if (payload.notification) {
        console.log('[firebase-messaging-sw.js] Browser displays payload.notification automatically. Skipping manual display.');
        return;
      }

      // Handle data-only push messages:
      const data = payload.data || {};
      const title = data.title || 'Budget&Buddy Cảnh Báo';
      const body = data.body || data.message || 'Bạn có thông báo mới từ Budget&Buddy';

      const notificationOptions = {
        body: body,
        icon: '/favicon.png',
        badge: '/favicon.png',
        data: data,
        tag: data.id ? `budgetbuddy-${data.id}` : undefined
      };

      return self.registration.showNotification(title, notificationOptions);
    });
  } catch (err) {
    console.error('[firebase-messaging-sw.js] Firebase initialization failed:', err);
  }
} else {
  console.info('[firebase-messaging-sw.js] Service worker running in unconfigured/inactive mode.');
}

// 4. Notification click event handler to focus or open the Budget&Buddy web app safely
self.addEventListener('notificationclick', (event) => {
  event.notification.close();

  const rawData = event.notification.data || {};
  const data = (rawData.FCM_MSG && rawData.FCM_MSG.data) ? rawData.FCM_MSG.data : (rawData.data || rawData);
  let targetUrl = '/';
  if (data.budgetId) {
    targetUrl = '/#/home?tab=budgets&budgetId=' + encodeURIComponent(data.budgetId);
  } else if (data.tripId || data.groupBudgetId) {
    targetUrl = '/#/trips';
  } else {
    targetUrl = '/#/notifications';
  }

  const safeOrigin = self.location.origin;
  const fullTargetUrl = new URL(targetUrl, safeOrigin).href;

  event.waitUntil(
    clients.matchAll({ type: 'window', includeUncontrolled: true }).then((windowClients) => {
      for (let i = 0; i < windowClients.length; i++) {
        const client = windowClients[i];
        if (client.url.startsWith(safeOrigin) && 'focus' in client) {
          if ('navigate' in client) {
            client.navigate(fullTargetUrl);
          }
          return client.focus();
        }
      }
      if (clients.openWindow) {
        return clients.openWindow(fullTargetUrl);
      }
    })
  );
});
