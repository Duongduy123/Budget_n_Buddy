# GB-04 — Independent Delta Review

Reviewed 2026-11-30 (Asia/Saigon). **Verdict: PASS for the GB-04 scope; recommend human acceptance.** No mandatory GB-04 blocker or new financial-integrity regression was found. This is not public activation or authorization to execute GB-05/06. No commit or push performed.

## 1. Reviewed candidate and boundaries

- Branch `feat/ai-interface`; HEAD/accepted GB-03 baseline `95ff82f087c846bdf4f73afa96aac09fae7c1347`; index empty.
- Production delta: `GroupAlertEvaluationService`, `FinancialMutationGuard`, `TransactionRepository`, `GroupBudgetService`, and the archive Javadoc in `TripService`. Tests: changed `GroupBudgetAlertIntegrationTest`, new `GroupAlertLifecyclePostgresTest` (including its untracked contents).
- Supporting documentation changes: frontend/backend contract, handoff, implementation plan, implementation report and portable evidence. The pre-existing GB-03R decision remains outside the implementation delta.
- V1–V18 have no diff against HEAD; no new migration. Personal forecast, payment/offset implementation, worker/lease implementation and frontend source are unchanged.
- Pre-existing `SecurityConfig.java` SHA256 remains `9d8d49ed46dcf33d92fb047c86e1ff30368f150f887478793ecfb297a7b0b177`. It is included in the tested snapshot but is not a GB-04 change or endorsement of that unrelated edit.
- `GroupFinancialCapability` still defaults to false. The new integration suite enables it only through test properties. No public activation was performed.
- Reviewed against Implementation Plan §7, Technical Design §§6.3/8 and AT-10/11/aggregate AT-12. Retaining `transactions.trip_id` is the approved GB-03R decision, not a defect to remediate here.

## 2. Evidence integrity

Independently recomputed `backend/target/gb04-source-hashes.json`: **272 files**, SHA256 `27ee1b38d5fb7954ddaeb2beff2ef7ad196122f1a2823d4f63271ad1dc4a8352`. Every listed file matches both current `backend/src` and `backend/target/gb04-tested-src`; zero mismatches.

Parsed all 16 final XML reports: **86 tests, 0 failures, 0 errors, 0 skips**. `gb04-final.log` records BUILD SUCCESS, finished `2026-11-30T15:56:44Z` (22:56:44 local). Recomputed all original XML and compact XML hashes against `docs/group-budget/evidence/GB-04/evidence-metadata.json`: all match. These are retained implementation executions, not newly executed reviewer tests.

Separately recovered the original legacy container's `/work/src` and `/work/target/surefire-reports` into `backend/target/gb04-legacy-preserved-{src,reports}`. Its source also matches all 272 manifest entries. Its XML proves **GroupBudgetAlertIntegrationTest 17/17 pass**, independently of the 86-test total. That invocation also ran three Flyway tests with one failure, so the overall legacy invocation was not green; `gb04-legacy-group-alert.log` correctly reports 20 tests/1 failure and BUILD FAILURE.

The earlier `gb04-legacy-alert.log` reports Forecast 16/16, Worker 15/15 and EvaluationEngine 24/24, plus the disclosed failures. The earlier full XML collection was overwritten inside the legacy container by the later invocation. These personal-suite results are retained log evidence, not a newly independently reproduced or fully source-attested XML run. Their source and personal production code are unchanged by this delta. This limitation does not invalidate the separate source-matched 17/17 or 86/86 evidence.

## 3. Acceptance matrix

Method names below belong to `GroupAlertLifecyclePostgresTest` unless explicitly qualified. PASS describes the bounded assertion, not exhaustive interleavings or scale proof.

| Requirement | Implementation and assertion evidence | Result |
|---|---|---|
| Canonical lifetime/live spending | `TransactionRepository.sumAmountByGroupBudgetId*`; entity soft-delete restriction. `standaloneLifetimeTrackingOnlyCategoryEqualityRecoveryAndDedup`: expenses in multiple months, 70,000 then 90,000, deletion restores 70,000. | PASS |
| Null total/category independence, equality and recovery | Same test: null total creates no total alert; category at 50,000 alerts; repeated evaluation deduplicates; total equality stays in same episode; null total recovers; removed category recovers silently; new breach creates next episode. | PASS |
| Payments/offsets excluded | `paymentsAndOffsetsDoNotChangeGroupSpendingOrCreateAlerts`: actual payment and accepted offset, spending remains 140,000 and no budget breach notification appears. | PASS |
| Event totals/name compatibility | `eventAlertKeepsTripNameAndEventEnqueueCompatibility`: both aggregates 20,000; title contains Trip name; expense and limit update each increment queue version once. | PASS |
| Standalone title | Lifetime test asserts configured group name in total-alert title. Existing category-title semantics unchanged. | PASS |
| Enqueue and rollback | `standaloneChangesEnqueueExactlyOnceAndRollbackLeavesNoJob`: budget/category add/remove/member add/remove, move increments both groups, delete increments destination, personal expense adds no group job, failed transaction leaves neither expense nor job. Rejoin/leave use the inspected same enqueue branches. | PASS; separate rejoin/leave runtime schedules not added |
| Archive wins | `archiveWinsLockThenQueuedEvaluationCreatesNoBreach`: archive held uncommitted, evaluator blocked, PostgreSQL Lock wait observed, after commit evaluator returns not found and zero notifications. | PASS |
| Evaluation wins | `evaluationWinsLockThenArchiveWaitsAndKeepsEarlierNotification`: evaluator held uncommitted, archive blocked, PostgreSQL Lock wait observed; after both finish one previous notification and archived timestamp remain. | PASS |
| Queued archived work/history | `archivedQueuedJobIsAcknowledgedNoOpAndHistoryRemains`: real worker acknowledges requested version; notification count remains one and history repository still returns it. | PASS |
| Expiry/reclaim/fencing | `lostLeaseWorkerRollsBackAndReclaimedWorkerNotifiesExactlyOnce` plus `expiredLeaseBeforeFirstEvaluationLeavesNoStatesOrNotifications`: distinct reclaimed lease; fresh succeeds, stale fails, one notification/state; expired first attempt leaves neither. | PASS |
| Member recipients and episodes | Legacy tests 04/05/06/17 retain assertions for idempotency, active members, departed-member exclusion and notifying newly added member. Full suite 17/17 source-matched. | PASS |
| Existing financial invariants | Retained final suites include 28 MemberPayment tests, GB-02 scope/remediation and GB-03 settlement/migration/rollback/summary suites; writer guard still uses `lockRows=true`. | PASS, reuse of unaffected acceptance |
| Scope/immutability/public gate | Unchanged migrations, SecurityConfig hash preserved, capability default false, no frontend source modification. | PASS |

The two new race tests use actual Spring-injected services and a real PostgreSQL wait, not mocked guards. Their wait helper checks any lock wait in the dedicated database plus an unfinished competing future; it does not bind the wait to a specific backend PID. With the isolated serial suite and disabled schedulers this is useful deterministic evidence, but not a general-purpose proof against unrelated concurrent test traffic. Archive races exercise the evaluator transaction; the separate archived-job and lease tests cover worker composition.

## 4. Guard wiring, locking and transaction assessment

`FinancialMutationGuard.forAlertEvaluation` calls the same discovery/locking routine as writers with only the final transaction/proposal/split row-lock phase disabled. It still requires an active database transaction, locks sorted users → groups → Events, rediscovers the participant sets, and aborts if they changed. Existing methods delegate with `lockRows=true`, preserving their previous behavior.

Skipping those final row locks is sound for the inspected service paths because financial writes/archive acquire the common group lock before changing the protected state. The system evaluator intentionally has no actor-role check: it locks closed/historical participants as well, then loads the group through its archive filter. Archived or missing group means no-op, not authorization to evaluate archived resources. Current production uses READ_COMMITTED evaluation after locking. No new raw-write production path bypassing the group guard was found in this delta.

Production wiring is currently present: normal application component scanning includes the unconditional `@Service FinancialMutationGuard`; the new full-context race tests exercise its injection. There is no `new GroupAlertEvaluationService` construction in application source. `GroupBudgetService` also requires the guard in its constructor. Consequently, this review did **not** reproduce or identify a current normal-production path silently running without the guard.

**Nonblocking hardening (P2):** `GroupAlertEvaluationService.java:62–68,103–106` nevertheless makes this mandatory safety dependency optional and skips it when null. A restricted/custom context or manual consumer can evaluate without archive serialization. The smallest hardening is required setter injection (keeps legacy constructor source compatibility); a stronger follow-up is a required constructor dependency plus explicit harness wiring. Similarly, the newly added optional `GroupBudgetService.alertJobs` silently omits enqueue in a context lacking that bean. Make it required rather than relying on null fallback. These are concrete fail-open API/design weaknesses, but not evidence that the inspected production application or full-context tests bypass the beans. Do not redesign the lock architecture for this cleanup. A missing-bean context should fail startup, while ordinary full-context and archive-race tests should remain green.

Lock-order inspection found no new job-row/financial-lock inversion: claim locks job rows in a separate `REQUIRES_NEW` transaction and finishes before evaluation; evaluation takes user/group/Event locks before alert state/notification writes and fenced job acknowledgement; financial mutations likewise take financial locks before enqueue's job upsert. Failure recording occurs after the evaluation transaction rolls back. Claim/failure transactions do not subsequently acquire the financial guard. The old legacy enqueue-during-processing test remains a staged versioning test, not proof of every concurrent lock schedule.

Fenced acknowledgement checks both the original lease timestamp and DB-clock expiry in the same transaction as side effects. Failure to acknowledge throws, rolling back evaluator changes. This satisfies the applicable worker-fencing requirement in [AGENTS.md §1](../../AGENTS.md) and Technical Design §6.3. No lease check was weakened by the delta.

## 5. Legacy test modification review

The complete `GroupBudgetAlertIntegrationTest` diff adds the split entity to Hibernate mapping, wires the real allocation service, scope normalizer and canonical transaction service, and supplies canonical group IDs alongside Trip IDs in old fixtures. No assertions were deleted, loosened or replaced by permissive mocks. The allocation and normalization collaborators are real implementations.

Its manually constructed evaluator does not receive the new guard. Thus 17/17 establishes the legacy functional/episode/enqueue behavior, **not** the new production locking guarantee. The new SpringBootTest suite supplies that guarantee. This distinction is also why preserving manual harness compatibility does not justify making the production dependency optional indefinitely.

## 6. Independent baseline comparison of disclosed failures

Four failing methods were newly executed, once against the accepted GB-03 archive and once against the current candidate. No production or development database was used. Baseline source was extracted non-mutating with `git archive HEAD backend` (HEAD verified above) into `backend/target/gb04-review/baseline`; no checkout/reset/staging operation. Candidate container's copied source was retrieved and verified against all 272 manifest entries: zero mismatches.

| Method | Accepted GB-03 | GB-04 candidate | Classification |
|---|---|---|---|
| `FlywayMigrationIntegrationTest.testFlywayMigrateAndValidateOnIsolatedTestDb` | expected 4 migrations, actual 18 | same assertion and counts | Confirmed pre-existing stale assertion |
| `AlertAndNotificationPersistenceIntegrationTest.testValidAlertScopeCombinations` | fixture inserts null group `name`, NOT NULL violation | same fixture failure | Confirmed pre-existing fixture defect |
| `AlertAndNotificationPersistenceIntegrationTest.testReferentialDeletionBehavior` | same missing-name failure before deletion assertions | same | Confirmed pre-existing fixture defect; later deletion assertions still unverified |
| `AlertEvaluationJobEnqueueIntegrationTest.testProductionConstructorEnforcesNonNullEnqueueService` | expected NPE, nothing thrown at first assertion | same | Confirmed pre-existing constructor/test-contract mismatch |

Each run: **4 tests, 2 failures, 2 errors, 0 skips**, exit 1. These are intentional diagnostic executions, not passing acceptance totals. Baseline finished `16:14:39Z`, current `16:15:01Z` (23:14:39/23:15:01 local). XML, full logs and parsed comparison remain in `backend/target/gb04-review/{baseline-reports,current-reports,baseline.log,current.log,comparison.json}`. Original implementation evidence was preserved.

The constructor failure is not caused by GroupBudgetService or the new alert guard. The first assertion calls the unchanged five-argument TransactionService overload, which delegates without a non-null enqueue check. Its write helper rejects a null enqueue service when used. The annotated production constructor is a different overload. The failure prevents the subsequent BudgetService assertion from executing; do not claim that assertion was independently verified. Fixing this older contract mismatch is outside this review and is not a GB-04 regression.

### Reproduction commands/environment

Docker access first failed inside the default sandbox (`permission denied ... npipe:////./pipe/docker_engine`); the authorized escalated commands succeeded. No host Maven was installed.

Created a disposable PostgreSQL 16 container with **no published ports**, isolated default database `budgetbuddy_testdb`, using the legacy fixtures' local test-only credentials. Maven image: `bb-gb01-maven-cache-v2`, offline Maven 3.9.6/Java 17. The Maven containers shared only this disposable database container's network namespace, so the hard-coded `localhost:5432` could not reach the development instance.

```powershell
docker run -d --name bb-gb04-review-postgres -e POSTGRES_USER=budgetbuddy -e POSTGRES_PASSWORD=budgetbuddy_secret -e POSTGRES_DB=budgetbuddy_testdb postgres:16-alpine
```

For baseline and current respectively, read-only bind mount `/src` was the extracted `backend/target/gb04-review/baseline/backend` and current `backend`. Container names were `bb-gb04-review-baseline` / `bb-gb04-review-current`; both used `--network container:bb-gb04-review-postgres -w /work bb-gb01-maven-cache-v2`. Exact command inside each container:

```sh
cp /src/pom.xml . && cp -r /src/src . && mvn -B -o -Dtest=FlywayMigrationIntegrationTest#testFlywayMigrateAndValidateOnIsolatedTestDb,AlertAndNotificationPersistenceIntegrationTest#testValidAlertScopeCombinations+testReferentialDeletionBehavior,AlertEvaluationJobEnqueueIntegrationTest#testProductionConstructorEnforcesNonNullEnqueueService test > /work/review.log 2>&1
```

Runs were sequential; the Flyway test cleans/recreates only the allowlisted disposable database. Collected logs/XML with `docker cp`; stopped `bb-gb04-review-postgres` afterwards. Test containers remain exited for evidence. Did not rerun the full 86-test or legacy suites.

## 7. Remaining limitations and gate

- No confirmed mandatory blocker. No remediation contract requiring a new architecture or migration.
- Optional injection hardening above is recommended technical debt; current production bean availability and real-context lock behavior are established.
- The implementation report's section 7 originally called failures pre-existing without baseline execution. This review now supplies that missing comparison; the failures themselves remain unfixed.
- Production-scale lock/aggregate cost, broader contention schedules and mirror/dependency checks remain GB-05. No claim of throughput/SLA, exhaustive concurrency proof, new Event forecast, browser/push-delivery verification, or public standalone readiness.
- Review changed documentation only. Application source, permanent tests, migrations, frontend and SecurityConfig were not modified.

**Final: PASS. Recommend human acceptance of GB-04 and a separately authorized clean Git checkpoint excluding SecurityConfig, generated evidence and unrelated changes. Stop at the human approval gate; no GB-05/06 execution or activation.**
