# 12 — Notification and background-worker architecture

**Scope:** alert evaluation, durable notifications, push delivery, workers and leases, inbox and deep links. Sources: `backend/.../alert/*`, `notification/*`, `push/*`, root [AGENTS.md](../../AGENTS.md) sections 2-4, [FRONTEND-BACKEND-CONTRACT.md](../FRONTEND-BACKEND-CONTRACT.md) ("Notifications" addendum), [HARDENING_SHARED_INTERFACE.md](../HARDENING_SHARED_INTERFACE.md) section 6, evidence `docs/evidence/MVP-HARDENING/bea_notification_checks.py` (results `bea_notification_checks.run2.txt`). Verified 2026-12-02 with the **real alert and push workers and a simulated push transport**.

## 1. Architecture

```mermaid
flowchart LR
  W[Expense / limit / member write] -->|same DB transaction| J[(alert_evaluation_jobs<br/>group_alert_evaluation_jobs)]
  J --> AW[Alert workers<br/>lease-fenced]
  AW --> N[(notifications<br/>inbox + delivery work item)]
  PAY[Payment / offset / archive] -->|same DB transaction| N
  N --> PW[Push delivery worker<br/>lease, bounded backoff]
  PW --> TR{{transport-mode}}
  TR -->|simulated| SIM[SimulatedPushSender]
  TR -->|real, fail-closed| FCM[FcmPushSender -> Firebase]
  PW -->|UNREGISTERED only| PS[(push_subscriptions prune)]
  N --> IN[Inbox API: GET /notifications, mark read, unread-count]
```

| Topic | Fact |
|---|---|
| Queues | one coalescing job row per user-month and per group; `requested_version` vs `processed_version`; lease through `locked_until`; a worker commits only while its claimed lease is still owned (database-level lease predicates, `requireActiveLease` / `requireAcknowledgement`) |
| Schedulers | personal and group alert pollers (`budgetbuddy.alert-worker.*`), push delivery scheduler (`budgetbuddy.push.*`), daily personal re-evaluation at 01:00 Asia/Ho_Chi_Minh |
| Episodes and dedupe | one notification per `(alert_state, breach_episode)`; payment/offset notices unique per `(user, financial_event_key)`; recovery is silent; archived groups raise nothing new |
| **Inbox vs delivery** | the `notifications` row is the inbox item, created in the writing transaction. `status` (PENDING/SENT/FAILED) is the **device push delivery** state; `readAt`/`isRead` is the inbox state. The inbox item exists whether or not any device receives a push |
| Targets and deep links | notification fields `budgetId`, `groupBudgetId`, `categoryId`, `paymentId`, `offsetProposalId`; Flutter `notification_target.dart` routes budget, group, Event and payment/debt destinations. `tripId` is not stored on notifications: Event-linked group alerts resolve through `groupBudgetId` |
| Credentials | `transport-mode=real` fails closed with `IllegalStateException` when FCM credentials are missing or invalid (file path → JSON/Base64 → ADC); `simulated` needs no credentials or network; tokens and keys are never logged (ids only) |

## 2. Push error semantics (decoupled retry vs prune)

| Provider result | Delivery | Subscription |
|---|---|---|
| `UNREGISTERED` (410) | FAILED | **pruned** |
| `INVALID_ARGUMENT` (400), `SENDER_ID_MISMATCH` (403), `THIRD_PARTY_AUTH_ERROR` (401) | FAILED, non-retryable | **preserved** |
| `UNAVAILABLE` (503), `INTERNAL` (500), `QUOTA_EXCEEDED` (429) | retried with bounded exponential backoff | **preserved** |
| healthy device | SENT | kept |

## 3. Evaluation results (2026-12-02)

| Area | Result |
|---|---|
| Personal total and category thresholds | **PASS**: one notification per breach episode, none on repeated evaluation, none on recovery, a new episode creates exactly one (`breach_episode` 1→2) |
| Group lifetime and group category thresholds | **PASS**: one per active member at evaluation time; re-evaluation after a member left creates no duplicate for the remaining members. The rule "departed members get none" (BR-G02) was not separately exercised |
| Debt payment notices | **PASS**: `PAYMENT_SENT` to the payer, `PAYMENT_RECEIVED` to the creditor, `paymentId` = receipt id; a same-key replay creates no duplicate |
| Text, recipients, type and IDs | Vietnamese text everywhere checked; recipients and resource IDs correct |
| Read state | mark-read idempotent, unread count and read-all correct; cross-user read or mark → 403; account isolation verified |
| Archived target | the notification stays readable with its `groupBudgetId`, while `GET /group-budgets/{id}` and `/summary` → 404 `GROUP_NOT_FOUND`; the client must show "closed" and not retry |
| Push semantics, 7 simulated devices | all rows of the table above reproduced; in every case the inbox notification exists regardless of delivery |
| Real FCM error-code mapping | `FcmPushSenderTest` 9/9 PASS (unit level) |
| Lease fencing and worker lifecycle | existing PostgreSQL tests on a disposable database: `PushLeasePostgresTest` 5/5, `alert.GroupAlertLifecyclePostgresTest` 9/9, rest of the `alert` package 16: 30/30 PASS |
| Suite | **61/61 PASS** |

## 4. Defects found and fixed

- The FCM data payload lacked `paymentId` and `offsetProposalId`, so payment/offset pushes opened only the inbox; both are now included (`tripId` cannot be added: it is not stored).
- Client side: the Flutter click routing handles `paymentId`; archived/closed group targets are treated as closed.
- Accepted, not changed: `GET/POST /push-subscriptions` echo the **owner's own** device token (aliases `token`/`fcmToken`/`endpoint`) to that owner only (an existing test asserts it; other users never see it, verified). Offset notifications store only `offset_proposal_id` (no `group_budget_id`), so the app opens the own-debts screen for them.

## 5. Status and limitations

| Item | Status |
|---|---|
| Alert evaluation, durable inbox, workers, leases, simulated push, retry/prune semantics | Implemented & verified (live and automated) |
| Real FCM delivery to a device | **NOT RUN** (no credentials, no device); `real` mode stays fail-closed |
| Older classes with a hard-coded `localhost:5432` and pre-migrated schema (`AlertEvaluationWorkerIntegrationTest`, `PushDeliveryIntegrationTest`, `AlertEvaluationJobEnqueueIntegrationTest`) | fail on fixture setup in this environment: not a regression, **not meaningfully run** |
| Known limitations | no broker or new orchestration by design; notifications created before the MVP-final Vietnamese change keep their English text; no per-notification delivery receipt beyond `status`/`sent_at`; push on iOS needs APNs/entitlement setup not done ([16](16-mobile-platform-support.md)) |

**Real push setup (configuration only):** set `BUDGETBUDDY_PUSH_TRANSPORT_MODE=real`, supply a Firebase service account through `BUDGETBUDDY_PUSH_FCM_CREDENTIALS_PATH`, `..._JSON` or `GOOGLE_APPLICATION_CREDENTIALS` (optionally `BUDGETBUDDY_PUSH_FCM_PROJECT_ID`), enable the worker, and test with a real device token; delivery is not claimed until that device test is run.
