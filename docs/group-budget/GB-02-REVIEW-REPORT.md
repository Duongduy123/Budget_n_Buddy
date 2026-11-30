# GB-02R - Independent Architecture and Financial Scope Review

Date: 2026-11-30 (Asia/Saigon). **Current verdict after GB-02R.1: PASS; ready for human acceptance and GB-03 authorization.** See section 10. Sections 1-9 preserve the original pre-remediation review and its historical FAIL decision.

The canonical-scope architecture is substantially implemented correctly. However, a targeted independent PostgreSQL test reproduced a financial allocation regression in repeated Event attachment. A second regression moves route-scope validation outside the database lock. The reported 55 passing tests are genuine but do not exercise these cases. No P0 critical money-transfer/data-destruction defect was established. Findings below are bounded to GB-02; GB-01 remains accepted.

## 1. Reviewed snapshot and boundaries

- Branch `feat/ai-interface`; HEAD `a1c0a3b7f1a4e3ea12c2941fc92975b5eac10a7c`.
- Approved Domain Contract, Technical Design (TD), Implementation Plan (IP): v1.1. Reviewed the GB-02 report and GB-01 checkpoint.
- Accepted GB-01 application baseline: `backend/target/gb011-source-hashes.json`; archived changed-file versions in the accepted checkpoint ZIP. Files unchanged by GB-01 were compared against HEAD where needed; Git CRLF conversion is not a semantic change.
- GB-02 source manifest: `backend/target/gb02-source-hashes.json`, SHA256 `6b78b7ed7c5af41bde592c32a8c85dfeb9af490499a9b1cc1f93ece113794f8f`.
- Every current `backend/src` file matches the manifest and the copied tested source in `backend/target/gb02-tested-src` byte for byte. Exactly 15 source/test/migration paths differ from the GB-01 manifest. Inventory: `backend/target/gb02r-delta.json`.
- Production delta: GlobalExceptionHandler; GroupBudgetController/Service; TripService; TransactionEntity/Repository/ScopeNormalizer/Service; TransactionDto; V17. Tests: GroupBudgetManagementPostgresTest, GroupBudgetRemediationPostgresTest, GroupMetadataMigrationPostgresTest, GroupScopeMigrationPostgresTest, GroupTransactionScopePostgresTest.
- V1-V16 hashes unchanged against accepted source. No frontend/dependency changes in this delta. FinancialMutationGuard is unchanged by GB-02, although dirty against HEAD from GB-01.
- Pre-existing SecurityConfig SHA256 remains `9D8D49ED46DCF33D92FB047C86E1FF30368F150F887478793ECFB297A7B0B177`. It was neither modified nor treated as a GB-02 change.
- Root AGENTS.md applies; no scoped instruction file found. Its migration immutability rule was checked. No application-source corrections, staging, commit, reset, deployment or later-phase execution performed.

## 2. Architecture compliance

| Area | Assessment |
|---|---|
| Canonical association | Nullable INTEGER transaction group FK; paired Event mirror; personal null scope. Conforms. |
| Shared writer | Event and GroupBudget attach/detach reach TransactionService. No second wallet/debt engine. Conforms structurally, but adapter semantics regress (F1/F2). |
| Transitional finance | Allocations/debt/payment continue using required Trip mirrors; standalone finance remains denied. Correct for GB-02, not evidence of M3 completion. |
| Locking | Destination resolved before guard; source discovered physically; users -> groups -> Trips -> expense -> wallets retained. After-lock expense refresh and membership/editability checks exist. F2 loses a separate route identity invariant. |
| History | Old allocations retired before changing association, historical Trip IDs retained; no split/proposal rewrite in M2. Source and move test agree. |
| Aggregation | Event lists, member-summary transaction selection and repository Event sums use canonical group. One predicate per expense, no union/double count. |
| API | Null/omission behavior implemented; Event aliases retained. New group adapters return entities instead of declared TransactionDto (P2). Direct adapter HTTP evidence is missing. |

## 3. Acceptance evidence matrix

PASS here applies only to the stated assertion. Source inspection is identified separately from runtime verification. Missing cases are not claimed as passing merely because neighboring tests pass.

| Criterion | Implementation / actual test assertions | Evidence and result |
|---|---|---|
| AT-01 M2 empty migration | V17; original narrow regression log applies V1-V17 to `gb02_test` | Retained log inspected; PASS. Review probe also validates all 17 migrations. |
| AT-01 live/deleted backfill, personal null | GroupScopeMigrationPostgresTest.m2BackfillsLiveAndDeletedWithoutFinancialChanges: V16 fixture -> V17; both linked expenses get group, personal remains null | Final XML: 1 test PASS. |
| AT-01 preserve money/history | Same method compares transaction id/user/amount/date/wallet/Trip/deleted_at; full wallet and split row JSON | PASS for fixture. It has a self-funded split, no nonzero debt or retired moved allocation. Event totals/debt and retired-split upgrade oracles NOT VERIFIED (R3). |
| AT-02 transaction FK/mirror | V17 group FK/check/composite FK; legacyDualConflictsStandaloneAndAuthorization rejects raw mismatched UPDATE and null Trip mirror | PASS for tested UPDATE cases. Missing mirror INSERT and relevant parent-case direct SQL tests NOT VERIFIED. |
| M2 failure atomicity | Preflight DO block precedes DDL; transactional PostgreSQL Flyway migration | Source sound; no V17 negative-fixture rollback assertion. M1 negative tests do not prove M2 failure behavior. R3. |
| Legacy Trip, group-only, matching dual | GroupTransactionScopePostgresTest.legacyDualConflictsStandaloneAndAuthorization and normalizedEventScopesAndMovesPreserveHistoryAndWallet | PASS service-level: derived IDs, matching IDs, conflict exceptions. Conflict test does not assert exact HTTP code/status. |
| Omission vs explicit null | normalizedEventScopesAndMovesPreserveHistoryAndWallet retains group on note update and detaches on explicit group null; groupScopeBindingPreservesPresence tests Jackson presence | PASS for tested forms. Full POST/PUT HTTP normalization matrix NOT VERIFIED. |
| Malformed/fractional body | GroupBudgetRemediationPostgresTest real-filter tests malformed JSON; GroupBudgetManagementPostgresTest scope HTTP fixture checks fractional amount | PASS inherited focused evidence; no assertion weakening found. |
| AT-05 move history and wallet | normalizedEventScopesAndMovesPreserveHistoryAndWallet: old split IDs keep original Trip and become retired; 200000 wallet debited once to 160000; move/detach remain 160000 | PASS. Event attach/detach basic roundtrip also passes. |
| AT-05 paid/settled restrictions | settledExpenseCannotMoveOrDetach manually marks non-self split settled; checks rejection and unchanged split/id/scope rows | PASS legacy settled case. Existing GroupExpensePostgresAcceptanceTest covers actual payment then edit/delete; exact payment-vs-move schedules NOT VERIFIED. |
| Existing personal/shared delete/refund | MemberPaymentPostgresTest.personalExpenseDeletionRefundsExactlyOnceAndDisappearsFromReports and onlyGroupOwnerCanSoftDeleteUnpaidExpenseAndRetainAuditRow | PASS retained 28-test payment suite. |
| AT-06 expense authorization | outsider create rejected in scope test; TransactionService checks recorder/source membership after lock and target membership; delete checks group OWNER | PASS tested create/legacy delete subset; new group adapter authorization and stale route race NOT VERIFIED. F2 confirmed by source. |
| Archived immutability | Normalizer resolves physical archive state pre/post lock; delete resolves filtered Trip; old archived Event behavior in payment suite | Source conforms for normal service paths; explicit archived group scope through generic POST/PUT lacks focused HTTP evidence. |
| AT-13 standalone denial | Normalizer rejects no-Trip group; GroupBudgetRemediationPostgresTest POST/PUT assert 409 code, unchanged transaction count/wallet balances | PASS generic HTTP path. New group GET/POST/DELETE adapter denial is source-verified, not directly exercised. |
| No route divergence | Shared engine now always requests EQUAL on attach | FAIL: independent repeated Event attach test changes manual shares (F1). |
| Source/test provenance | Source manifest, copied source, final XML and final log | PASS: 55 tests, zero failures/errors/skips, current candidate. |

## 4. Migration and database integrity

V17 performs a physical backfill, including deleted transactions. It does not use Hibernate filters. Existing Trip NOT NULL/UNIQUE group cardinality remains; the additional `(id,group_budget_id)` UNIQUE supports a NO ACTION composite FK. The group FK and CHECK prevent dangling group references and Trip-without-group rows. A narrow BEFORE transaction trigger rejects an Event-linked group with a missing or conflicting Trip mirror. It performs a SELECT only; no allocation, money movement, explicit row locks or new lock-order inversion was found.

The trigger runs on INSERT and updates of either scope column. Non-scope transaction changes cannot invalidate a previously valid pair. Relevant **permitted** parent updates (Event name/dates/owner/archive, group metadata/archive) do not change the pairing. Existing writers create a fresh empty group before inserting its Trip. A referenced Trip/group-pair change is constrained by the composite FK. Raw SQL attaching a Trip to a standalone group already containing null-mirror expenses is not guarded by this transaction trigger; that operation and standalone expenses are both outside enabled GB-02 paths. Do not treat this as blanket enforcement over future parent mutations. Revisit only if that capability is later authorized; no extra parent financial trigger is required merely for prohibited business operations.

The UPDATE backfill can advance audit `updated_at`; the implementation report discloses this. It preserves expense date/amount/wallet/IDs and does not rewrite split history. No silent financial repair appears in V17. Preflight raises a generic unmappable-scope message rather than identifying row IDs; improve diagnostics if adding the R3 negative fixture, without automatically repairing data.

Remaining migration evidence is narrowly defined in R3. Full historical payment/proposal replay, M3 split/proposal constraints and production-scale migration/restore are later-phase work, not GB-02 requirements.

## 5. Confirmed defects and minimal corrective contracts

### F1 - P1: repeated Event attach rewrites existing obligations

Location: `backend/src/main/java/com/budgetbuddy/transaction/TransactionService.java:334-337`; adapter at `event/TripService.java:590-591`.

The accepted TripService returned the unchanged transaction when already attached to the requested Event. The new adapter always sets splitMode=EQUAL. updateTransaction therefore calls replaceSplits even if scope did not change. Existing active splits are retired and recreated with equal amounts. This is a confirmed GB-02 regression, not a request for new general POST idempotency.

Example: a 40000 expense is manually allocated 10000 to A and 30000 to B. A repeated POST attach to the same Event now changes the allocation to 20000/20000. It changes B's debt and may invalidate a pending offset plan without an allocation-edit request. Paid transactions can also acquire a conflict where the old same-scope attach was a no-op; this latter case is source-derived, not separately run.

Independent PostgreSQL result: original splits 371/372 were retired; new splits 373/374 were inserted with 20000 each. `Gb02ReviewProbeTest.repeatedEventAttachMustPreserveManualAllocation` fails its exact before/after split assertion. Original source was not changed to run the probe.

**Sol contract R1:** preserve same-scope attachment as a no-op in the shared orchestration **after** required actor/scope locks and authorization, before any allocation replacement. Do not restore a second financial writer. Actual moves still retire old allocations and allocate the destination as specified.

Acceptance: same-Event attach through legacy Event and new GroupBudget routes preserves split IDs/shares/retirement, debt versions, pending proposal inputs/status, wallet balances and alert enqueue state. Cover unequal manual shares and an already paid expense; inactive/unauthorized callers still fail. No financial action occurs from repeated attach.

### F2 - P1: route-specific detach checks source Event before locking

Location: `backend/src/main/java/com/budgetbuddy/transaction/TransactionService.java:341-344`.

The prior implementation checked the route Event against the refreshed locked expense. The replacement checks it via findById before entering the shared mutation guard. updateTransaction rechecks the requested destination (null), not the route's expected source.

Concrete allowed schedule: request D for DELETE Event A/transaction T reads T in A, then pauses. A second request moves T to B and commits. D resumes before its guard discovery; the guard now discovers and consistently locks B, so its before/after sets agree. The explicit-null destination normalizes to null both times. If the recorder belongs to both groups, D detaches from B even though the URL only authorized a detach from A. New GroupBudget DELETE inherits this behavior. No unauthorized cross-user access is claimed; it is a stale-scope mutation of the wrong group.

**Evidence:** confirmed source-level loss of a locked predicate; this interleaving was not executed in a deterministic race test. It is not caught by guard discovery drift checks because the move can commit before the guard's first discovery.

**Sol contract R2:** carry optional expected source Event/group into the common writer and verify against refreshed locked expense before retiring splits. Retain global detach semantics for routes without a source. Reject a stale route with the documented error; never silently detach the current different scope. Do not acquire a late source group lock in reverse order.

Acceptance: barrier-controlled two-connection PostgreSQL test pauses D after route pre-read but before discovery, commits A->B, then resumes D. D must fail; T stays in B, B's active splits remain unchanged, A's retired history is unchanged, no wallet/queue/payment side effects from D. Repeat route tests with deliberately different Event/group numeric IDs.

### R3 - P1 evidence gap: narrow M2 migration and adapter acceptance is incomplete

This is missing acceptance evidence, not a proven migration/payment corruption defect. IP section 5 requires M2 preservation of Event totals, active/retired allocations and debt, plus no route divergence. Current M2 fixture contains only a self-funded allocation (zero live debt), and the new GroupBudget financial adapters have no direct HTTP tests. The independent F1 failure demonstrates why old engine tests alone are insufficient.

**Sol contract:** add only these bounded checks:

1. V16 -> V17 fixture with two Event groups, one nonzero unpaid obligation, and a retired allocation belonging to the old Event while its parent currently belongs to the other. Compare complete existing split rows, Event totals and debt-view rows before/after; verify canonical backfill from the transaction's current stored Trip without rewriting retired history. Keep existing live/deleted/personal/wallet comparisons.
2. One isolated corrupted-scope V16 fixture (deliberately bypass only the relevant FK in the fixture), actual Flyway V17 failure, and assertions that no new column/constraint/trigger or financial changes committed. Add positive/negative transaction INSERT mirror checks and referenced parent-pair constraint checks. Do not weaken normal application/test security or valid schema assertions.
3. A real-filter HTTP adapter matrix with distinct Event/group IDs: active member read, own attach/detach, outsider/former member denial, another recorder's expense denial, wrong route group, standalone 409 on GET/POST/DELETE, archived behavior. Compare legacy/new JSON and scope IDs and verify rejected mutations have zero expense/split/wallet side effects. Include R1/R2 regressions. No exhaustive repetition of all management authentication tests needed.

### P2 - use the declared DTO for group transaction responses

`GroupBudgetService.java:72-73` returns TransactionEntity objects; Event controller explicitly maps TransactionDto. The new group routes are declared as TransactionDto in TD section 7.1. Entity serialization also exposes transient splitMode/participantUserIds/splitAmounts, which are request inputs and may differ between mutation and later list responses. This does not establish a foreign-wallet/private-data leak, and all core transaction fields are present; it is nonblocking API drift. Map list/attach results through the existing TransactionDto and assert parity in R3 rather than inventing a second DTO.

### P2 - inherited active-membership read snapshot risk

New GroupBudgetService.transactions joins a default READ_COMMITTED transaction and delegates to TripService.getEventTransactions, which checks active membership separately from loading expenses. A departure plus later expense commit between these statements can expose later rows to the former member. The Event path already had this pattern before GB-02; this review does **not** reopen GB-01 or classify it as a newly introduced implementation regression. The new adapter carries the limitation forward. Prefer a combined authorized query or an effective consistent snapshot at the outer entry point; merely annotating an inner method that joins an existing transaction is insufficient. A deterministic departure/read test is appropriate when fixing it. No runtime reproduction performed here.

## 6. Move-versus-payment assessment

The shared lock/source invariants support both intended outcomes:

- Payment first: MemberPaymentService.pay locks the source Event's participants/group/Trip and rereads debt. A later expense writer obtains the same serialization locks, refreshes expense, and assertEditable reads paidAmount > 0, rejecting retirement/move.
- Move first: old splits retire in the same transaction as reassociation; V12 debt view excludes retired splits and mismatched current Trip. A new payment either cannot initially find the old debt or, after waiting on the source Event lock, fails its second debts.get before changing wallets/receipt/notifications.
- Historical same-key payment replay remains first in pay and retains its fingerprint. M2 did not change that logic. A successfully paid expense cannot legitimately move; do not fabricate a paid-then-retired fixture as a supported business path.

Existing tests exercise simultaneous payments/offsets, closure vs expense, and settled edit restrictions, but **none deterministically exercises move vs payment**. No confirmed hole was found in these payment locks. To close the changed orchestration's runtime uncertainty, add two ordered schedules alongside R2: payment owns locks first, and move owns locks first. Use latches plus `pg_blocking_pids`/lock-wait evidence, join both requests, assert exact conflict, both wallets, old/new splits and scope, receipt count, debt and notifications. Replay the winning payment's original key and assert no second effects. This is a focused follow-up for the modified retirement path, not a demand for exhaustive race permutations or a claim of double payment.

## 7. Runtime evidence verification

Inspected the final XML files in `backend/target/gb02-final-reports`, final build footer in `backend/target/gb02-tests.log`, source hashes and copied tested source. Counts:

| Suite | Tests | Failures/errors/skips |
|---|---:|---|
| GroupBudgetManagementPostgresTest | 9 | 0/0/0 |
| GroupBudgetRemediationPostgresTest | 6 | 0/0/0 |
| GroupMetadataMigrationPostgresTest | 2 | 0/0/0 |
| GroupScopeMigrationPostgresTest | 1 | 0/0/0 |
| GroupTransactionScopePostgresTest | 3 | 0/0/0 |
| MemberPaymentPostgresTest | 28 | 0/0/0 |
| GroupExpensePostgresAcceptanceTest | 2 | 0/0/0 |
| AiAgentWorkflowTest | 4 | 0/0/0 |
| Total reported candidate | **55** | **0/0/0** |

Final recorded run ended 09:01:46 UTC / 16:01:46 Asia/Saigon. These suites were not rerun unnecessarily. AI tests are mocked/simulated evidence, not live-provider verification.

Independent commands (Docker access authorized; no global Maven):

```powershell
docker ps -a --format '{{.Names}} {{.Status}}'
docker start bb-gb01-postgres
docker run --name bb-gb02r-probe --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -w /work -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb02_test bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && cp /src/target/Gb02ReviewProbeTest.java src/test/java/com/budgetbuddy/event/ && mvn -B -Dtest=Gb02ReviewProbeTest test'
docker cp bb-gb02r-probe:/work/target/surefire-reports backend/target/gb02r-probe-reports
docker logs bb-gb02r-probe 2>&1 | Out-File -Encoding utf8 backend/target/gb02r-probe.log
docker stop bb-gb01-postgres
```

Independent result: **1 test, 1 assertion failure, 0 errors/skips**, BUILD FAILURE at 09:13:37 UTC / 16:13:37 local. This is an expected regression-detection failure, not a build/environment failure. Java 17.0.11; PostgreSQL 16.15; isolated existing `gb02_test`; AI/push simulated, schedulers disabled. No dev/production DB used. Test file resides only in ignored target and the disposable container copy; SHA256 `57fba8a378d28281ee3042b3b051e6eceaa2df88d103c96cd36851efdf035931`. No repository application/test source was edited.

Evidence retained: `backend/target/Gb02ReviewProbeTest.java`, `gb02r-probe-reports/TEST-com.budgetbuddy.event.Gb02ReviewProbeTest.xml`, `gb02r-probe.log`. The original 55-test reports were not overwritten. Test DB was stopped afterward; container/evidence retained. `git diff --check` passed.

## 8. Git checkpoint protection and recommendation

Verified all 23 accepted ZIP entries against the per-file checkpoint manifest: zero mismatches. Overlapping current files include GB-02 and must not be staged as GB-01-only.

The original checkpoint was vulnerable to Maven clean because it lived only under target. During this review, copied both files outside build output, without altering their bytes:

- `review-evidence/gb01-accepted/gb01-accepted-checkpoint.zip` SHA256 `d3aab702b0643ddb7e3577a01e6b89355005b51b4d46f5389726124dbd43d442`.
- `review-evidence/gb01-accepted/gb01-accepted-checkpoint-hashes.json` SHA256 `b073f592ab5fa6458b03b6690135b8c7e2e517293ee43f44d9a02d5eaae78ae5`.

Existing ignore patterns exclude ZIP/JSON; no .gitignore change required. These local copies survive Maven clean, but are not a remote backup and can still be removed by an explicit ignored-file cleanup. Do not delete them before a verified accepted checkpoint exists. No automatic git clean or staging is appropriate.

Safe future strategy, only after commit authorization: use a separate temporary index/worktree based on recorded HEAD, populate the exact GB-01 allowlisted archived versions, validate staged diff and exclusions, then create the GB-01 checkpoint. Preserve the current working tree and unrelated SecurityConfig. GB-02 is a distinct subsequent diff after remediation and acceptance. Never blindly stage current overlapping files or reset the worktree. Review report/probe evidence must not masquerade as GB-01 implementation. No Git operation beyond read-only inspection was performed here.

## 9. Deferred requirements and final gate

DEFERRED: M3 split/proposal group columns and constraints; group debt view and standalone settlement/closure; standalone finance activation; full migration receipt/proposal replay; GB-03R mirror simplification review; GB-04 lifetime alerts/worker lifecycle; GB-05 production-scale/restored-data/release verification; GB-06 frontend. None was implemented or required prematurely in this review.

**Decision: FAIL GB-02 acceptance now.** Complete R1/R2 and bounded R3 evidence; include the two move/payment schedules to make the changed financial orchestration reviewable. Re-review only the correction delta and evidence. GB-01 remains accepted. GB-03/GB-03R execution is not authorized or recommended until GB-02 remediation passes independent review and the human gate explicitly approves progression.


## 10. GB-02R.1 remediation closure review - 2026-11-30

**Final GB-02 acceptance recommendation: PASS. No mandatory GB-02 blocker remains. Recommend human acceptance of GB-02 and explicit authorization of GB-03. This review does not itself execute or authorize GB-03/GB-03R.**

### Reviewed delta and evidence provenance

Reviewed the actual five production-file changes and two test-file changes against the retained GB-02 tested source, plus the remediation report and relevant existing acceptance contracts. HEAD remains `a1c0a3b7f1a4e3ea12c2941fc92975b5eac10a7c`. Final manifest `backend/target/gb021-source-hashes.json` SHA256 is `ac29a9282941dc8eca217627d4ba30a92b428e5a3028da09dd50ddd514afe3ee`. Independently recalculated hashes: current backend/src and copied tested source both match every manifest entry, zero mismatches. V1-V17 are unchanged from the reviewed GB-02 baseline. SecurityConfig retains hash `9d8d49ed46dcf33d92fb047c86e1ff30368f150f887478793ecfb297a7b0b177`; unrelated work preserved.

Independently parsed final XML from `backend/target/gb021-final-reports`: management 9, prior remediation 6, M1 migration 2, M2 migration 2, scope remediation 5, scope regression 3, payment 28, Event expense 2, AI workflow 4. **61 tests, zero failures/errors/skips.** Final log footer agrees: BUILD SUCCESS, 2026-11-30 09:35:13 UTC. Earlier failures remain in the accumulated log and were not mistaken for final results. This closure review reused the verified execution evidence; no extra Maven/Docker test run was necessary.

### Closure matrix

| Finding | Independent source/assertion assessment | Closure |
|---|---|---|
| R1 / F1 same-scope attach | TransactionService routes update and adapters through mutateTransaction. Same-scope return occurs after existing guard, lockedExpense refresh, recorder check, active source membership/archive check and destination revalidation; before assertEditable/retirement/wallet/alerts. Therefore paid same-scope attach is allowed without changing finance, while explicit allocation update does not take that shortcut. sameScopeHttpAttachPreservesManualPaidAndPendingConsent covers Event/Trip/group HTTP routes, 10000/30000 shares, pre-existing retired splits, a pending offset proposal and actual partial payment. Full before/after durable snapshots include settlement/routing versions, split history, proposals/allocations, wallets, notifications and alert jobs; outsider/closed caller denied. | CLOSED / PASS |
| R2 / F2 stale detach | expectedSourceTripId is compared with refreshed locked expense before financial work. Generic update passes no source precondition. Adapter delegates without its old unlocked source check. staleDetachAfterDiscoveryCannotMutateDestination pauses before guard discovery, commits A->B on another connection, then resumes; exact FINANCIAL_SCOPE_CHANGED and unchanged complete post-move snapshot asserted. HTTP wrong-group case asserts 409/code. No reverse-order late lock introduced. | CLOSED / PASS |
| R3 M2 preservation | Actual isolated Flyway V16->V17 fixture compares existing financial transaction fields, full split/wallet rows, Event totals and debt view, with deleted/personal/live transactions and retired old-Event split on a moved parent. Final XML contains a 100 VND open obligation, old split Trip 1, active split/current parent Trip 2, wallet 123456; equality assertions run after upgrade. Canonical backfill checks current Trip, not retired allocation. | CLOSED / PASS |
| R3 negative migration/constraints | corruptV16ScopeStopsV17WithoutPartialChanges drops only the relevant FK in its disposable fixture; V17 fails on the deliberately unmappable Trip. Column/constraint/transaction-trigger snapshots and raw transaction rows remain identical; no V17 Flyway history row. Positive/negative mirror INSERTs and referenced parent-pair UPDATE/group DELETE are exercised. This does not prove all arbitrary parent SQL operations are prohibited (limitation below). | CLOSED / PASS |
| R3 HTTP / DTO | Real security filters enabled, bearer authentication used, Event/group IDs asserted different. Authorized read/own association, outsider/former/member mutation denial, wrong source, standalone denial and archived behavior exercised with unchanged financial snapshots on rejection. Group service maps existing TransactionDto; list JSON equals Event DTO JSON. Attach uses the same mapper, asserts group/Trip fields and absence of splitMode; no second response model. | CLOSED / PASS |
| R4 payment first | Competing move visibly waits in PostgreSQL before payment commits. Exact paid/offset rejection, original scope/split IDs/shares, wallet balances 80000/80000, zero remaining debt, one payment/count and two notifications asserted. Original-key replay returns same receipt with exact durable snapshot unchanged. | CLOSED / PASS |
| R4 move first | Payment visibly waits, move commits, payment's re-read fails Debt not found. Old split retirement and new destination self-share 40000 asserted; old debt absent, wallets 100000/60000, zero debtor receipts and zero party notifications. Futures joined before final assertions. | CLOSED / PASS |
| P2 membership read | findAuthorizedByGroup selects live expenses and active membership/account in the same statement snapshot; Event and GroupBudget use it. Test interceptor pauses immediately before actual repository invocation, commits departure/new expense, then proceeds to real query. Both entry paths return empty; no mocked result replaces SQL. This closes the agreed departure/read issue without broad read locks. | CLOSED / PASS |

The R4 XML system-out contains both `gb021_408230964be9487796640d00c07e0f77` and `gb021_7c935a5bcde646dfb8fd3924f51d27fa` blocking markers. The producing assertion requires `wait_event_type='Lock'` and nonempty `pg_blocking_pids`, not elapsed sleep. The winning transaction pre-acquires the existing guard locks and calls its real service while holding them. This is valid controlled serialization evidence for the two requested schedules; it is not a claim that all arbitrary interleavings were tested.

### Remaining limitations and deferred work

- Raw hard DELETE of Trip can still use the legacy SET NULL FK. The removed negative assertion was an incorrect blanket assumption about parent deletion; the recorded failure establishes this limitation. Permitted application lifecycle uses archive (confirmed in TripService.deleteTrip), and no group/Event rebinding or standalone financial creation is enabled. This is a nonblocking direct-SQL/operational integrity limitation for GB-05 release review, not a newly permitted GB-02 API operation. Do not advertise universal parent-delete protection or reintroduce hard-delete writers. Relevant pair-update/group-FK constraints remain tested.
- Migration fixture is deliberately bounded and contains legacy partially allocated/deleted rows; it proves preservation rather than full historical financial reconciliation. Production restored-data/scale evidence and full M3 payment/proposal migration replay remain deferred.
- Usual forbidden/archived responses are checked before expense selection. If departure wins between access check and query, returning [] is the documented safe outcome. No claim is made of a globally immutable snapshot across all unrelated read APIs.
- Dense test/service formatting remains nonblocking maintainability debt. Future cleanup should preserve the exact financial assertions and be separately scoped.
- Existing GB-01 acceptance and unaffected GB-02 normalization, monetary validation, deletion/refund and payment algorithm evidence are reused. No later-phase requirement was pulled forward; no source correction or additional architecture was introduced by this review.

### Checkpoint and approval gate

Reverified the protected accepted GB-01 ZIP against all 23 manifest entries with zero discrepancies. Current overlapping files contain later work and must not be staged as GB-01-only. No staging, reset, commit, push or source modifications performed. Only this review report updated; git diff --check passed.

**GB-02 PASS recommended. GB-03 is ready for explicit human authorization. Stop here until that gate is approved.**
