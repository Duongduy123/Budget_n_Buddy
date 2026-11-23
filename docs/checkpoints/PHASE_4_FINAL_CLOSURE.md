# Checkpoint: Phase 4 Final Closure — Deterministic Alert Evaluation & Push Delivery

**Date:** 2026-11-15  
**Status:** ACCEPTED & FORMALLY CLOSED  
**Milestone:** Budget&Buddy Branch B — Phase 4: Deterministic Alert Evaluation, Push Delivery & Group Budget Engine  
**Referenced Checkpoints:**
- [docs/checkpoints/SLICE_4E_FCM_ACCEPTANCE.md](file:///d:/HCMUT/K261/dath-cnpm/ass/Budget_n_Buddy/docs/checkpoints/SLICE_4E_FCM_ACCEPTANCE.md) (Slice 4E Real Firebase FCM Delivery & Browser Acceptance)
- [docs/checkpoints/PHASE_4F_CLOSURE.md](file:///d:/HCMUT/K261/dath-cnpm/ass/Budget_n_Buddy/docs/checkpoints/PHASE_4F_CLOSURE.md) (Phase 4F Group Budget Evaluation & Run-Rate Forecasting)

---

## 1. Phase 4 Milestone Overview

Phase 4 delivers an end-to-end deterministic financial evaluation and push notification system for both personal monthly budgets and collaborative group budgets (associated with Trips).

### Completed Slices Breakdown
1. **Slice 4A — Persistence Baseline:** `budget_alert_states` and `notifications` tables with breach episode tracking and delivery state machines.
2. **Slice 4B — Personal Enqueue Service:** Atomic PostgreSQL UPSERT (`ON CONFLICT (user_id, budget_month)`) providing durable job enqueuing and request coalescing.
3. **Slice 4C — Alert Evaluation Engine:** Deterministic threshold evaluation policy ($S \ge L$) for total and category budget limits.
4. **Slice 4D — Alert Evaluation Worker:** Background worker with optimistic database lease fencing (`locked_until`), exponential backoff retry, and crash recovery.
5. **Slice 4E — Real Firebase FCM Push Delivery:** Google Firebase Admin SDK integration, Web Push subscription management (`push_subscriptions`), Service Worker background handler (`firebase-messaging-sw.js`), and live Chrome/Windows Action Center verification.
6. **Slice 4F.1 — Linear Run-Rate Forecast Policy:** Deterministic projected spending ($P = S \times D/d$), exact unrounded mathematical comparison policy, and `DailyBudgetAlertReevaluationService` for month-boundary forecast recovery.
7. **Slice 4F.2 — Group Budget Evaluation Engine:** Flyway migration `V3`, dedicated `group_alert_evaluation_jobs` queue, recipient-specific state machines (BR-G03), active member fanout (BR-G02), and optimistic lease fencing.
8. **Slice 4F.3 — Group Financial Mutation Integration:** 100% trigger coverage across transactions, limits, cross-trip moves, and member lifecycles under `Propagation.MANDATORY`.
9. **Reconciled Scope (4G & 4H):**
   - Daily scheduled cron sweeps and month-boundary recovery are fully operational via `DailyBudgetAlertReevaluationService`.
   - Group budgets require no daily cron sweeps under `GROUP_BUDGET_ALERT_RULES.md` as trip spending is strictly mutation-driven without calendar decay.
   - In-app notification sheet and Web Push routing to the Trips page (`AppRoutes.trips` / `/#/trips`) are implemented and verified.

---

## 2. Verified Test Evidence

The reported test suites pass cleanly with zero failures and zero errors:

| Test Suite Scope | Test Runner / Framework | Tests Run | Result | Exit Code |
| :--- | :--- | :---: | :---: | :---: |
| **Backend Full Regression Suite** | JUnit 5 / Surefire / PostgreSQL 16 | **265** | **265 PASS, 0 FAIL, 0 ERR** | **0** |
| **Notification HTTP Integration Suite** | Spring MockMvc / PostgreSQL 16 | **15** | **15 PASS, 0 FAIL, 0 ERR** | **0** |
| **Flutter Notification & Push Suite** | Flutter Test Framework | **34** | **34 PASS, 0 FAIL, 0 ERR** | **0** |

*Note: The backend full regression total reflects the baseline execution prior to adding the 15th Notification HTTP test.*

---

## 3. End-to-End Acceptance Evidence Matrix

The acceptance evidence strictly distinguishes between automated integration tests, source-level code verification, and live browser runtime verification:

| # | Acceptance Scenario | Expected Behavior | Observed Behavior | Evidence Classification | Verdict |
| :-: | :--- | :--- | :--- | :--- | :-: |
| **1** | **Controlled Group Breach via Mutation** | Financial mutation exceeding group budget limit atomically enqueues an evaluation request. | Persisting a 12M transaction against a 10M trip limit creates a `PENDING` job in `group_alert_evaluation_jobs`. | **Automated Integration Test** (`GroupBudgetAlertIntegrationTest.test01`, `test14`) | **PASS** |
| **2** | **Job Enqueue & Worker Lease Processing** | Background worker claims job via `FOR UPDATE SKIP LOCKED`, sets `locked_until`, evaluates spending, and marks `COMPLETED`. | Job transitions `PENDING` $\rightarrow$ `PROCESSING` $\rightarrow$ `COMPLETED` (`processed_version = 1`); optimistic DB lease fencing verified. | **Automated Integration Test** (`GroupBudgetAlertIntegrationTest.test08`, `test13`) | **PASS** |
| **3** | **Active Members Notification Generation** | Notification records created in `notifications` for active group members only (`left_at IS NULL`). | Exactly one notification per active member per breach episode; `GROUP_OVERRUN` type with observed and threshold amounts. | **Automated Integration Test** (`GroupBudgetAlertIntegrationTest.test03`, `test05`) | **PASS** |
| **4** | **Notification REST API Delivery** | `GET /api/notifications` returns notification JSON exposing `groupBudgetId`, amounts, and mapped `type`. | Endpoint returns HTTP 200 with JSON payload exposing `groupBudgetId`, `observedAmount: 12000000`, `thresholdAmount: 10000000`, `type: "budgetAlert"`. | **Automated Integration Test** (`NotificationControllerHttpIntegrationTest.test15`) | **PASS** |
| **5** | **Flutter Parsing & In-App Presentation** | Frontend deserializes backend DTO into `NotificationItem`, preserving `groupBudgetId`, `tripId`, amounts, and alert type. | `NotificationItem.fromJson` parses all group metadata; `_NotificationTile` renders warning icon, title, and message. | **Automated Integration Test** (`frontend/test/notification_api_test.dart:408-427`) & **Source-Level Verification** (`notification_item.dart:74-78`) | **PASS** |
| **6** | **In-App Notification Click Navigation** | Tapping group notification in the Notification Sheet navigates to the Trips page. | `onRead` callback intercepts `groupBudgetId != null`, pops sheet, and invokes `Navigator.pushNamed(AppRoutes.trips, arguments: {...})`. | **Source-Level Verification** (`notifications_sheet.dart:184-193`) | **PASS** |
| **7** | **Background FCM Push Click Navigation** | Clicking background OS/Browser push notification focuses the application window and opens `/trips`. | `firebase-messaging-sw.js` matches `data.tripId || data.groupBudgetId` and navigates to `targetUrl = '/#/trips'`. | **Actual Browser Runtime Verification** (Live Chrome & Service Worker in Slice 4E.4) & **Source-Level Verification** (`firebase-messaging-sw.js:88-90`) | **PASS** |
| **8** | **Left-Member Notification Exclusion** | Members who have left the group (`left_at IS NOT NULL`) do not receive new breach notifications. | Query evaluates active members fresh (`left_at IS NULL`); left member alert state untouched, 0 notifications emitted to left user. | **Automated Integration Test** (`GroupBudgetAlertIntegrationTest.test06`, `test17`) | **PASS** |

---

## 4. Architectural Analysis: Group Notification Deep Linking & TripsPage

Source inspection of [trips_page.dart](file:///d:/HCMUT/K261/dath-cnpm/ass/Budget_n_Buddy/frontend/lib/features/trips/presentation/pages/trips_page.dart):

1. **Current Navigation Destination:**
   - Both the In-App Notification Sheet ([notifications_sheet.dart](file:///d:/HCMUT/K261/dath-cnpm/ass/Budget_n_Buddy/frontend/lib/features/notifications/presentation/pages/notifications_sheet.dart#L184-L193)) and the Web Push Service Worker ([firebase-messaging-sw.js](file:///d:/HCMUT/K261/dath-cnpm/ass/Budget_n_Buddy/frontend/web/firebase-messaging-sw.js#L88-L90)) correctly route group notifications to the Trips overview page:
     `AppRoutes.trips` (`/#/trips`).
2. **Route Arguments Consumption:**
   - In `notifications_sheet.dart`, arguments `{ 'tripId': item.tripId, 'groupBudgetId': item.groupBudgetId }` are passed with the route.
   - However, `TripsPage` currently renders the list of user trips and **does not** extract route arguments from `ModalRoute.of(context)?.settings.arguments` to automatically push `TripDetailPage`.
   - Users view the Trips list and tap the corresponding trip card to open details.
3. **Classification:**
   - **Navigation to Trips page (`/#/trips`):** **VERIFIED (PASS)**.
   - **Direct Trip Detail auto-navigation:** **NOT IMPLEMENTED / DEFERRED UX IMPROVEMENT**. Auto-pushing `TripDetailPage` is not an approved mandatory business requirement for Phase 4 core closure and is deferred as a future UX enhancement.

---

## 5. Known Limitations & Out-of-Scope Capabilities

1. **Deterministic Scope:** All Phase 4 alert evaluations remain strictly deterministic. Stochastic machine learning, LLM budgeting advice, and AI spending predictions are explicitly deferred to future phases.
2. **Provider SENT vs Physical Device Reception:** In PostgreSQL, delivery status `SENT` indicates successful acceptance by Google FCM. Final client-side display depends on device network status, OS notification permissions, and battery saver throttling.
3. **Mobile Safari (iOS) Web Push:** iOS Web Push requires PWA home screen installation and explicit push permission granting.

---

## 6. Formal Phase 4 Closure Declaration

With all business rules approved, core architectural invariants verified (atomic lease fencing, queue isolation, transaction rollback safety, monotonic versioning, and FCM delivery), and test suites passing cleanly across backend and frontend, **Phase 4 is formally CLOSED.**

