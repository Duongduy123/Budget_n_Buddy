# GB-02 implementation report - 2026-11-30

**Recommendation: PASS as an implementation candidate; ready for independent GB-02 review.** No automatic acceptance, commit, push, deployment, GB-03 or GB-03R.

## Baseline and checkpoint

Branch feat/ai-interface, starting/ending HEAD a1c0a3b7f1a4e3ea12c2941fc92975b5eac10a7c. User accepted GB-01R.1 PASS. Starting backend/src manifest digest 7a605d2d2abde294c1c0a17d3c5cb675eb815e617b3634378464104e5861e486. Latest migration verified V16, so M2 is **V17__canonical_transaction_group_scope.sql**. Existing dirty/untracked GB-01 source preserved; unrelated SecurityConfig hash unchanged at 9D8D49ED46DCF33D92FB047C86E1FF30368F150F887478793ECFB297A7B0B177.

Before application edits, saved exact intended GB-01 file versions to ignored backend/target/gb01-accepted-checkpoint.zip and per-file hashes JSON. [GB-01 checkpoint](GB-01-CHECKPOINT.md) lists exact recommended staging paths and commit message. Include checkpoint note itself when preparing that commit. No staging/commit performed. Overlapping current files contain GB-02 edits, so use archived GB-01 versions for a separately approved GB-01-only index; do not blindly stage current files. Credentials/env/build artifacts, SecurityConfig and frontend excluded. No reset/discard or git add -A used.

Final backend/src sorted relative-path SHA256-map digest: 6b78b7ed7c5af41bde592c32a8c85dfeb9af490499a9b1cc1f93ece113794f8f. Saved backend/target/gb02-source-hashes.json, compared every file against final copied /work/src in backend/target/gb02-tested-src: **zero mismatches**.

## Changes and schema

- New TransactionScopeNormalizer and V17/M2.
- TransactionEntity: nullable canonical groupBudgetId and transient input-presence flag; removed temporary blanket binding rejection. TransactionDto mapping adds groupBudgetId.
- TransactionService: resolve before scope locks, revalidate after refreshed expense lock; source membership/current archive validation; retire old allocations before changing association; existing allocation/payment guards reused. Personal/shared delete branches use canonical group.
- TripService: attach/detach delegate to TransactionService; Event expense/member-summary transaction reads use group. No second financial engine.
- TransactionRepository: canonical group finder; legacy Trip aggregate/list methods resolve Trip to group in JPQL, retaining signatures for alerts/Event callers.
- GroupBudgetService/Controller: Event-linked group transaction list/attach/detach adapters; standalone financial routes remain 409.
- GlobalExceptionHandler: stable code on recognized INVALID_SCOPE/GROUP_ARCHIVED/GROUP_FINANCE_NOT_ENABLED ResponseStatusException.
- New GroupTransactionScopePostgresTest and GroupScopeMigrationPostgresTest; existing M1 fixture explicitly targets V16 so it continues testing M1 alone; GB-01 phase-specific tests adapted to M2 semantics.
- General FE contract, implementation plan/checkpoint and this report updated. No dependencies, frontend changes, historical migration edits or split/proposal scope columns.

V17 preflight/backfill includes physical deleted transactions, joins each stored Trip to its group, stops if inconsistent. Nullable INTEGER FK to group NO ACTION, CHECK trip implies group, composite FK (trip,group) -> trips(id,group), referenced UNIQUE pair and partial group/date/id index. Required pre-existing Trip.group NOT NULL UNIQUE retained. A narrow BEFORE transaction trigger rejects missing Event mirrors, since nullable composite FK alone would permit them; no financial logic in trigger. Standalone schema storage is future-compatible but application writes remain blocked. Existing audit trigger may advance transaction updated_at on backfill; expense date, created_at, IDs, amounts and wallet balances preserved.

## Scope behavior

- Personal: no fields/both null -> no scope. Legacy Trip-only -> derive group; group-only Event -> derive Trip; matching dual IDs allowed.
- Update omit both -> retain current association. Explicit null one with other omitted or both null -> detach. Explicit null/non-null conflict or mismatched IDs -> 400 INVALID_SCOPE.
- Standalone group -> 409 GROUP_FINANCE_NOT_ENABLED; archived Event/group -> 409 GROUP_ARCHIVED. No activation flag bypass.
- Existing expense/source refreshed under lock. Resolve intended destination before lock so FinancialMutationGuard locks source/destination participants, groups and Trips; compare normalized result again afterward, abort if changed. Guard can still discover source via Trip because M2 enforces exact canonical mirror. No reversed/new late scope acquisition introduced intentionally.
- Scope-only update retires allocations under original scope, preserves historical IDs/Trip and replaces through existing Event allocation. Paid/applied-offset/legacy-settled guards run before retirement; association changes leave wallet amount delta zero. Global soft delete keeps owner-only shared deletion/refund semantics.

## Relevant writer/predicate inventory

Line-level rg inventory retained in backend/target/gb02-trip-predicate-inventory.txt. This table classifies all application files found by trip_id/TripId/tripId scan and additional indirect entry points:

| Area | Decision / reason |
|---|---|
| TransactionEntity setters / constructors | Canonical group plus presence flag. Legacy Trip constructor inputs normalized at service. Jackson binding now accepts group inputs. |
| TransactionScopeNormalizer | New single mapping/presence implementation, raw DB lookup includes historical Trip identity and denies archived write targets. |
| TransactionService create/update | Normalized paired writes; Trip membership/allocation remains a compatibility adapter after normalization. SplitChanged/TripChanged predicates retained because required mirror maps 1:1 to canonical group in GB-02. |
| TransactionService attach/detach | Replaced duplicate writer bodies with update orchestration; ownership, retirement and canonical assignment centralized. |
| TransactionService delete | Personal/shared decision moved to groupBudgetId; Trip lookup retained for Event lifecycle visibility. Existing payer wallet refund and split retirement unchanged. |
| TripService attach/detach | Delegates common writer. No independent setTripId writes remain here. |
| TripService getEventTransactions/getMemberSummaries | Group finder replaces Trip-only expense selection; summary debt/split lookup remains existing Event engine until M3. |
| TransactionRepository findByTripId/sumAmountByTripId/category sums | Retain API names, select canonical group through Trip.group; no double aggregation. Personal user/date queries intentionally unchanged, including group expenses paid by actor. |
| TransactionDto | Includes group field, keeps Trip field; IDs remain distinct. |
| EventExpenseAllocationService | Trip-required lock, null/shared predicate, split Trip writes retained: valid mirrors mandatory and standalone forbidden. Physical allocation scope generalization is M3. Removal occurs before transaction reassociation. |
| EventExpenseSplitEntity/Repository | Retain current/retired historical Trip scope and filters. Do not backfill from moved parent; M3 handles canonical historical group. |
| FinancialMutationGuard | Retain transaction Trip discovery for historical participants/expense source; paired mirrors now DB enforced. Existing users -> groups -> Trips -> expense ordering unchanged; normalized destination passed before locking. |
| DebtQueryService / DebtOffsetService | Event debt view/proposal SQL retain physical Trip and exact consent/fingerprints; deferred M3. No duplicate debt arithmetic. |
| MemberPaymentService | Derives scope from debt/split, unchanged global payment engine; canonical migration must not change old fingerprints. |
| GroupAlertEvaluationService | Retains Trip presence adapter for Event names/no-Trip=zero until GB-04; repository aggregate now group canonical. Event enqueue resolves group; both sides of reassociation enqueued. No new standalone alert claim. |
| AuthService closure / financial review views | Existing Event/split/debt association SQL retained because every GB-02 shared expense still has Trip. Active standalone metadata ownership closure already handled. General group financial closure in M3. |
| AI AgentToolExecutor / AiBuddyService | Existing expense calls use TransactionService and therefore common normalization; no direct repository scope writer or new AI/RAG schema introduced. Trip creation unchanged. |
| TransactionController / Event/Trip aliases / GroupBudgetController | Existing HTTP entry points delegate common engine; canonical GroupBudget adapters accept group IDs, resolve Event IDs server-side. |

## Validation and integrity evidence

GroupTransactionScopePostgresTest:
- normalizedEventScopesAndMovesPreserveHistoryAndWallet: group-only Event create yields correct mirror; omitted update retains group; move to second Event retires old split IDs retaining original Trip; wallet remains 160000 after original 40000 debit from 200000. Explicit null detaches; Event attach/detach roundtrip canonical scope verified, no extra wallet delta.
- legacyDualConflictsStandaloneAndAuthorization: legacy Trip-only, matching dual, mismatched dual and explicit null/non-null conflict; outsider rejected; standalone exact reason rejected; personal explicit null allowed. Raw PostgreSQL UPDATE rejects mismatched pair and missing Event mirror.
- settledExpenseCannotMoveOrDetach: existing non-self settled obligation prevents update-scope move and Event detach; raw split IDs/Trip/retired flags and parent group unchanged. Existing payment suite separately covers real payment/offset/rollback behavior.

GroupScopeMigrationPostgresTest.m2BackfillsLiveAndDeletedWithoutFinancialChanges: real unique-schema Flyway V16 fixture, then V17. Contains deleted Event expense with valid deletion metadata, live Event expense, personal expense, wallet and allocation. Compares transaction IDs/users/amounts/expense dates/wallets/Trips/deleted_at before/after, full wallet/split JSON equality, verifies live/deleted group backfill and personal null. No historical split rewrite. Full payment receipt replay migration remains M3/GB-05, not claimed here.

Empty gb02_test migrated V1-V17 successfully in first regression run; subsequent validation uses that isolated DB. Existing management nine tests, remediation six, M1 migration two, payment 28, Event expense two and mocked AI workflow four run alongside new four GB-02 tests.

## Execution

Dedicated bb-gb01-postgres reused, new database gb02_test created via `docker exec bb-gb01-postgres createdb -U bb_test gb02_test`. No published ports/development volumes used. Maven cache image Java17, AI/push simulated, schedulers off; both URL vars set to jdbc:postgresql://localhost:5432/gb02_test.

```powershell
docker run --name bb-gb02-acceptance --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -w /work -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb02_test -e BB_ACCEPTANCE_DB_URL=jdbc:postgresql://localhost:5432/gb02_test bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && mvn -B -Dtest=GroupTransactionScopePostgresTest,GroupScopeMigrationPostgresTest,GroupBudgetManagementPostgresTest,GroupBudgetRemediationPostgresTest,GroupMetadataMigrationPostgresTest,MemberPaymentPostgresTest,GroupExpensePostgresAcceptanceTest,AiAgentWorkflowTest test'
docker start -a bb-gb02-acceptance
```

First narrow compile/regression: 30/30 pass. First full run: 54 tests, one assertion failure/one fixture error: PUT used nonexistent expense now correctly returns 404 before scope resolution; deleted fixture lacked required deletion metadata. Corrected fixtures (existing personal expense for PUT, valid deletion metadata), no financial assertions weakened. Intermediate 54/54 pass. Added live/personal backfill and settled reassociation checks. **Final BUILD SUCCESS: 55 tests, 0 failures/errors/skips**, ended 2026-11-30 09:01:46 UTC (16:01:46 Asia/Saigon). Management 9 + remediation 6 + M1 migration 2 + payment 28 + group expense 2 + AI 4 + GB02 scope 3 + M2 migration 1.

Final XML backend/target/gb02-final-reports; failed first reports backend/target/gb02-first-reports; accumulated log backend/target/gb02-tests.log; copied tested source and manifest as above. Git diff --check passed. Test DB container stopped; evidence retained. No global Maven install or deployment.

## Limits / review handoff

No new deterministic M2 move-vs-payment race test added; existing financial concurrency suite remains passing and lock integration is reviewed in source. Not all newly added GroupBudget adapter endpoints have direct HTTP positive tests; common engine is exercised by real PostgreSQL service tests. Existing raw manual/non-Spring tests with hand-constructed TripService may need injection of the shared TransactionService; old hard-coded 5432 suites not run against development data. No large restored production fixture, browser/live-provider or M3 behavior claimed.

Inspect especially resolve-before-lock/revalidate ordering, entity input presence, retired-before-scope mutation and DB mirror checks in independent review. Candidate is ready for that review; no GB-03/GB-03R execution. Human acceptance remains the gate.
