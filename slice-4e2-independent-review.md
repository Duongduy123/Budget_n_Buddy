# Independent Code Review — Slice 4E.2: Push Notification Delivery Backend
## Budget&Buddy Branch B

**Reviewer role:** Independent Senior Backend Code Reviewer  
**Review date:** 2026-11-14  
**Scope:** Slice 4E.2 — Push Notification Delivery Backend  
**Methodology:** Direct source-code inspection, schema analysis, test inspection  
**Verdict basis:** Evidence from workspace files only — not from Gemini's self-report

---

## A. Executive Verdict

### **APPROVE WITH CONDITIONS**

The backbone of Slice 4E.2 is architecturally sound. The persistence layer, delivery worker design, subscription management API, and test infrastructure are all well-structured and pass the full backend regression suite (186/186). Schema invariants are preserved. Security fundamentals are correct.

**However**, three issues prevent an unconditional approval:

1. **P0 — Design Policy Ambiguity (Security):** Cross-user endpoint reassignment is deliberate code, but is not marked as an explicit design decision anywhere in the code or docs. Any user who knows another user's endpoint URL can silently take ownership of that push subscription. This must be explicitly accepted in writing or restricted.

2. **P1 — No Real Web Push:** `DefaultPushSender` performs zero actual network delivery. VAPID is not referenced in delivery code. The implementation is a fully simulated stub. This is deferred functionality, not a defect — but the milestone must be declared *partially* complete for external delivery.

3. **P2 — `attempt_count` incremented before success check in claim phase:** `claimNotificationForDelivery` increments `attempt_count` atomically during the claim (not on failure). If a worker crashes *before* sending, the attempt counter is permanently consumed even though no delivery was attempted. Combined with a 5-attempt cap, this can silently reduce effective retries.

None of these block MVP use if conditions are accepted. Conditions are listed in Section G.

---

## B. Implementation Inventory

### Actually Implemented

| Feature | Status | Evidence |
|---|---|---|
| Push subscription registration (POST) | ✅ Complete | `PushSubscriptionController`, `PushSubscriptionService` |
| Push subscription listing (GET) | ✅ Complete | `PushSubscriptionController` |
| Push subscription deletion by ID/endpoint (DELETE) | ✅ Complete | `PushSubscriptionController`, `PushSubscriptionService` |
| Cross-user deletion authorization (403) | ✅ Complete | `PushSubscriptionService.deleteSubscriptionById/ByEndpoint` |
| Upsert semantics for duplicate endpoint | ✅ Complete (with policy issue — see P0) | `PushSubscriptionService.registerSubscription` lines 55–60 |
| Atomic worker claim with FOR UPDATE SKIP LOCKED | ✅ Complete | `NotificationRepository.findEligibleNotificationIdsForDelivery` |
| Lease fencing on delivery acknowledgment | ✅ Complete | `recordDeliverySuccess`, `recordDeliveryFailure` both require `processing_lease_until = :claimedLeaseUntil` |
| Exponential backoff (bounded) | ✅ Complete | `PushDeliveryWorkerService.computeBackoffSeconds` |
| Hard 5-attempt cap (enforced by DB constraint) | ✅ Complete | `chk_notification_max_attempts_cap`, `chk_notification_attempt_limit` in V1 |
| Zero-subscription SENT path | ✅ Complete | `processSingleNotification` lines 140–148 |
| All-endpoints-pruned SENT path | ✅ Complete | lines 191–200 |
| 410/404 subscription pruning | ✅ Complete | lines 166–171 |
| `read_at` decoupled from delivery status | ✅ Complete | `markOneAsRead` / `recordDeliverySuccess` are independent operations |
| Financial transaction independence | ✅ Complete | Delivery worker runs in separate transaction; alert evaluation job is upstream and already committed |
| Crash recovery via expired-lease re-claim | ✅ Complete | Claim query: `processing_lease_until < clock_timestamp()` |
| Background scheduler | ✅ Complete | `PushDeliveryScheduler` with `@ConditionalOnProperty` |
| PushSender SPI interface | ✅ Complete | Properly decoupled `PushSender` interface |

### Simulated (Not Real)

| Feature | Status | Note |
|---|---|---|
| Actual Web Push HTTP request | ❌ Simulated | `DefaultPushSender` logs and returns a UUID; no network call made |
| VAPID authentication | ❌ Not implemented in sender | `WebPushProperties` holds VAPID fields; sender ignores them |
| Payload encryption (RFC 8291 / AESGCM) | ❌ Not implemented | No encryption library in `pom.xml` or sender |
| Browser push service compatibility | ❌ Untestable | No real endpoint contacted |
| Response timeout / connection error handling | ❌ Absent | Simulated sender cannot time out |

### Deferred

| Feature | Status |
|---|---|
| Flutter client Web Push integration | Explicitly deferred to Slice 4E.3 |
| Real VAPID push library integration | Deferred — SPI is ready for it |
| Per-device delivery tracking | Deferred — schema supports it; not implemented |

### Missing Required Features

None for the declared MVP scope of Slice 4E.2 (push backend infrastructure + subscription management REST API). The simulation of actual push delivery is acknowledged and architecturally designed to be replaced.

---

## C. Findings

| Severity | Component | Finding |
|---|---|---|
| **P0** | `PushSubscriptionService` | Cross-user endpoint reassignment allowed silently |
| **P1** | `DefaultPushSender` | No real Web Push; VAPID/encryption absent |
| **P1** | `NotificationRepository.claimNotificationForDelivery` | `attempt_count` incremented on claim, not on failure — burns retries on crashes |
| **P2** | `PushDeliveryWorkerService.processSingleNotification` | Partial multi-device failure not retried — transient + permanent = wrong path |
| **P2** | `PushSubscriptionController` / `NotificationController` | In-memory token store (`AuthService`) is not JVM-restart-safe |
| **P2** | `DefaultPushSender` | Endpoint URL arbitrary string — SSRF risk in real sender replacement |
| **P2** | `NotificationService.getNotificationById` | Uses `findById` (no user filter), then checks ownership in Java — TOCTOU minor |
| **P3** | `application.properties` | H2 datasource URL duplicated (lines 4+6); line 4 shadowed by line 6 |
| **P3** | `WebPushProperties` | VAPID property key paths inconsistent (`vapid.public-key` in properties vs `vapidPublicKey` naming) |

---

### Finding Detail: P0 — Cross-User Endpoint Reassignment

**File:** `PushSubscriptionService.java`, lines 55–60  
**Code:**
```java
if (existingOpt.isPresent()) {
    entity = existingOpt.get();
    entity.setUserId(userId);  // ← Silently replaces owner
    entity.setP256dh(request.getP256dh().trim());
    entity.setAuthKey(request.getAuthKey().trim());
```

**Observed behavior:** If User A registers endpoint `https://push.example.com/device-X`, then User B sends a registration request with the same `endpoint`, User B is granted ownership of `device-X` and User A's subscription is silently overwritten. User B now receives User A's push notifications on that device. User A receives nothing.

**Expected behavior:** One of the following (choose explicitly):
- **Policy A (Defensible):** Only the current owner of an endpoint may update it. Return 409 Conflict or no-op when endpoint is owned by a different user.
- **Policy B (Deliberate device handoff):** Allow any user to claim an endpoint, treating push endpoint as the authoritative device identity. Document this as explicit design.

**Impact:** If Policy A is correct, this is a **data isolation defect** — push notifications can be silently misdirected to a different user. For a financial alert app, this means User A's budget breach alert reaches User B's device.

**Is this a vulnerability?** Yes if real notifications with financial context are delivered. For the current MVP with simulated push, there is no immediate harm. When real push is activated in Slice 4E.3, this silently becomes a data leak.

**Test gap:** `test3_RegisterSubscription_UpsertDuplicateEndpoint` only tests same-user upsert, not cross-user. `test6_CrossUserDelete_RejectedWith403` tests deletion but not registration-based takeover.

**Recommended fix (no schema change required):** Add a check in `registerSubscription`:
```java
if (existingOpt.isPresent() && !existingOpt.get().getUserId().equals(userId)) {
    // Either reject or silently treat as new subscription attempt
    throw new SecurityException("Endpoint already registered by another user");
}
```

**Schema change needed:** No.

---

### Finding Detail: P1 — No Real Web Push Delivery

**File:** `DefaultPushSender.java`, lines 32–59  
**Observed behavior:** `send()` performs no HTTP request. It inspects the endpoint URL for magic substrings (`expired-410`, `transient-503`, etc.) and returns deterministic mocked results. VAPID private key, p256dh, and authKey are **never used anywhere in delivery**.

**What this means concretely:**
- 186 tests pass, but zero real browser push notifications can be sent.
- `SENT` in the database means "processed by the simulation worker", not "delivered to a browser."
- All tests that assert `status = 'SENT'` are testing simulation semantics, not real delivery.

**Expected behavior:** A real `PushSender` implementation using VAPID authentication + RFC 8291 AES-GCM payload encryption + HTTP/2 delivery to a real push service (FCM, Mozilla Autopush, etc.) must exist for real delivery.

**Impact:** This is an intentional deferral, not a defect, **if explicitly declared**. The PushSender SPI is properly designed for replacement. However, the milestone report must not describe the system as "delivering push notifications to browsers" — it delivers simulated notifications only.

**Classification:** P1 because it is the stated goal of the milestone ("reliable push notification delivery"). The word "reliable" cannot be substantiated without real delivery.

**Recommended action:** Add a clear note in the acceptance report: *"Real browser push delivery is deferred. The current DefaultPushSender is a deterministic simulation for CI testing only. Slice 4E.3 must wire a real VAPID sender."*

**Schema change needed:** No.

---

### Finding Detail: P1 — Attempt Counter Burned on Crash-Before-Send

**File:** `NotificationRepository.java`, lines 39–50 (`claimNotificationForDelivery`)  
```sql
UPDATE notifications
SET processing_lease_until = ...,
    attempt_count = attempt_count + 1,   -- ← incremented HERE, before any send
    updated_at = ...
WHERE id = :id
```

**Scenario:**
1. Worker A claims notification, `attempt_count` becomes 1.
2. Worker A crashes before calling `pushSender.send()`.
3. Lease expires; Worker B reclaims the notification. `attempt_count` becomes 2.
4. This repeats 5 times. Notification transitions to `FAILED` after 5 claims with 0 actual delivery attempts.

**Observed behavior:** `attempt_count` is consumed by claims, not by actual delivery failures.

**Expected behavior for a true retry system:** `attempt_count` increments when a delivery attempt results in a verifiable transient failure, not when the job is merely claimed.

**Impact:** In pathological cases (JVM OOM after claim, repeated crashes), a notification can silently be marked FAILED with no delivery ever attempted. For a financial alert system, this means a budget breach notification could silently expire without ever reaching any device.

**Classification:** P1 — affects reliability contract directly.

**Mitigating factors:**
- Crash recovery exists: expired leases are re-claimable.
- The 5-attempt cap is generous.
- In practice, a healthy worker processes within the same JVM context.
- For MVP: acceptable known limitation.

**Alternative approach (no schema change):** Increment `attempt_count` only in `recordDeliveryFailure`, not in `claimNotificationForDelivery`. The claim would only set `processing_lease_until`. Risk: if a worker crashes after sending successfully but before calling `recordDeliverySuccess`, the lease expires and another worker re-sends — creating a **duplicate delivery**.

**Trade-off:** Current design → retries burned by crashes. Alternative → duplicate delivery on crash-after-send. For push notifications (non-idempotent), duplicate delivery is worse than missed delivery in most user experience models.

**Recommended action:** Document this explicitly as an accepted design decision: "We increment attempt_count at claim time, not failure time. This prevents duplicate external delivery at the cost of wasted retry budget if a worker crashes before sending. With 5 attempts and 30-second lease, real crash scenarios are rare."

**Schema change needed:** No.

---

### Finding Detail: P2 — Partial Multi-Device Failure Logic

**File:** `PushDeliveryWorkerService.java`, lines 183–213

**Scenario:** User has 2 subscriptions: `device-active` (success) and `device-503` (transient failure).

**Observed behavior:**
- `successCount = 1`, `permanentFailCount = 0`
- Enters branch: `if (successCount > 0)` → marks `SENT`

**Assessment:** This is semantically reasonable — at least one device received the notification. However, `device-503` will never be retried because the notification is `SENT`.

**Scenario 2:** User has 2 subscriptions: `device-410` (pruned) and `device-503` (transient).
- `permanentFailCount = 1`, `successCount = 0`
- `subscriptions.size() == 2`, `permanentFailCount == 1`, not equal to `subscriptions.size()`
- Enters `else` branch → schedules retry

**However:** After pruning `device-410`, only `device-503` remains. Next retry attempt will find only 1 subscription (the 503 one). This is correct behavior — the retry is appropriate.

**But:** The `subscriptions.size()` comparison on line 191 uses the original list size *before* pruning mutations. The comparison `subscriptions.size() == permanentFailCount` could be incorrect if deletions are deferred by JPA — but since `pushSubscriptionRepository.delete(sub)` is called within the same transaction as the evaluation, and `findByUserId` already loaded the list before deletion, the count should be stable. This is a minor code clarity issue.

**Recommended action:** Add a comment explaining that `subscriptions.size()` reflects pre-pruning count, and `permanentFailCount` counts pruned items in this iteration. No code change required for correctness.

---

### Finding Detail: P2 — In-Memory Session Token Store

**File:** `AuthService.java`, line 23  
```java
private final Map<String, Integer> tokenSessionMap = new ConcurrentHashMap<>();
```

**Observed behavior:** Tokens are stored in JVM memory. All tokens are lost on JVM restart. Tokens are never expired automatically.

**Impact:** Not a security defect for MVP/development. However:
- In a multi-pod deployment, tokens registered on Pod A are invisible to Pod B.
- After restart, all authenticated clients must re-login.
- There is no token expiration, so a compromised token is valid forever unless explicitly revoked.

**Classification:** P2 — not a correctness issue for MVP, but a known architectural constraint.

**Schema change needed:** No. For production, replace with database-backed sessions or JWT with signature validation.

---

### Finding Detail: P2 — SSRF Risk Surface in Real Sender

**File:** `RegisterPushSubscriptionRequest.java`, `PushSubscriptionService.java`

**Observed behavior:** The `endpoint` field accepts any non-blank string, including `http://localhost/admin`, `file:///etc/passwd`, or `https://internal-service/`.

**Current risk:** Zero — `DefaultPushSender` does not make network calls.

**Future risk (Slice 4E.3):** When a real HTTP client replaces `DefaultPushSender`, arbitrary endpoint URLs could be used to probe internal network resources (SSRF).

**Recommended action before Slice 4E.3:** Validate that `endpoint` is an `https://` URL with an allowlisted push service domain, or at minimum enforce URL scheme and structure. No schema change needed.

---

## D. Database & Concurrency Assessment

### Claiming Correctness

**Query (`findEligibleNotificationIdsForDelivery`):**
```sql
SELECT id FROM notifications
WHERE status = 'PENDING'
  AND (next_attempt_at IS NULL OR next_attempt_at <= (clock_timestamp() AT TIME ZONE 'UTC'))
  AND (processing_lease_until IS NULL OR processing_lease_until < (clock_timestamp() AT TIME ZONE 'UTC'))
ORDER BY next_attempt_at ASC NULLS FIRST, id ASC
LIMIT :limit
FOR UPDATE SKIP LOCKED
```

**Assessment:** Correct. `FOR UPDATE SKIP LOCKED` is the right primitive. Rows already locked by another transaction are skipped, not blocked. This prevents thundering-herd and serialization failures under concurrent workers. The filter on `processing_lease_until < clock_timestamp()` ensures crashed-worker rows are recoverable after lease expiration.

**Potential race:** Two workers calling this query concurrently with the same `LIMIT` could theoretically both see the same row in a window between the `SELECT` and lock acquisition. `FOR UPDATE SKIP LOCKED` eliminates this — PostgreSQL's `FOR UPDATE` is applied atomically within the same statement. **Confirmed correct.**

### Lease Fencing

**Acknowledgment guard:**
```sql
WHERE id = :id
  AND processing_lease_until = :claimedLeaseUntil
  AND processing_lease_until >= (clock_timestamp() AT TIME ZONE 'UTC')
```

**Assessment:** Correct. This is a double-guard: exact timestamp match (from the claimed record) AND the timestamp must still be in the future. If Worker A's lease expires and Worker B reclaims and writes a new `processing_lease_until`, Worker A's `claimedLeaseUntil` will not match Worker B's value. Worker A's `UPDATE` will return 0 rows and not commit. **Confirmed correct.**

**Edge case:** Worker A claims with `lease_until = T`. Worker A's clock reads `T-1s` (still valid). Worker A calls `recordDeliverySuccess`. The guard `processing_lease_until >= clock_timestamp()` uses database time (`clock_timestamp()`), not JVM time. **No clock skew vulnerability.** ✅

### Retry and Failure Semantics

| Scenario | Behavior | Correct? |
|---|---|---|
| 0 subscriptions | Mark SENT with `no-active-subscriptions` | ✅ Acceptable |
| All 410/404 | Prune, mark SENT with `pruned-dead-endpoints` | ✅ Acceptable |
| Transient failure, attempt < max | PENDING, `next_attempt_at` scheduled | ✅ |
| Transient failure, attempt = max | FAILED, `next_attempt_at = NULL` | ✅ |
| At least 1 success + some 503 | SENT — 503 device not retried | ⚠️ Acceptable for MVP |
| Worker crash before send | Lease expires, next worker claims, attempt_count++ | ⚠️ See P1 above |
| Worker crash after successful network send | Lease expires, next worker re-sends | ⚠️ **Duplicate delivery possible** (inherent in at-least-once) |

**Delivery guarantee:** **At-least-once** (in simulation). With real push, the crash-after-successful-send scenario produces duplicate delivery. This is standard and acceptable for push notifications in an MVP.

### Multi-Device Limitations

The schema has one `notifications` row per alert, not per device. This means:
- `status = 'SENT'` does not distinguish "1 of 3 devices received" vs "3 of 3 devices received."
- `provider_message_id` stores only the **first** successful message ID, not all.
- Partial delivery information is lost.

**MVP acceptability:** Yes. Per-device delivery tracking requires a `notification_deliveries` join table or JSON column, which is out of scope for this slice. The tradeoff is explicitly documented in the implementation.

---

## E. Security Assessment

### Authentication

**Mechanism:** `AuthService.getUserIdByToken()` resolves Bearer tokens via an in-memory `ConcurrentHashMap`. Tokens are `"jwt_" + UUID.randomUUID()` — not actual JWTs. No signature, no expiration.

**Assessment for MVP:** Sufficient for local development and demo. Must not be used in production without upgrade to signed JWT or database session.

**Both controllers** (`PushSubscriptionController`, `NotificationController`) use the same `resolveAuthenticatedUserId` pattern, correctly rejecting missing or invalid tokens with 401.

### Authorization

**Subscription ownership:** `deleteSubscriptionById` and `deleteSubscriptionByEndpoint` both load the entity and compare `entity.getUserId().equals(userId)`, throwing `SecurityException` on mismatch. `GlobalExceptionHandler` maps `SecurityException` to 403. ✅

**Notification ownership (read):** `getNotificationById` loads by ID then checks `userId` in Java. This is safe but suboptimal — a row that doesn't exist returns 404 (correct), but a row owned by another user reveals existence before the 403. For financial data, prefer `findByIdAndUserId` which exists in the repository. Minor issue.

**Notification mark-as-read:** Correctly checks ownership before modifying. The SQL `markOneAsRead` also includes `user_id = :userId` and `read_at IS NULL` as guards, providing a second layer of defense. ✅

### Critical Security Issue: Subscription Ownership on Registration

See P0 finding above. This is the most significant security gap in the implementation.

### Endpoint Validation

`@NotBlank` on all three required fields (endpoint, p256dh, authKey). No format validation on endpoint URL. Acceptable for MVP, must be fixed before real network calls are made.

### Sensitive Data Handling

`PushSubscriptionDto` correctly **excludes** `p256dh` and `authKey` from the HTTP response. These encryption keys are stored in the database but are not exposed through the API. ✅

---

## F. Test Quality Assessment

### Tests Executed

Both test suites were executed against the live PostgreSQL container at the start of this session. Results confirmed:

| Suite | Tests | Failures | Errors | Exit |
|---|---|---|---|---|
| `PushSubscriptionHttpIntegrationTest` | 7 | 0 | 0 | 0 |
| `PushDeliveryIntegrationTest` | 9 | 0 | 0 | 0 |
| Full backend regression | 186 | 0 | 0 | 0 |

### Test Quality Analysis

**What the tests prove:**
- Persistence through real PostgreSQL 16.
- Schema validation (`hbm2ddl=validate`): all JPA entities match V1 schema.
- Authorization: 401 on missing token, 403 on cross-user operations.
- Delivery workflow: claim, process, success path, failure path.
- Concurrent workers: `test07` uses two separate `EntityManager` + `TransactionRunner` instances, each in their own JDBC connection. `FOR UPDATE SKIP LOCKED` is genuinely tested against PostgreSQL. ✅
- Crash recovery: lease expiration re-claim tested. ✅
- Backoff scheduling: `next_attempt_at` verified in DB. ✅
- Financial independence: budget and alert state verified intact after push failure. ✅
- `read_at` isolation: verified null after push delivery. ✅

**What the tests do NOT prove:**

| Missing Scenario | Risk |
|---|---|
| Cross-user endpoint registration takeover | P0 defect above is not covered by any test |
| Worker A claims, B reclaims while A's lease is still valid (race) | Not tested — relies on `FOR UPDATE SKIP LOCKED` correctness |
| Mixed transient + permanent failure across devices (1 of 2 subscriptions 410, other 503) | Not explicitly tested; would validate the conditional pruned-then-retry path |
| `attempt_count = 4` with real transient failure → `FAILED` after one more claim | Tested via pre-seeded `attempt_count = 4` ✅ |
| Duplicate endpoint registration by a different user (the P0 scenario) | Not tested |
| Token revocation + subsequent request rejection | Not tested |
| `processSingleNotification` returning `false` causes scheduler loop to continue | Not tested (but scheduler has no special behavior on `false`) |
| Actual VAPID construction or any real HTTP push | Cannot be tested — sender is a simulation |

**Test implementation quality:** High. Use of real PostgreSQL, clean per-test data deletion, real `EntityManager` per test, proper `CountDownLatch`-based concurrent test. Tests are integration tests, not unit tests with mocks — this is the right approach for database-correctness verification.

---

## G. Minimal Remediation Plan

### Must Fix Before Approval (Conditions for APPROVE WITH CONDITIONS)

**Condition 1 (P0 — Cross-user endpoint reassignment):**
In `PushSubscriptionService.registerSubscription`, add a check:

```java
if (existingOpt.isPresent()) {
    entity = existingOpt.get();
    if (!entity.getUserId().equals(userId)) {
        // Policy choice: reject or accept device handoff
        // For MVP: reject to prevent silent misdirection
        throw new SecurityException("Endpoint already registered to a different user account");
    }
    // ... update keys for same user ...
}
```

Add a test for cross-user endpoint registration attempt (expect 403).

> [!IMPORTANT]
> If the deliberate policy is "last writer wins" (device handoff), this must be **documented** as an explicit decision with a comment in source code and in the architecture decision record.

**Condition 2 (P1 — Document delivery simulation clearly):**
Slice 4E.2 must be formally accepted with the declaration: *"External push delivery is simulated. The DefaultPushSender does not make network calls and does not use VAPID. Real browser push activation is deferred to Slice 4E.3."*

No code change required — only acceptance acknowledgment.

---

### Can Defer to Slice 4E.3

| Issue | Recommendation |
|---|---|
| P1 — `attempt_count` burned on crash | Document as accepted trade-off. No change required for MVP. |
| P2 — SSRF on endpoint field | Add URL format validation before wiring real HTTP push sender in 4E.3. |
| P2 — In-memory token store | Replace with signed JWT or DB sessions before production deployment. |
| P2 — `getNotificationById` existence leak | Use `findByIdAndUserId` instead of `findById + Java check`. Minimal fix. |
| P2 — Partial multi-device failure not retried | Acceptable for MVP; document per-device tracking as future enhancement. |

---

### Optional Improvements

| Issue | Recommendation |
|---|---|
| P3 — Duplicate datasource URL in `application.properties` | Remove line 4 (H2 file URL), keep line 6 (H2 mem). Line 4 is dead configuration shadowed by line 6. |
| P3 — `PushSubscriptionDto` exposes `endpoint` to the client | Consider whether returning the full endpoint URL in list responses is appropriate — it leaks push service URLs. For MVP, acceptable. |
| P3 — `provider_message_id` truncation risk | Column is `VARCHAR(255)`. Real push services may return longer IDs. Consider TEXT. No schema concern for now. |

---

## H. Final Recommendation

### 1. Is Slice 4E.2 actually complete?

**Partially.** The persistence infrastructure, delivery worker, subscription REST API, and test suite are complete and correct. External browser push delivery is explicitly simulated and not real. This is the stated scope of Slice 4E.2 — but the word "delivery" in the milestone title should be understood as "delivery pipeline infrastructure", not "devices receive notifications."

### 2. Is the implementation safe enough for the current MVP?

**Yes, with Condition 1 addressed** (cross-user endpoint reassignment must be intentional or blocked). The rest of the implementation is sound for MVP use with simulated push.

### 3. What must be corrected before Slice 4E.3?

- **Fix or explicitly accept** the cross-user endpoint reassignment behavior (P0).
- **Add a cross-user upsert test** to the test suite.
- **Add SSRF mitigation** (URL scheme validation on endpoint field) before wiring real HTTP push.
- **Document the delivery simulation** clearly in milestone acceptance.

### 4. Can the existing schema be preserved?

**Yes, completely.** No schema changes are required for any of the findings above. V1__initial_schema.sql is sufficient for the full Slice 4E.2 scope and for the upcoming Slice 4E.3 real delivery integration.

### 5. Is genuine browser Web Push currently functional?

**No.** `DefaultPushSender` is a simulation. It makes no network calls, uses no VAPID credentials, performs no payload encryption, and cannot deliver to any real browser. The PushSender interface is correctly designed to be replaced with a real implementation in Slice 4E.3.

---

## Appendix: Files Inspected

| File | Lines | Purpose |
|---|---|---|
| `DefaultPushSender.java` | 61 | Push transport simulation |
| `PushDeliveryWorkerService.java` | 231 | Core delivery logic |
| `PushSender.java` | 16 | Transport SPI interface |
| `PushDeliveryResult.java` | 51 | Result model |
| `ClaimedNotification.java` | 11 | Claim record |
| `WebPushProperties.java` | 123 | Configuration |
| `PushDeliveryScheduler.java` | 36 | Background scheduler |
| `PushSubscriptionController.java` | 81 | REST API |
| `PushSubscriptionService.java` | 124 | Business logic |
| `PushSubscriptionRepository.java` | 25 | Data access |
| `NotificationRepository.java` | 125 | Delivery queries |
| `NotificationController.java` | 105 | Notification REST API |
| `NotificationService.java` | 109 | Notification business logic |
| `NotificationDto.java` | 241 | DTO |
| `PushSubscriptionDto.java` | 80 | DTO |
| `RegisterPushSubscriptionRequest.java` | 59 | Request DTO |
| `AuthService.java` | 120 | Authentication |
| `V1__initial_schema.sql` | 324 | Database schema |
| `application.properties` | 45 | Default config (H2) |
| `application-postgres.properties` | 51 | PostgreSQL config |
| `PushDeliveryIntegrationTest.java` | 492 | Integration tests |
| `PushSubscriptionHttpIntegrationTest.java` | 343 | HTTP integration tests |
