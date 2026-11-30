# GB-02.1 targeted financial scope remediation

Date: 2026-11-30, Asia/Saigon. **Recommendation: PASS implementation candidate, subject to independent closure review and human approval.** GB-03 and GB-03R remain outside authorization.

## Baseline and protected work

Branch `feat/ai-interface`, HEAD `a1c0a3b7f1a4e3ea12c2941fc92975b5eac10a7c`. Baseline is the reviewed GB-02 source manifest SHA256 `6b78b7ed7c5af41bde592c32a8c85dfeb9af490499a9b1cc1f93ece113794f8f`. Reviewed GB-02 findings and relevant approved Domain/TD/IP v1.1 contracts. Root AGENTS.md applies. Existing worktree changes preserved; no stage/commit/reset/clean/push.

The 23 accepted GB-01 archive entries still match their manifest under `review-evidence/gb01-accepted/`. The independent failing probe and its original reports remain in `backend/target`; they were not overwritten. SecurityConfig SHA256 remains `9D8D49ED46DCF33D92FB047C86E1FF30368F150F887478793ECFB297A7B0B177`. V1-V17 migration bytes, dependency configuration and frontend are unchanged. No new migration or financial activation.

## Resolution and evidence matrix

| Contract | Change and test | Result |
|---|---|---|
| R1 / F1 | Shared `TransactionService.mutateTransaction` receives attach-only intent. Under existing locks, refresh, recorder authorization, active source membership/archive validation and destination revalidation, same-scope attach returns without editable/payment rejection or allocation/wallet/queue writes. Explicit PUT allocation edits and actual moves still use the existing writer. | PASS |
| R1 preservation | `GroupScopeRemediationPostgresTest.sameScopeHttpAttachPreservesManualPaidAndPendingConsent`: manual 10000/30000 expense, explicit allocation edit creates retired history, reciprocal expense and pending offset. POST Event/Trip/group attach both before and after actual partial debt payment. Exact full durable snapshots before/after include transactions, splits, wallets, payments, notifications, proposals, allocations and both alert queues. Also outsider and closed-account denial. | PASS |
| R2 / F2 | Expected source Event travels into the common writer and is checked against refreshed locked expense before retirement. Stale route returns 409 `FINANCIAL_SCOPE_CHANGED`. Global explicit-null update still has no route-specific precondition. No new or late locks. | PASS |
| R2 race | `staleDetachAfterDiscoveryCannotMutateDestination`: pause detach at guard entry after pre-resolution saw A; second transaction commits A->B; resume detach. It fails exact conflict; complete durable snapshot after B's move is unchanged. Event/group numeric IDs deliberately differ. Real HTTP wrong-group route also checks 409/code and unchanged snapshot. | PASS |
| R3 migration | Extended `GroupScopeMigrationPostgresTest.m2BackfillsLiveAndDeletedWithoutFinancialChanges`: two linked groups; moved transaction with retired old-Event allocation and active 100 VND unpaid obligation in current Event; live/deleted/personal rows. Exact transaction financial fields, full wallets/splits, Event totals and debt-view rows preserved V16->V17. Group derives from current stored Trip. | PASS |
| R3 constraints/failure | Same migration test exercises valid personal/Event INSERT, missing/mismatched mirror INSERT denial, referenced Trip/group-pair update denial and referenced group deletion denial. `corruptV16ScopeStopsV17WithoutPartialChanges` bypasses only the old transaction->Trip FK in an isolated V16 schema, inserts unmappable scope, then runs actual Flyway V17. Columns, constraints, transaction triggers and raw transaction rows remain exactly unchanged; no version 17 history row. | PASS |
| R3 HTTP | `realFilterAdapterMatrixAndParity`: real bearer filter, distinct Event/group IDs, own attach/detach, member list, outsider/former denial, another recorder's mutation denial, wrong-source 409, standalone GET/POST/DELETE 409, archived GET/POST/DELETE 404; full snapshot equality on rejected mutations. Canonical/legacy JSON lists match. | PASS |
| R4 payment first | `paymentFirstAndMoveFirstSerializeWithExactSideEffects`: outer transaction holds actual serialization locks, competing operation waits in PostgreSQL (wait_event_type=Lock plus nonempty pg_blocking_pids). Payment commits; move rejects with paid/offset restriction. Original scope/split identities/shares retained; exactly one receipt/count and two notifications; source/target 80000/80000; debt remaining zero. Exact snapshot unchanged by original-key replay. | PASS |
| R4 move first | Same method's second schedule: move commits while payment waits, old splits retire and new target self-funded split exists. Waiting payment fails `Debt not found` after reread. Source/target 100000/60000 (target includes original expense debit only), no receipt or payment notifications; old debt absent. Both futures joined. | PASS |
| P2 DTO | Canonical group list/attach maps existing TransactionDto; transient allocation request fields excluded. HTTP JSON equals legacy Event DTO list. | PASS |
| P2 read consistency | New native `TransactionRepository.findAuthorizedByGroup` combines active membership/account and live expense selection in one PostgreSQL statement snapshot. TripService uses it; GroupBudget adapter delegates that same path. Existing early access checks retain usual forbidden responses. | PASS |
| P2 departure race | `departureBetweenAccessCheckAndExpenseQueryDoesNotLeakLaterRows`: test-only invocation interceptor pauses actual repository query after access checks; another transaction commits departure and a new expense; resumed real query returns no rows. Both Event and outer GroupBudget transaction paths covered. The interceptor proceeds into the real Spring Data query and is removed in finally. | PASS |

The R2 race uses two connections and latches rather than sleep scheduling. R4 uses a transaction-held lock plus observable lock-wait polling before the first business mutation, then joins the blocked operation. These prove the two specified schedules, not all possible interleavings.

## Changed files relative to reviewed GB-02

Production:

- `transaction/TransactionService.java`: common intent/precondition orchestration; no duplicated expense engine.
- `transaction/TransactionRepository.java`: authorized single-statement expense read.
- `event/TripService.java`: use authorized canonical group expense query.
- `event/GroupBudgetService.java`: map list/association response to TransactionDto.
- `common/exception/GlobalExceptionHandler.java`: stable FINANCIAL_SCOPE_CHANGED code for ResponseStatusException.

Tests: extended `event/GroupScopeMigrationPostgresTest.java`; new `event/GroupScopeRemediationPostgresTest.java` (five tests, containing both ordered payment races and both read-entry-point schedules).

Docs: general `FRONTEND-BACKEND-CONTRACT.md` adds exact no-op, stale-source, DTO, refresh and departure-read semantics; this report; implementation plan execution note. Domain Contract and Technical Design unchanged.

## Reproduction, review and runtime

The independent probe previously demonstrated 10000/30000 being replaced with 20000/20000 on repeat attach. That assertion is now persistent coverage through all three HTTP route families. The mutation helper was reviewed for ordering: source check and no-op precede any editable/retirement/wallet/enqueue operation; after-lock validation remains present. No payment arithmetic, fingerprint, installment or offset algorithm changed.

Docker: Java 17.0.11, Maven 3.9.6 cache image `bb-gb01-maven-cache-v2`, PostgreSQL 16.15 `bb-gb01-postgres`, isolated `gb02_test` and unique Flyway fixture schemas. No host Maven, dev/production DB or live external provider. AI/push simulated and worker schedulers disabled.

Exact commands:

```powershell
docker start bb-gb01-postgres
docker run --name bb-gb021-acceptance --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -w /work -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb02_test -e BB_ACCEPTANCE_DB_URL=jdbc:postgresql://localhost:5432/gb02_test bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && mvn -B -Dtest=GroupScopeRemediationPostgresTest,GroupScopeMigrationPostgresTest,GroupTransactionScopePostgresTest,GroupBudgetManagementPostgresTest,GroupBudgetRemediationPostgresTest,GroupMetadataMigrationPostgresTest,MemberPaymentPostgresTest,GroupExpensePostgresAcceptanceTest,AiAgentWorkflowTest test'
docker start -a bb-gb021-acceptance
docker cp bb-gb021-acceptance:/work/target/surefire-reports backend/target/gb021-final-reports
docker cp bb-gb021-acceptance:/work/src backend/target/gb021-tested-src
docker logs bb-gb021-acceptance 2>&1 | Out-File -Encoding utf8 backend/target/gb021-tests.log
docker stop bb-gb01-postgres
```

The container copies current source into `/work` each run; it does not build into the bind-mounted Windows source. Tests ran sequentially against the dedicated test DB; migration fixtures use unique schemas.

Final result: **61 tests, 0 failures, 0 errors, 0 skips; BUILD SUCCESS**. Breakdown: management 9, prior remediation 6, M1 migration 2, M2 migration 2, new scope remediation 5, existing scope 3, member payment 28, Event financial 2, AI workflow 4. Final XML is authoritative; accumulated logs also retain earlier failing executions.

First new-test run: 61 tests, 1 failure/1 error. Test-only assumptions were corrected: an interface spy could not call the real query; the new raw Trip-delete assertion incorrectly assumed the legacy SET NULL FK had been replaced. Second run had only the query-spy harness error. Replaced that harness with a Spring invocation interceptor that proceeds normally. Next run passed 61/61. Added explicit retired-history and receipt-count assertions, then ran final 61/61 again. Existing valid financial assertions were preserved. Original failed reports: `backend/target/gb021-first-reports`; first log: `gb021-first.log`; accumulated runs: `gb021-tests.log`.

Migration before/after oracles are exact test comparisons; fixture snapshots are printed in the final migration XML system-out/log under `M2 preservation snapshots`. Negative V17 rollback logs are expected and belong to a passing negative test. Concurrency stdout includes two `Verified PostgreSQL blocking` markers per successful run. Final copied source and manifest permit independent freshness verification.

## Limits and decision

- Legacy raw SQL DELETE of a Trip can still invoke its old transaction FK's ON DELETE SET NULL. The composite FK does not promise to block that path after the old FK clears the Trip column; the new test initially exposed that mistaken assumption. No application writer in this phase hard-deletes Trip (archive is used); attaching/detaching group-to-Event is also prohibited. V17 was not changed to add an unapproved parent lifecycle policy. This remains an explicit direct-SQL integrity limitation for release/DB-operator review; it is not evidence that the permitted archive/mutation APIs corrupt scope. Referenced parent-pair UPDATE and group deletion denial are tested.
- No exhaustive race schedules, production-scale migration, full M3 receipt/proposal replay, frontend/browser or live AI-provider verification claimed. Full restored-data and operational release evidence stays GB-05; M3/standalone finance and GB-03R are deferred.
- The final authorized query can return [] if departure committed after the earlier access check; it returns no later unauthorized expenses. It deliberately adds no broad read locks or transaction framework.

Recommend **PASS for GB-02.1 closure review**. GB-01 remains accepted; human acceptance of GB-02 and explicit authorization are required before GB-03. No automatic progression or commit.

## Final source verification

Final `backend/target/gb021-source-hashes.json` SHA256: `ac29a9282941dc8eca217627d4ba30a92b428e5a3028da09dd50ddd514afe3ee`. Every current backend/src file matches `/work/src` copied to `backend/target/gb021-tested-src`: zero mismatches. Final execution ended 2026-11-30 09:35:13 UTC / 16:35:13 Asia/Saigon. Final XML totals independently summed to 61/0/0/0. No application or test source changes after this run. `git diff --check` passed.
