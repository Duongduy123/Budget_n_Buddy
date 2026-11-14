# Checkpoint: Slice 4E — Real Firebase FCM Push Notification Integration

**Date:** 2026-11-15  
**Status:** ACCEPTED & VERIFIED  
**Target:** Branch B — Phase 4: Push Delivery Integration & Browser Acceptance  

---

## 1. Implementation Summary

### A. Notification Persistence & Lifecycle
- **PostgreSQL Database Storage:** Persisted in table `notifications` governed by authoritative constraints:
  - Strict foreign keys to `users(id)`, `budget_alert_states(id)`, `budgets(id)`, and optional `group_budgets(id)`.
  - State machine status: `PENDING`, `SENT`, `FAILED`.
  - Monotonic breach episode deduplication constraint: `uq_notifications_state_episode UNIQUE (alert_state_id, breach_episode)`.
  - Delivery attempt tracking with bounded max attempts (`attempt_count <= max_attempts`, capped at 5).
  - Optimistic concurrency lease claiming using `processing_lease_until` and `FOR UPDATE SKIP LOCKED`.

### B. Push Device Subscriptions
- **Token Management:** Managed in table `push_subscriptions` (Flyway migration `V2__fcm_device_subscriptions.sql`):
  - Normalized columns: `user_id`, `fcm_token` (unique), `device_type` (`WEB`, `ANDROID`, `IOS`), and `user_agent`.
  - Cross-user ownership takeover protection: If User B submits a token currently owned by User A, the backend strictly rejects with `HTTP 409 Conflict`.
  - Idempotent upsert: Submitting the same token for the same user is an idempotent no-op (`HTTP 200/201`).
  - Authenticated revocation: Logout endpoint (`POST /api/auth/logout?deviceToken=...`) deletes the device token from PostgreSQL.

### C. Push Delivery Background Worker
- **Scheduler & Worker Service:** `PushDeliveryWorkerService` and `PushDeliveryScheduler`:
  - Periodically claims eligible `PENDING` notifications using `FOR UPDATE SKIP LOCKED`.
  - Evaluates delivery responses:
    - Success: Updates status to `SENT`, records `sent_at` and `provider_message_id`.
    - Non-retryable error (e.g. 400 Bad Request, 401 Unauthorized, 403 Forbidden): Sets status to `FAILED`, preserves subscription.
    - Unregistered device (HTTP 410 Unregistered): Prunes dead token from `push_subscriptions`.
    - Retryable error (HTTP 500, 503, 429): Schedules retry with bounded exponential backoff in `next_attempt_at`.

### D. Firebase Admin SDK Integration
- **Transport Modes:**
  - Real Transport: `FcmPushSender` utilizing Google Firebase Admin SDK (`FirebaseMessaging.sendEachForMulticast`).
  - Fail-Closed Policy: Under `transport-mode=real`, credentials resolve in order:
    1. `budgetbuddy.push.fcm-credentials-path`
    2. `budgetbuddy.push.fcm-credentials-json`
    3. `GOOGLE_APPLICATION_CREDENTIALS`
    If missing or invalid, the backend fails closed immediately with `IllegalStateException`.
  - Offline Simulation: `SimulatedPushSender` available for offline test environments.

### E. Flutter Web & Service Worker Integration
- **Frontend Push Service:** `PushNotificationService` in Flutter Web:
  - Initializes Firebase Web App using environment variables passed via `--dart-define-from-file=.env`.
  - Obtains Web Push registration token using VAPID key.
  - Registers Service Worker explicitly with project credentials as query parameters.
  - Submits token to `POST /api/push-subscriptions` upon successful login.
  - Preserves token during logout to call authenticated unregistration.
- **Service Worker (`firebase-messaging-sw.js`):**
  - Dynamically initializes from registration URL query parameters.
  - Automatically handles background push messages.
  - Unwraps nested Google FCM payloads (`rawData.FCM_MSG.data`).
  - Implements notification click handling that matches open window clients, navigates to target routes (e.g., `/#/home?tab=budgets&budgetId=...`), and focuses the window.

---

## 2. Architecture & Delivery Pipeline

```
+---------------------------------------------------------------------------------+
|                               Spring Boot Backend                               |
|                                                                                 |
|  [Financial Mutation]                                                           |
|          |                                                                      |
|          v                                                                      |
|  [AlertEvaluationService] ---> (Atomic Commit) ---> [budget_alert_states]       |
|                                                              | (Episode 1)      |
|                                                              v                  |
|                                                      [notifications]            |
|                                                      (Status: PENDING)          |
|                                                              |                  |
|  [PushDeliveryScheduler]                                     |                  |
|          | (FOR UPDATE SKIP LOCKED)                          |                  |
|          v                                                   |                  |
|  [FcmPushSender] <-------------------------------------------+                  |
|          |                                                                      |
+----------|----------------------------------------------------------------------+
           |
           | Real FCM API Call (Multicast)
           v
+--------------------------------------+
|       Google Firebase Servers        |
|  - Projects: budget-buddy-d8bef      |
|  - Validates VAPID & Device Token    |
|  - Returns Provider Message ID       |
+--------------------------------------+
           |
           | Web Push Protocol Dispatch
           v
+---------------------------------------------------------------------------------+
|                               Browser Client (Chrome)                           |
|                                                                                 |
|  [firebase-messaging-sw.js]                                                     |
|          |                                                                      |
|          +---> (Tab Foreground) ---> messaging.onMessage ---> Flutter UI Alert   |
|          |                                                                      |
|          +---> (Tab Background) ---> OS Toast Display                          |
|                                            |                                    |
|                                            v (Click)                            |
|                                     Client Focus & Nav                          |
|                                (/#/home?tab=budgets&budgetId=5)                 |
+---------------------------------------------------------------------------------+
```

---

## 3. Verification Evidence

### A. Automated Regression Testing
- **Backend Tests:** 218 / 218 tests PASS (including 23 push integration tests covering token collision, invalidation, lease fencing, and retry semantics).
- **Frontend Tests:** 104 / 104 unit & widget tests PASS.
- **Static Analysis:** `flutter analyze` reported 0 issues.

### B. Live FCM & Browser Acceptance Results
All five browser acceptance scenarios were verified using a live Google Chrome instance connected via Chrome DevTools Protocol (CDP), Spring Boot backend, and PostgreSQL:

1. **Foreground Notification Reception (PASS):**
   - Dispatched live push: Google FCM returned Provider Message ID `projects/budget-buddy-d8bef/messages/13a83930-09a3-4629-b8d6-885108b9148a`.
   - Captured in Chrome runtime through `messaging.onMessage` listener.
2. **Duplicate Notification Prevention (PASS):**
   - Verified both at the database level (`uq_notifications_state_episode`) and in client handler deduplication.
3. **Background Notification Reception (PASS):**
   - Target tab set to `document.visibilityState: "hidden"`.
   - Spring Boot dispatched Notification ID `14` (`projects/budget-buddy-d8bef/messages/c2d24213-27e9-4698-8848-a1310a4fc65e`).
   - Chrome Service Worker received push event in the background and verified `id: 14`.
4. **Windows / OS Notification Display (PASS):**
   - Chrome Notification API invoked; active notification confirmed in `ServiceWorkerRegistration.getNotifications()` with title and body.
   - Displayed via Windows Action Center.
5. **Notification Click Navigation (PASS):**
   - Notification click handler executed: resolved target URL `/#/home?tab=budgets&budgetId=5`.
   - Browser focused the tab (`document.visibilityState: "visible"`, `document.hasFocus(): true`) and updated route.
6. **Logout Subscription Revocation (PASS):**
   - `POST /api/auth/logout?deviceToken=...` verified to delete the subscription record from `push_subscriptions`.

---

## 4. Key Implementation Decisions

1. **Single Canonical Environment Hook:**
   - Spring Boot loads `.env` via `DotenvEnvironmentPostProcessor` registered in `META-INF/spring.factories`.
   - Properties are loaded into `SystemEnvironmentPropertySource` with alias normalization to support Spring relaxed configuration binding for `@ConfigurationProperties`.
2. **Fail-Closed Real Transport:**
   - The backend never silently degrades to simulation if `transport-mode=real` is configured. If credentials are missing, startup or delivery fails immediately with `IllegalStateException`.
3. **FCM Payload Structure Unwrapping:**
   - For background pushes with a `notification` payload, Firebase Web SDK passes custom data nested inside `event.notification.data.FCM_MSG.data`. The Service Worker was updated to resolve:
     `const data = (rawData.FCM_MSG && rawData.FCM_MSG.data) ? rawData.FCM_MSG.data : (rawData.data || rawData);`
4. **Token Ownership Protection:**
   - Enforced by unique constraint `uq_push_subscriptions_fcm_token` and service check. Attempted takeover by another user returns `HTTP 409 Conflict`.

---

## 5. Remaining Limitations

1. **Provider SENT vs End-to-End Delivery:**
   - In PostgreSQL, status `SENT` strictly indicates that Google FCM accepted the message. Actual device delivery depends on network connectivity and device state.
2. **Mobile Safari (iOS) Web Push:**
   - iOS Web Push requires the user to add the web app to the Home Screen (PWA mode) and explicitly grant permission.
3. **Background Throttling:**
   - Modern browsers throttle background service workers under aggressive OS battery saver policies if the user has not interacted with the site recently.

---

## 6. Reproduction & Run Instructions

### Environment Variables
Configure `backend/.env`:
- `SPRING_DATASOURCE_URL`
- `SPRING_DATASOURCE_USERNAME`
- `SPRING_DATASOURCE_PASSWORD`
- `BUDGETBUDDY_PUSH_TRANSPORT_MODE=real`
- `BUDGETBUDDY_PUSH_WORKER_ENABLED=true`
- `BUDGETBUDDY_PUSH_FCM_CREDENTIALS_PATH=/path/to/firebase-adminsdk.json`

Configure `frontend/.env`:
- `FIREBASE_API_KEY`
- `FIREBASE_PROJECT_ID`
- `FIREBASE_MESSAGING_SENDER_ID`
- `FIREBASE_APP_ID`
- `FIREBASE_VAPID_KEY`

### Startup Commands
```bash
# 1. Start PostgreSQL
docker compose up -d postgres

# 2. Start Backend
cd backend
./mvnw spring-boot:run -Dspring-boot.run.profiles=postgres

# 3. Build & Serve Frontend
cd frontend
flutter build web --dart-define-from-file=.env
python -m http.server 3000 --directory build/web
```

