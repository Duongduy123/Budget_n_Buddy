# Checkpoint: Phase 4F Closure — Group Budget Alert Evaluation & Deterministic Forecasting

**Date:** 2026-11-15  
**Status:** ACCEPTED & CLOSED  
**Target:** Branch B — Phase 4: Deterministic Financial Alert Evaluation & Group Budget Engine  
**Test Suite Status:** 265 / 265 Tests Passing (Exit Code: 0)

---

## 1. Executive Summary

Phase 4F successfully extends the Budget&Buddy Branch B financial evaluation pipeline from personal monthly budgets to collaborative group budgets (associated with Trips) while formalizing deterministic run-rate forecasting.

All three planned slices of Phase 4F are fully implemented, verified, and closed:
- **Slice 4F.1:** Deterministic Linear Run-Rate Forecast Alert Policy & Month-Boundary Reevaluation.
- **Slice 4F.2:** Asynchronous Group Budget Alert Evaluation Engine with Durable Queue (`group_alert_evaluation_jobs`), Recipient-Specific States, and Optimistic Lease Fencing.
- **Slice 4F.3:** Group Financial Mutation Integration (end-to-end triggers for transactions, limits, trip moves, and member lifecycles).

---

## 2. Completed Slices

### A. Slice 4F.1 — Deterministic Forecast Budget Alerts
- **Linear Run-Rate Forecasting:** Implemented `LinearRunRateForecastCalculator` calculating projected end-of-month spending based on elapsed days in the calendar month.
- **Mathematical Precision Policy:** Threshold decisions compare exact unrounded double precision values ($P > L$) while presentation amounts remain half-up rounded whole VND integers to avoid false positives.
- **Month-Boundary Recovery:** Introduced `DailyBudgetAlertReevaluationService` ensuring past-month `FORECAST_OVERRUN` states recover when crossing month boundaries even without new transactions.

### B. Slice 4F.2 — Group Budget Alert Evaluation Engine
- **Flyway Migration V3:** Created `V3__group_budget_alert_evaluation.sql` adding `group_alert_evaluation_jobs` and evolving `budget_alert_states` constraints to support strongly-typed `'GROUP'` and `'GROUP_CATEGORY'` scopes with composite foreign keys.
- **Asynchronous Queue Infrastructure:** Implemented `GroupAlertEvaluationJobEntity`, `GroupAlertEvaluationJobRepository`, `GroupAlertJobLeaseService`, and `GroupAlertEvaluationWorkerService`.
- **Database-Authoritative Fencing:** Enforced lease claims via `SELECT FOR UPDATE SKIP LOCKED` and database-fenced completion (`WHERE locked_until = :claimedLockedUntil AND locked_until >= clock_timestamp()`).
- **Recipient-Specific States (BR-G03):** Each active member tracks their own state machine record in `budget_alert_states` and receives dedicated notifications in `notifications` (BR-G02).
- **Episode Deduplication & Recovery:** Monotonic `breach_episode` prevents repeated notifications during an ongoing breach; state automatically recovers below threshold (BR-G04, BR-G05).

### C. Slice 4F.3 — Group Budget Financial Mutation Integration
- **Universal Mutation Wiring:** Bound every relevant financial mutation in `TransactionService` and `TripService` to atomic asynchronous enqueue (`Propagation.MANDATORY`).
- **Cross-Group Transaction Moves:** Moving a transaction between trips atomically enqueues evaluation for **both** the source and target group budgets.
- **Member Lifecycle Events:** Adding or reactivating a member in a breached group triggers evaluation for the new member while preserving deduplication for existing members.
- **Transactional Atomicity:** Rolled-back financial mutations guarantee no committed evaluation jobs are left behind.

---

## 3. Approved Business Rules Reference

Full business rules are approved and documented in:
- [FORECAST_ALERT_RULES.md](file:///d:/HCMUT/K261/dath-cnpm/ass/Budget_n_Buddy/docs/business-rules/FORECAST_ALERT_RULES.md): Rules BR-F01 through BR-F07 (Linear run-rate forecasting, rounding precision, notification suppression, and daily reevaluation).
- [GROUP_BUDGET_ALERT_RULES.md](file:///d:/HCMUT/K261/dath-cnpm/ass/Budget_n_Buddy/docs/business-rules/GROUP_BUDGET_ALERT_RULES.md): Rules BR-G01 through BR-G10 (Total & category scope evaluation, active member fanout, recipient-specific states, episode deduplication, recovery semantics, left-member exclusion, durable queue, version-based coalescing, and atomic lease fencing).

---

## 4. Architecture: Personal vs. Group Evaluation

The evaluation engine enforces strict isolation between personal and group budget processing pipelines:

```
Personal Pipeline                                  Group Pipeline
─────────────────────────────────────────────────  ─────────────────────────────────────────────────
Domain Key: (userId, budgetMonth)                  Domain Key: groupBudgetId (tripId)
Queue Table: alert_evaluation_jobs                 Queue Table: group_alert_evaluation_jobs
Coalescing: UNIQUE (user_id, budget_month)         Coalescing: UNIQUE (group_budget_id)
Scope Types: BUDGET, CATEGORY                      Scope Types: GROUP, GROUP_CATEGORY
State Machine: budget_alert_states                 State Machine: budget_alert_states (recipient-specific)
Target Entity: budgets / budget_category_limits     Target Entity: group_budgets / group_budget_category_limits
Lease Claim: FOR UPDATE SKIP LOCKED                Lease Claim: FOR UPDATE SKIP LOCKED
Fencing: locked_until >= clock_timestamp()         Fencing: locked_until >= clock_timestamp()
Worker: AlertEvaluationWorkerService               Worker: GroupAlertEvaluationWorkerService
```

### Queue Isolation & Concurrency Invariants
1. **Independent Queues:** Personal and group evaluations execute concurrently without row lock contention or shared queue state.
2. **Version Handshake (`requested_version` vs `processed_version`):**
   - When a financial mutation occurs while a worker is `PROCESSING`, `upsertJob` increments `requested_version` and marks `status = 'PENDING'`.
   - On completion, `acknowledgeSuccess` observes `requested_version > :evaluatedVersion` and automatically resets the job to `PENDING` with cleared locks for immediate reevaluation.
3. **Optimistic Database Lease Fencing:** Stale or expired workers attempting completion after lease expiry are rejected (0 rows updated) and trigger atomic transaction rollback.

---

## 5. Financial Mutation Trigger Coverage Matrix

| Financial Mutation | Service Handler | Enqueue Target | Handshake / Guarantee |
| :--- | :--- | :--- | :--- |
| **Create Trip Transaction** | `TransactionService.createTransaction` | Target `groupBudgetId` | Transactional (`MANDATORY`) |
| **Update Transaction Amount/Date** | `TransactionService.updateTransaction` | Attached `groupBudgetId` | Reevaluates breach or recovery |
| **Change Transaction Category** | `TransactionService.updateTransaction` | Attached `groupBudgetId` | Category limit breach / recovery |
| **Move Transaction Between Trips** | `TransactionService.updateTransaction` / `attachTransactionToTrip` | Source & Target `groupBudgetId` | Both groups reevaluated |
| **Detach Transaction from Trip** | `TransactionService.detachTransactionFromTrip` / `TripService.detachTransaction` | Source `groupBudgetId` | Source group recovers |
| **Delete Trip Transaction** | `TransactionService.deleteTransaction` | Attached `groupBudgetId` | Recovery evaluated |
| **Update Group Total Limit** | `TripService.updateGroupBudgetLimit` | Target `groupBudgetId` | Threshold breach or recovery |
| **Set/Update Group Category Limit** | `TripService.setGroupCategoryLimit` | Target `groupBudgetId` | Category threshold evaluated |
| **Delete Group Category Limit** | `TripService.removeGroupCategoryLimit` | Target `groupBudgetId` | Category breach recovers |
| **Add / Reactivate Member** | `TripService.addMember` | Target `groupBudgetId` | Notifies new member of breach |
| **Member Leaves / Removed** | `TripService.leaveTrip` / `removeMember` | Target `groupBudgetId` | Excludes left member (BR-G06) |

---

## 6. Automated Test Evidence

The entire backend test suite passes cleanly against PostgreSQL 16:
- **Total Tests Run:** **265**
- **Failures:** **0**
- **Errors:** **0**
- **Skipped:** **0**
- **Exit Code:** **0**

### Key Test Suites Breakdown
- `GroupBudgetAlertIntegrationTest`: **17 tests** (Breach, category breach, recovery, member exclusion, coalescing, lease expiration, stale rollback, retry/failure, isolation, in-flight race protection, cross-trip moves, rollback atomicity, category changes, member lifecycle).
- `TripAndGroupBudgetServiceIntegrationTest`: **19 tests** (Trip domain operations, atomic creation, permissions, cascading).
- `TripControllerHttpIntegrationTest`: **20 tests** (HTTP/MockMvc endpoints).
- `AlertEvaluationEngineIntegrationTest`: **24 tests** (Personal evaluation engine).
- `AlertEvaluationWorkerIntegrationTest`: **15 tests** (Personal evaluation worker & fencing).
- `AlertEvaluationJobEnqueueIntegrationTest`: **19 tests** (Personal enqueue & UPSERT).
- `ForecastAlertIntegrationTest`: **16 tests** (Linear run-rate calculation & threshold policies).
- `NotificationControllerHttpIntegrationTest`: **14 tests** (Notification listing, read markers, security).
- `PushDeliveryIntegrationTest` & `PushSubscriptionHttpIntegrationTest`: **23 tests** (Slice 4E push backend).
- Unit & Configuration Suites: **98 tests** (Persistence, controllers, auth, dotenv precedence, FCM sender).

---

## 7. Known Limitations & Deferred AI Capabilities

1. **Decoupled Push Delivery:** Generated group notifications (`NotificationEntity`) are written with `status = 'PENDING'`. Delivery to physical devices relies on the existing decoupled Push Delivery Worker (Slice 4E).
2. **Zero Stochastic AI Dependency:** Phase 4F strictly enforces deterministic financial evaluation using whole-number comparisons and linear calendar run-rate formulas. All machine learning, LLM budgeting advice, and predictive heuristics are explicitly deferred to future phases.
3. **Client-Side Notification Presentation:** While the Flutter Web push listener and service worker handle incoming FCM background/foreground pushes, frontend UI rendering of group-specific notifications in the In-App Notification Sheet and Trips detail tab remains for subsequent frontend integration.

---

## 8. Remaining Phase 4 Planned Slices & Roadmap

With Phase 4F formally closed, the Phase 4 roadmap stands as follows:

| Slice | Focus Area | Status |
| :--- | :--- | :--- |
| **Slice 4A** | Entity & Notification Persistence Baseline | **COMPLETED** |
| **Slice 4B** | Personal Alert Evaluation Job Enqueue Service | **COMPLETED** |
| **Slice 4C** | Personal Threshold Evaluation Engine & Policy | **COMPLETED** |
| **Slice 4D** | Personal Worker Lease Fencing & Scheduling | **COMPLETED** |
| **Slice 4E** | Real Firebase FCM Push Delivery & Browser Acceptance | **COMPLETED** |
| **Slice 4F** | Group Budget Alert Evaluation & Linear Run-Rate Forecasting | **COMPLETED** |
| **Slice 4G** | **Scheduled Daily Alert Evaluation Worker & Month-End Transition Automation** (Daily cron reevaluation of forecasts across active budgets) | **NEXT PLANNED SLICE** |
| **Slice 4H** | **Frontend In-App Group Alert UI & Notification Sheet Routing** (Trips deep linking from group notifications in Flutter Web) | **PLANNED** |

