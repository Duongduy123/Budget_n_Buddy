# Architecture Decision Record: Atomic Lease Ownership & Fenced Evaluation Commit (Slice 4D)

**Date**: 2026-11-13  
**Status**: APPROVED & IMPLEMENTED  
**Scope**: Backend Background Worker (`AlertEvaluationWorkerService`, `AlertJobLeaseService`, PostgreSQL 16 `alert_evaluation_jobs`)  

---

## 1. Business Context & Problem Statement

In distributed or concurrent worker environments, an evaluation worker claims an `alert_evaluation_jobs` record by acquiring a time-bounded lease (`locked_until`). 

If Worker A experiences a prolonged delay (e.g. GC pause, thread scheduling delay, or network latency):
1. Worker A's lease expires (`clock_timestamp() > locked_until`).
2. Worker B reclaims the job and proceeds with evaluation.
3. If Worker A resumes and commits its previously calculated evaluation results, it could write **stale alert states** or create **phantom notifications** (for example, for an overspending breach that was already resolved or refunded by the user before Worker B's execution).

---

## 2. Business Decision & Invariants

1. **Strict Ownership Invariant**:
   A worker must not commit evaluation side effects (`budget_alert_states` updates, `notifications` creation) after losing its lease ownership.
2. **Atomic Database Coordination**:
   Lease ownership verification and evaluation side-effect persistence must be coordinated **atomically at the database level** within the same transaction.
3. **Fail-Closed Rollback for Stale Workers**:
   If Worker A's lease has expired or was superseded by Worker B, Worker A's evaluation transaction must **roll back completely**. Zero side effects may be committed.
4. **Replacement Worker Safety**:
   The replacement worker (Worker B) holding the active lease must be able to safely evaluate the job using the current financial state and commit without conflicts.
5. **No Schema Changes / No Heartbeats**:
   Enforced strictly using the authoritative Flyway V1 PostgreSQL schema without introducing heartbeats, lease renewal daemons, or new migrations.

---

## 3. Implementation Architecture

### A. Atomic Evaluation & Acknowledgment Transaction
In `AlertEvaluationWorkerService.processSingleJob`:
Previously, evaluation and acknowledgment ran in separate consecutive transactions. In the approved design, **evaluation and lease acknowledgment are unified into a single atomic database transaction**:

```java
// Evaluation and lease acknowledgment execute atomically within the SAME transaction boundary
evaluationRunner.runInTransaction(() -> {
    // 1. Compute alert evaluation and stage side effects (alert states, notifications)
    alertEvaluationService.evaluateUserMonth(job.userId(), job.budgetMonth());
    
    // 2. Atomically fence and acknowledge lease ownership in the database
    boolean acknowledged = leaseService.acknowledgeSuccessCurrentTx(
            job.id(),
            job.requestedVersion(),
            job.lockedUntil()
    );
    if (!acknowledged) {
        throw new IllegalStateException("Lease lost or expired for job " + job.id() + "; rolling back evaluation");
    }
    return null;
});
```

### B. PostgreSQL Row-Level Lease Fencing Query
In `AlertEvaluationJobRepository.acknowledgeSuccess`:
```sql
UPDATE alert_evaluation_jobs
SET processed_version = :evaluatedVersion,
    status = CASE
        WHEN requested_version > :evaluatedVersion THEN 'PENDING'
        ELSE 'COMPLETED'
    END,
    locked_until = NULL,
    available_at = CASE
        WHEN requested_version > :evaluatedVersion THEN (clock_timestamp() AT TIME ZONE 'UTC')
        ELSE NULL
    END,
    attempt_count = 0,
    last_error = NULL
WHERE id = :id
  AND locked_until = :claimedLockedUntil
  AND locked_until >= (clock_timestamp() AT TIME ZONE 'UTC')
```

### C. Execution Flow During Lease Expiration
1. **Worker A Claim**: Sets `locked_until = T0 + lease`.
2. **Worker A Pauses**: Lease expires at `T0 + lease`.
3. **Worker B Claim**: Worker B claims the expired candidate, updating `locked_until = T_now + lease`.
4. **Worker A Unpauses & Attempts Commit**:
   - Worker A calls `acknowledgeSuccessCurrentTx` with its stale `claimedLockedUntil`.
   - Because `locked_until` in PostgreSQL now belongs to Worker B, the `WHERE` condition matches **0 rows** (`rowsUpdated == 0`).
   - `acknowledgeSuccessCurrentTx` returns `false`.
   - `IllegalStateException` is thrown immediately.
   - Spring / PostgreSQL **rolls back the entire transaction**.
   - Zero rows in `budget_alert_states` or `notifications` are committed by Worker A.
5. **Worker B Execution**:
   - Worker B executes its evaluation against fresh financial data.
   - Worker B's `acknowledgeSuccessCurrentTx` matches 1 row and commits atomically.

---

## 4. Verification & Evidence

The behavior is verified in the automated integration test suite:

- **Test Method**: `AlertEvaluationWorkerIntegrationTest.test15_LostLeaseWorker_EvaluationRollsBackWithoutCommittingSideEffects`
- **Scenarios Verified**:
  1. Worker A claims job for over-budget month.
  2. Worker A's lease expires; Worker B supersedes the claim.
  3. Worker A attempts `processSingleJob` $\rightarrow$ returns `false`, logs rollback warning.
  4. Verified in database: `budget_alert_states` has **0 records**, `notifications` has **0 records**.
  5. Worker B executes `processSingleJob` $\rightarrow$ returns `true`.
  6. Verified in database: Exactly **1 alert state** and **1 notification** committed by Worker B. No duplicates or phantom notifications.
  7. Job status is `COMPLETED`, `processed_version = 1`, `attempt_count = 0`, `locked_until = null`.
- **Suite Results**:
  - `AlertEvaluationWorkerIntegrationTest`: **15/15 PASS**
  - Full Backend Regression Suite: **170/170 PASS**

