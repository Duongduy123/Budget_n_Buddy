# GB-03R — Transaction Trip mirror architecture review

> **DECISION RECORD (2026-11-30): RETAIN approved by the Product Owner upon authorizing GB-04.** Approved with it: GroupBudget stays canonical; new financial logic uses `group_budget_id` where Event identity is not needed; existing Event/Trip compatibility preserved; no linking of an existing standalone GroupBudget to a newly created Event (this settles open question 4); no mirror-removal migration. The mirror consistency query and the database dependency inspection (`pg_depend`) plus scale measurements are deferred to GB-05 (see Implementation Plan). The `TripService` comment hygiene item was done in GB-04. The review text below is the historical investigation.

Prepared 2026-11-30, Asia/Saigon. Read-only investigation at accepted GB-03 checkpoint `95ff82f` (parent `90af7f12`). No source, migration, test, frontend or SecurityConfig change; no commit/push; no database probe was run.

**Recommendation: RETAIN `transactions.trip_id` (Option A).** Removal is technically feasible and would be exact, but the simplification is small, it touches every accepted money path, and it makes deployment and rollback harder. Revisit only under the conditions in section 8.

**Evidence status:** dependency inventory is from source and migration text (grep plus reading the relevant methods). Query performance is **UNVERIFIED** (no measurement). The "no view depends on the column after V18" claim is read from V18 text, not from `pg_depend`.

## 1. Key structural fact

`trips.group_budget_id` is `NOT NULL UNIQUE` (V1 line 128), and the only Trip creation site (`TripService.createTrip`, line 153) creates the Trip together with its own GroupBudget. There is no "link a Trip to an existing group later" path. So for every group an Event is either present from creation or never exists, and **`transactions.trip_id` is a pure function of `transactions.group_budget_id`**: `trip_id = (SELECT id FROM trips WHERE group_budget_id = x.group_budget_id)`. V17's trigger `trg_transaction_event_mirror` already enforces that equality on insert/update. That makes removal exact for current and historical rows; the question is cost versus benefit, not correctness of derivation.

## 2. Dependency inventory

"Persisted" = needs the stored column as such. "Derivable" = can use the group join instead. Line numbers are approximate to the reviewed checkpoint.

### 2.1 Database

| Location | Dependency | Class |
|---|---|---|
| V1 `transactions.trip_id` FK `ON DELETE SET NULL`, `idx_transactions_trip_id` | Column, FK, index | Persisted (to be dropped) |
| V7 `idx_transactions_trip_paid_by (trip_id, paid_by_user_id)` | Index used by Event payer queries | Derivable; needs a replacement `(group_budget_id, paid_by_user_id)` index |
| V17 `ck_transaction_trip_group_present`, `fk_transaction_trip_group (trip_id, group_budget_id)`, `uq_trip_group_pair` on `trips` | Mirror consistency constraints | Dropped with the column (`uq_trip_group_pair` is also used by the split/proposal composite FKs, so it must stay) |
| V17 `check_transaction_event_mirror` + `trg_transaction_event_mirror` | Mirror trigger | Dropped with the column |
| V9/V14 `financial_data_review` (`trip_id IS NOT NULL`) | View | Superseded: V18 recreated the view without a `trip_id` reference (text check). Confirm with `pg_depend` before any drop |
| V11/V12 `event_debt_balances` (`t.trip_id = s.trip_id`) | Old debt view | Superseded: V18's `group_debt_balances` joins on `group_budget_id`; `event_debt_balances` is a projection through `trips` |
| V10 `member_payments`, V7/V18 splits `trip_id`, V18 proposals `trip_id` | Historical Trip provenance columns on **splits/proposals** | **Out of scope.** Stay as is (provenance preserved) |

### 2.2 Java

| Location | Use | Class |
|---|---|---|
| `TransactionEntity` lines 66-67, 190-195 (`@Column trip_id`) | Mapped field | Persisted → needs `@Formula`/transient lookup |
| `TransactionDto` lines 16-38, 57, 128-133 | `tripId` in JSON | **Contract**; must keep being served (see 2.5) |
| `TransactionScopeNormalizer` 12-41 (`Scope(groupId, tripId)`, `resolveIds`) | Accepts `tripId`/`groupBudgetId` inputs, derives the other | Derivable; input compatibility must stay |
| `TransactionService` 124-126, 156-157, 188-200, 215, 241-242, 249, 266, 308-322, 333-355 | Create/update/attach/detach branches keyed on `getTripId()`, membership validation, mutation guard choice, group-job enqueue, expected-source check | Derivable; ~20 branch sites in the most sensitive writer |
| `EventExpenseAllocationService` 31, 121 | Guard call and copying `transaction.getTripId()` into the new split's `trip_id` | Derivable (split keeps writing its own stored Trip) |
| `FinancialMutationGuard` 53, 107-123 | Account-closure discovery (`x.trip_id=t.id`), expense scope discovery, lock-set user discovery (`transactions WHERE trip_id IN`) | Derivable; lock discovery and ordering are the highest-risk rewrite |
| `TripService` 398 (`getExpenseSplits`), `getEventTransactions` ~339, attach/detach 533-538 | Event compatibility APIs compare `tx.getTripId()` | Derivable |
| `TransactionRepository` 44-59 | Already group-based (`groupBudgetId = (SELECT groupBudgetId FROM Trip WHERE id=:tripId)`) | Already derived — shows the pattern works |
| `GroupAlertEvaluationService` 114-121 | Calls the repository methods above | Already derived; no persisted use |
| `DebtQueryService`, `DebtOffsetService` | Use split/proposal/view `trip_id`, not the transaction column | No dependency |
| `TripService` 238 comment | Mentions `ON DELETE SET NULL`; Trip delete is now archive, so no live path | Stale comment only |
| AI (`AgentToolExecutor`, `AiBuddyService`) | Create Events via `TripService.createTrip`; expenses go through `TransactionService` | No direct column dependency |

### 2.3 Historical provenance, replay, idempotency

Payment receipts store `debt_split_id`, request key and fingerprint; the fingerprint does not include Trip or group IDs. Proposal replay uses stored proposal group/Trip columns. Neither reads `transactions.trip_id`. Splits keep their own Trip/group, and the V18 immutability triggers protect them. **Removal does not touch provenance.**

### 2.4 Authorization and closure

Account closure (`FinancialMutationGuard.forAccountClosure`) and lock discovery read `transactions.trip_id` as an alternative route to a group; the group-based route already exists beside it (`group_budget_id` is selected in the same query). Authorization checks use group membership.

### 2.5 API and frontend

`TransactionDto.tripId` is serialized to the app; `frontend/lib/data/repos/api_transaction_repo.dart` reads it (line 169) and writes it (line 198); the `Transaction` entity carries `tripId`. About 179 `tripId` references exist in Dart, mostly Event features. The backend would have to keep emitting `tripId` (and accepting it on writes) regardless, so the API shape does **not** get simpler.

### 2.6 Tests

20 files under `backend/src/test` (including resources) mention Trip IDs; 12 reference raw `trip_id` (scope, settlement migration, payment, debt read model, summary, trip/group persistence tests and SQL fixtures). Several V17-schema migration fixtures insert `transactions.trip_id` by necessity (they build pre-V18 history) and are unaffected; the rest would need fixture edits.

## 3. Persisted versus derivable

| Needs a stored Trip identity | Can derive through GroupBudget |
|---|---|
| Split/proposal Trip provenance (historical, immutable) | Every `transactions.trip_id` read listed in 2.2 |
| Wire-level `tripId` on transaction JSON (can be computed) | Event APIs, guard discovery, alert aggregation |
| V17-schema historical fixtures | Event debt projection (already via `trips`) |

Nothing in the transaction table's `trip_id` is information that the group row does not already hold.

## 4. Option comparison

| Criterion | A: retain mirror | B: remove, derive from GroupBudget |
|---|---|---|
| Redundancy / consistency | One redundant column, guarded by a composite FK, a CHECK and a trigger; a violation is rejected by the database | No redundancy; nothing to keep in sync |
| Query complexity / performance | Existing queries and indexes remain. Measured: none | Event reads need a join or subquery to `trips` (small unique-indexed lookup). Guard queries need a new `(group_budget_id, paid_by_user_id)` index. **UNVERIFIED**; probably small but untested at scale |
| Migration complexity | None | New V19: drop dependents, drop column and constraints, add index, `ALTER TABLE` on the core financial table; V1–V18 untouched. Preflight proof that mirror = derived value required |
| Historical provenance | Preserved | Preserved (splits/proposals untouched), provided scope is kept out of the change |
| API / frontend | Unchanged | Backend must still emit and accept `tripId`; entity needs `@Formula`/join, batch lookups for lists. No frontend simplification |
| Locking / authorization | Accepted and tested ordering (users, groups, Trips, then rows) | Lock discovery rewritten in the highest-risk class; Trip lock set must still be derived, or ordering changes |
| Idempotency / replay | Unchanged | Not affected by the column itself; risk only if guard rewrite changes lock timing |
| Deployment compatibility | Fine | Old binary writes `trip_id` → fails after drop; the plan already forbids mixed-version rolling deployment, so a maintenance window and atomic code+migration release are required |
| Rollback / restore | Nothing to roll back | Column removal is reversible only by `ADD COLUMN` + backfill from `trips` (deterministic, so feasible), then restoring the old binary; or restore from backup. Needs a rehearsed procedure |
| Maintainability / risk | Slight duplication; mirror rules centralized in one normalizer and one trigger | Cleaner model, but removes a safety net and edits ~20 branches in `TransactionService` plus guard SQL immediately after they were accepted |

## 5. Financial and compatibility risk analysis

- **Where the mirror costs something today:** one trigger, one composite FK, one CHECK and two indexes; the normalizer always writes both IDs. It has no observed defect: GB-02/03 reviews found the mirror consistent, and the trigger rejects drift at the database level.
- **Where removal could hurt:** (1) Lock-set discovery in `FinancialMutationGuard` is the sort-ordered, deadlock-sensitive path that the GB-02/03 reviews hardened; rewriting its `transactions WHERE trip_id IN` branches changes which users/rows are discovered. A missed participant means an unlocked financial mutation. (2) Account closure and wallet-protection discovery use the same queries. (3) The `TransactionService` create/update/move code mixes Trip and group branches; each branch is a regression surface across payment-first/move-first schedules already proven by tests. (4) DTO list endpoints would add per-page lookups.
- **What removal would not fix:** the API still needs `tripId`; split/proposal Trip columns remain (by design); `trips`/`group_budgets` 1:1 duplication remains.
- **Benefit size:** removes one column, one trigger and two indexes; the Java code would still carry Trip-or-group input handling because the API accepts both. Insignificant relative to the surface touched.

## 6. Recommended decision

**Retain the mirror (Option A).** Rationale: (1) database-enforced consistency is already in place and tested; (2) removal does not simplify the API or frontend contract; (3) it would rewrite the exact code (locking, scope normalization, closure) that has just passed two independent reviews; (4) the benefit does not justify deployment/rollback complexity; (5) the plan explicitly says to retain when removal is not justified.

Low-cost hygiene that stays inside the retain decision (each needs its own authorization; none is started):
1. New code (GB-04 aggregation, GB-06 endpoints) must use `group_budget_id` as the canonical key and treat `trip_id` as a read-only compatibility field.
2. Update the stale `TripService` comment about `ON DELETE SET NULL`.
3. Add a read-only consistency check query (mirror equals `trips.group_budget_id` mapping) to the release checklist.

## 7. Minimal plan if removal is later approved (not recommended now)

1. **Preconditions:** frontend no longer needs transaction `tripId` from the server or the API version policy allows computing it; maintenance window approved; backup/restore rehearsal done.
2. **V19 only** (no V1–V18 edits): preflight that every transaction with a group that has a Trip has `trip_id` equal to it and no transaction has `trip_id` without a group; drop `trg_transaction_event_mirror`, `check_transaction_event_mirror`, `fk_transaction_trip_group`, `ck_transaction_trip_group_present`, `idx_transactions_trip_id`, `idx_transactions_trip_paid_by`; add `(group_budget_id, paid_by_user_id)` partial index; drop `transactions.trip_id`. Keep `uq_trip_group_pair`.
3. **Code in one release:** `TransactionEntity` derived `tripId` (`@Formula` or batch lookup), normalizer unchanged at the API boundary, `TransactionService`/guard/allocation/TripService switched to group lookups; remove obsolete comments.
4. **Measurable acceptance:** all 77 accepted tests green after fixture edits; Event debt/payment/offset replay rows identical; summary and DTO outputs byte-equal to pre-change for a fixed dataset; guard lock-set equality test (old vs new discovery) over all existing guard fixtures; EXPLAIN-based measurement of Event expense list, guard discovery and group summary on a realistic data size, no regression beyond an agreed threshold; migration tested on a restored copy.

## 8. Migration and rollback requirements (if ever executed)

- V19 transactional; preflight must fail closed without repair.
- Rollback = restore backup, or documented down-procedure: `ADD COLUMN trip_id`, backfill from `trips.group_budget_id`, recreate FK/CHECK/trigger/indexes, then old binary. Rehearse both on a restored copy.
- No mixed-version deployment; code and V19 ship together.
- Preserve `member_payments`, splits, proposals, receipts and notifications byte for byte.

**Conditions to revisit removal:** a concrete defect or drift in the mirror; a frontend/API version that drops transaction `tripId`; measured guard/query cost attributable to the mirror; a future second financial scope type that makes Trip mirroring awkward.

## 9. Required acceptance tests (for any future removal)

Mirror-equals-derived preflight pass/fail fixtures; V19 on a restored V18 copy plus failure rollback; transaction create/update/move/attach/detach for personal, standalone and Event; payment-first and move-first schedules; closure versus mutation; lock-set equality old vs new; DTO `tripId` parity; AI expense creation; Event-APIs parity; alert aggregation parity; archived-group and deleted-expense behavior; EXPLAIN comparison.

## 10. Impact on later phases

| Phase | Impact if retained (recommended) |
|---|---|
| GB-04 totals, alerts, workers | None. Use `group_budget_id`; alert aggregation already group-based |
| GB-05 hardening/release | Add mirror consistency check to the release checklist; production-restore rehearsal still applies; no V19 to plan |
| GB-06 frontend/activation | Keep `tripId` nullable on transactions (null for standalone groups, as in the contract); frontend should key standalone flows on `groupBudgetId` |

If removal were approved instead: GB-04 would wait for it or accept a rebase on a changed guard; GB-05 would need the restore/rollback rehearsal; GB-06 would need the API-version decision.

## 11. Unresolved questions for human approval

1. Approve **retain** as the decision for GB-03R, so GB-04 may proceed on the assumption that the mirror remains?
2. Authorize the low-cost hygiene items in section 6 (comment fix, release-checklist query), and where they should land (GB-04 or GB-05)?
3. Should an `EXPLAIN` measurement on a production-sized copy be requested now, or only if removal is reconsidered?
4. Is there any planned product change (for example linking an existing standalone group to a new Event) that would break the one-to-one Trip/group fact in section 1? The current code has none; the recommendation assumes none.

**Stop at the architecture decision gate.** No removal, GB-04 execution or activation is authorized by this review.
