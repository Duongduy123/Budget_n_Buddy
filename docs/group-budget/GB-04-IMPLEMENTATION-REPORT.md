# GB-04 implementation report — canonical GroupBudget evaluation and alert lifecycle

Prepared 2026-11-30, Asia/Saigon, by the backend implementer. **Recommendation: PASS candidate for independent GB-04 review.** This is not acceptance. Nothing is committed or pushed; public standalone finance remains OFF; no GB-05/GB-06 work was done.

## 1. Baseline and decisions

- Branch `feat/ai-interface`; accepted GB-03 checkpoint `95ff82f087c846bdf4f73afa96aac09fae7c1347` (parent `90af7f12`) exists. V18 is the latest migration; **no migration was added** (no index/constraint need was demonstrated).
- Working tree before GB-04: only the unrelated `SecurityConfig.java` modification and the uncommitted `GB-03R-ARCHITECTURE-REVIEW.md`. SecurityConfig SHA256 unchanged: `9d8d49ed46dcf33d92fb047c86e1ff30368f150f887478793ecfb297a7b0b177`.
- **GB-03R decision (approved on GB-04 execution):** retain `transactions.trip_id`; GroupBudget is canonical; new logic uses `group_budget_id`; no linking of an existing standalone group to a new Event; no removal migration; mirror consistency query, `pg_depend` inspection and scale measurements deferred to GB-05. Recorded in the GB-03R review, the handoff and the Implementation Plan.

## 2. Changed scope

| File | Change |
|---|---|
| `alert/GroupAlertEvaluationService.java` | Spending now aggregated by canonical `group_budget_id` (was resolved through the Trip, so standalone groups always counted 0). Notification name: Trip name for Event groups, group name for standalone (was a fixed fallback). Before reading state, the evaluation takes the financial lock (below). Optional `FinancialMutationGuard` is setter-injected so the legacy hand-wired harness still compiles. |
| `payment/FinancialMutationGuard.java` | New `forAlertEvaluation(group)`: system operation, no actor, same users -> groups -> Events order and rediscovery check as writers, but no row locks on expenses/proposals/splits. Existing methods unchanged (`lockCanonicalScope` gained an internal `lockRows` flag, default true). |
| `transaction/TransactionRepository.java` | Added `sumAmountByGroupBudgetId` and `sumAmountByGroupBudgetIdGroupedByCategory`. Trip-named queries kept for compatibility. |
| `event/GroupBudgetService.java` | Standalone branches now enqueue an alert job in the same transaction on: total-limit change, category limit set, category limit removal, member add/rejoin, member leave/removal. Event-linked branches already enqueued through `TripService`. |
| `event/TripService.java` | Corrected the outdated `ON DELETE SET NULL` Javadoc on `deleteTrip`: it archives (no rows deleted); the V1 FK action applies only to unsupported raw SQL hard deletes. |
| Tests | New `alert/GroupAlertLifecyclePostgresTest` (9 tests). Legacy `GroupBudgetAlertIntegrationTest`: fixture maintenance only (see section 6). |

Not touched: personal budget/forecast code, worker/lease services, FCM transport, credentials, device pruning, migrations, frontend, SecurityConfig.

## 3. Evaluation semantics (as implemented)

- Spending = lifetime sum of live expenses with the group's `group_budget_id`, all dates; deleted expenses are excluded by the entity soft-delete restriction. Payments, offsets and archive are not transactions and never change it.
- `total_limit` null = tracking-only: no total alert, existing total breach state recovers silently. Positive limit: breach when spent >= limit (equality breaches, existing behavior). No zero, monthly reset or standalone forecast.
- Category limits are positive and independent; tracking-only groups can still raise category alerts; removed limits recover obsolete states silently.
- Scope keys `group:{id}` and `group:{id}:cat:{categoryId}`, episode states, per-active-member recipients and dedup are unchanged. Notification type/channel/status unchanged; no second delivery path.
- Event totals are identical to the former Trip-resolved query because Trip and group are one-to-one (test asserts `sumAmountByTripId == sumAmountByGroupBudgetId` for an Event).

## 4. Worker and archive lifecycle

- **Serialization:** every evaluation first locks participant users (ascending), then the group, then its Event (the writers' and archive's existing order). Test evidence uses real PostgreSQL lock waits: if archive holds the locks the evaluation waits, then finds the group archived and acknowledges a no-op (no notification); if evaluation holds the locks, archive waits, the earlier breach notification is retained and the archive completes.
- **Archived queued jobs:** archived groups are invisible to the evaluator (`not found` no-op result); the worker acknowledges the job; `processed_version` equals `requested_version`; prior notifications stay readable through the existing notification repository.
- **Fencing:** unchanged lease code. Test: a claimed job's lease is expired, a second worker re-claims and notifies once; the stale worker then fails to acknowledge, its evaluation rolls back, and there is still exactly one notification and one state row. A worker whose lease expired before its first evaluation leaves no state or notification.
- **Atomicity:** a financial mutation that rolls back leaves no job row and no expense. Enqueue remains `MANDATORY` in the caller's transaction and coalesces by upsert. Retry: failure recording/backoff untouched (legacy suite test 11 passes); repeated evaluation is idempotent.
- **Locking cost:** evaluation now locks all participant user rows of the group while it runs. This follows the approved ordering (no new global lock) but is unmeasured under load (GB-05). If participants change between discovery and lock, the guard raises the existing "participants changed; retry" error and the worker's normal retry/backoff applies.

## 5. Compatibility

Event: alert title keeps the Trip name; Event limit change and expense create enqueue exactly one job each (asserted). Personal: personal expenses create no group job (asserted); personal alert/forecast/worker suites pass unchanged. Account closure, payments, offsets and allocation use the unchanged guard methods; the full GB-03 regression suite passes with the new guard code.

## 6. Tests and evidence

Environment: Docker image `bb-gb01-maven-cache-v2` (Java 17, Maven 3.9.6), dedicated PostgreSQL 16 container `bb-gb04-postgres` (no host ports; the earlier GB-03 containers no longer existed, so a fresh one was created), isolated databases only, AI/push simulated, schedulers off. No development or production database used.

| Run | Result |
|---|---|
| Focused `GroupAlertLifecyclePostgresTest` | 9/9 pass |
| Negative control (container copy with the old evaluator logic: Trip aggregation, no lock, no standalone enqueue) | **6 of 9 fail** (equality/standalone aggregation, enqueue hooks, archived no-op, both lock-wait races, lease reclaim notification); the 3 that still pass assert preserved behavior (payment/offset exclusion, Event compatibility, expired lease before evaluation). Log: `backend/target/gb04-negative-control.log` |
| **Final affected regression** (16 suites: 15 GB-03 final suites + new test) | **86 tests, 0 failures, 0 errors, 0 skips**, BUILD SUCCESS |
| Legacy `GroupBudgetAlertIntegrationTest` (hand-wired Hibernate harness) | 17/17 pass after fixture maintenance |
| Legacy personal suites: `ForecastAlertIntegrationTest` 16, `AlertEvaluationWorkerIntegrationTest` 15, `AlertEvaluationEngineIntegrationTest` 24 | all pass |

New test coverage (all real PostgreSQL): lifetime aggregation across months, tracking-only, category equality breach, dedup, total limit set/equal/removed, deletion recovery, obsolete category recovery; payment and bilateral offset exclusion; enqueue-per-change including move of an expense between groups (both groups) and rollback atomicity; Event title/compatibility; archived queued job; archive/evaluation lock races in both orders; lease reclaim and stale-worker fencing.

Evidence: `backend/target/gb04-final.log`, `gb04-final-reports/`, `gb04-tested-src/`, `gb04-source-hashes.json` (272 files; SHA256 `27ee1b38d5fb7954ddaeb2beff2ef7ad196122f1a2823d4f63271ad1dc4a8352`; zero mismatches between `backend/src` and the tested copy; delta against the GB-03 manifest is exactly the 5 changed main files plus the 2 test files). Compact committed-safe copy (manifest, compacted XML, metadata): `docs/group-budget/evidence/GB-04/`. Other logs: `gb04-focused.log`, `gb04-legacy-alert.log`, `gb04-legacy-group-alert.log` (all under `backend/target/`, git-ignored, local only).

Legacy harness maintenance (disclosed, test code only): `GroupBudgetAlertIntegrationTest` fixtures predated V17/GB-03 and failed with `ck_transaction_trip_group_present` and "allocation service required". I set the group id next to the Trip id in its transaction fixtures and wired the allocation writer, canonical transaction service and scope normalizer by reflection in `setUp`. No assertion was weakened or removed.

## 7. Known pre-existing failures (not GB-04, not fixed)

Run in the same isolated environment and unrelated to the changed files: `FlywayMigrationIntegrationTest` expects 4 migrations (now 18); `AlertAndNotificationPersistenceIntegrationTest` 2 fixtures insert `group_budgets` without the V16 `name` (18/20 pass); `AlertEvaluationJobEnqueueIntegrationTest.testProductionConstructorEnforcesNonNullEnqueueService` (18/19 pass). I did not run these against the pre-GB-04 tree, so "pre-existing" rests on the failure messages, which arise in fixtures before any changed code runs.

## 8. Remaining limitations

- Evaluation-lock cost, lock-wait behavior under contention and aggregation query cost at production size are unmeasured (GB-05); a covering index was not added because no need was demonstrated.
- Retry/backoff and failure paths rely on the existing worker tests; no new fault-injection test was written beyond lease expiry/reclaim and transaction rollback.
- Standalone alerts are reachable only with the test-only capability; no end-to-end HTTP alert test and no push-delivery test were added (delivery pipeline untouched, simulated).
- Member add/remove enqueue is asserted for standalone groups only; the Event add/remove hooks are unchanged and covered by the legacy suite (test 17).
- Owner-transfer and rename do not change alert recipients or amounts and do not enqueue (by design).
- Evidence directories under `backend/target/` are machine-local; the compact copy under `docs/` is the portable part.

## 9. Gate

PASS candidate. **Stop for independent GB-04 review.** No commit, push, GB-05, GB-06 or public activation was performed; working tree contains the uncommitted GB-04 changes plus the pre-existing SecurityConfig change.
