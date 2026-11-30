# GB-03 implementation candidate

Prepared 2026-11-30 (Asia/Saigon). **Recommendation: PASS candidate for independent GB-03 review**, subject to final evidence footer below. No public standalone activation, commit, production migration, GB-03R or GB-04 execution.

## 1. Baseline and scope

Started on `feat/ai-interface`, HEAD `90af7f12f695619a3fe3ac4efcc3cc4ef0d1fe5e` (accepted GB-02), parent accepted GB-01 `949cb402b078d79f5cac19d3d6eec4362d474d0a`. Read complete 17-section GB-03 task contract; missing-contract blocker resolved in handoff. Canonical Domain/TD/IP v1.1 remain authoritative. No repeated architecture planning or acceptance checkpoint work.

Pre-existing SecurityConfig bytes preserved: SHA256 `9D8D49ED46DCF33D92FB047C86E1FF30368F150F887478793ECFB297A7B0B177`. Existing handoff/task contract and user changes preserved. No frontend, dependencies or development/production configuration changes. V1-V17 unchanged; no index/commit/push operations.

## 2. Schema slice: M3 is V18

`V18__canonical_group_settlement_scope.sql` adds required INTEGER group scope to event_expense_splits and debt_offset_proposals, permits null Trip for standalone, adds direct group and composite Trip/group FKs and group indexes. Backfill uses each row's own stored Trip, including retired/resolved history, never the parent's current group.

Preflight reports IDs for unmappable split/proposal, active split mismatch and cross-scope proposal allocation. Negative debt/count raises an integrity exception. No inferred repair, copied payment records, fingerprint rewrite or wallet arithmetic in triggers. Existing audit USER triggers are disabled only during the locked transactional backfill and immediately re-enabled so split/proposal timestamps remain byte-equivalent. Failure rolls back the entire migration.

Deferred constraint triggers inspect the affected expense/split/proposal identities on child and parent changes; active splits require a nondeleted parent with matching canonical group. Proposal allocations require the same historical group even for retired splits. Provenance trigger forbids changing split/proposal group/Trip or a split's transaction identity. Retirement still happens before association mutation. Transactions.trip_id and valid Event mirrors remain.

Canonical group_debt_balances retains V12 numeric preaggregation of payments/count and APPLIED offsets per split. Event view becomes a projection with unchanged column order/types. Retired/deleted/self/zero shares excluded. financial_data_review now detects unallocated shared expenses using canonical scope; legacy issue label retained for compatibility.

## 3. Allocation and transaction slice

TransactionScopeNormalizer admits standalone only through capability; server derives Event mirror. Stored-state revalidation is separate from client omission/null semantics, so a server-normalized standalone pair is not confused with explicit conflicting request fields. TransactionService remains the sole writer for personal/Event/standalone create/update/attach/detach/delete, wallet deltas and alerts enqueue. Event/group adapters delegate this writer.

EventExpenseAllocationService now uses group membership and group debt checks, persists group provenance on every new split, retains equal/manual exact-sum rules, recorder/payer checks and settled guards. Explicit scope changes retire old splits, keep zero wallet delta, then allocate the destination. Group-only changes are considered even when both Trip IDs are null. Shared delete stays active OWNER-only/refunds payer; archived and disabled standalone writes reject.

Same-scope attach is a no-op after complete locks/authorization/revalidation, including paid expenses. Route-specific Event/group detach validates expected source against refreshed locked entity. Generic null-scope update keeps prior meaning. Existing category/wallet checks and personal analytics remain.

## 4. Debt, payments, offsets and replay

DebtBalance adds groupBudgetId and nullable Integer eventId. DebtQueryService reads canonical view; Event methods translate Event to group, own list includes standalone, group member reads combine row selection with active-membership or own-party predicate in one SQL statement. Existing Event authorized read semantics retained.

MemberPaymentService uses canonical guard and locks debt split before wallets. Existing whole-VND arithmetic, request-key uniqueness, fingerprint concatenation, receipt shape, installment rules, routing/obligation versions, two notifications and atomic rollback remain. No group field added to payment fingerprints.

DebtOffsetService adds nullable Event/group proposal fields and canonical list/preview/propose methods; Event methods are adapters. Preview ordering/exact plan equality, allocation/version checks and role-based resolve stay shared. Scope is compared canonically on replay; stored exact plan must match. Archived groups reject new proposals, historical replay precedes that rejection. Resolve locks proposal/splits before balances; offset moves no wallet money.

`GroupSettlementMigrationPostgresTest.historicalReceiptConsentAndProvenanceSurviveM3AndReplay` creates a V17 fixture with a partial paid obligation, exact historical body/key/fingerprint, pending proposal, balanced APPLIED allocations, retired split on moved parent, pending proposal referencing retired history and legacy settlement. Exact pre-existing split/proposal/payment/wallet/allocation rows (excluding only new columns) and Event debt-view rows compare equal after actual V18. New service replay returns original receipt without balances/versions/notifications/receipt changes. Original pending proposal key/expectedPlan replays under transaction and retains ID/allocations/status.

## 5. Lifecycle and APIs

Common GroupFinancialLifecycle checks actual nonzero remaining obligations and stales pending proposals with durable per-party notifications, under held canonical guard locks. Standalone archive calls it; Event archive calls it before marking Trip/group archived atomically. Archive never moves wallet money; repeat standalone archive has no duplicate effects. Linked group direct archive remains EVENT_ARCHIVE_REQUIRED. Auth closure/eligibility uses canonical debt; closure discovers standalone groups/history, retains account ownership restrictions and stales proposals as before. Wallet archive eligibility now sees canonical receiving debts too.

New GroupFinancialController provides group debts, summary, member summary, splits and proposal list/preview/create. Global payment/receipt/receiving-wallet/offset-resolve APIs retained. GroupBudgetService transaction list/association maps existing TransactionDto. GroupFinancialReadService computes summary/member summary in one REPEATABLE_READ snapshot; Event member summaries delegate it rather than maintain a separate calculation. Tracking-only limit/remaining null; outstanding counted once, payments/offsets not spending; legacy unallocated rows identified. No foreign wallet balances.

Both FE/BE contracts updated for nullable Event IDs, group ID namespace, exact routes/DTOs, same-scope no-op, stale-source errors, archive/consent, refresh and immutable retry journals. Scoped financial error handler returns status/code/message; legacy global/security boundary shapes preserved.

## 6. Locking inventory

FinancialMutationGuard is generalized, not replaced. Scope discovery includes sorted users, canonical source/target groups, linked Events and historical participants. Locks users -> groups -> Trips, rediscovery rejects expansion, then transactions -> proposals -> splits; services acquire wallets last. Personal operations still lock actor and expense/wallet as appropriate; direct transfers users then wallets. Actor status checked after guard. Existing JPA expense refresh retained. Group metadata/closure and financial writers use the same scope order.

For simplicity the guard locks transaction/proposal/split rows within the discovered groups in ID order. This is bounded to the affected groups, not a global lock; it preserves one ordering for nested writers. Group row already serializes business writes. Large-group cost/EXPLAIN/load evidence is not claimed and stays a release-scale risk. Nested calls reuse held groups/users; new uncommitted rows have no external contenders.

Deterministic evidence: retained GB-02 payment-first/move-first test joins both outcomes and checks wallets/splits/debt/receipt/notifications/replay, with pg_blocking_pids. New standalone archive-first/expense-first test holds ordered users, observes actual DB lock wait, commits winner then checks loser rejection, scope, wallets, receipt/notification absence. Existing closure/add/rejoin/transfer and simultaneous payment/offset suites pass under canonical guard. Closure fixture was adjusted to prelock all users in ascending order rather than manually hold only a higher-ID target before canonical discovery; outcomes/assertions were not weakened.

## 7. Validation map

- Empty migration V1-V18: fresh gb03 test databases during slice runs.
- M3 upgrade/provenance/legacy/receipt+proposal replay: GroupSettlementMigrationPostgresTest positive fixture, exact row and debt comparisons.
- M3 failure: inconsistentActiveScopeFailsWithoutPartialSchemaChanges; raw financial rows, columns and constraints unchanged, new split group column absent, no V18 history row.
- Deferred checks: GroupSettlementPostgresTest parent scope/deletion and child split/offset cross-group writes roll back; retired provenance cannot be reassigned. Valid move retires original splits and creates target shares.
- Standalone allocations/payment: equal/manual, retired history, 20k+10k+20k installments, invalid third partial, 40000.9 HTTP 400 with snapshot equality, paid/offset mutation denial, wallet balances, own historical debt/receipt after departure and archive.
- Offset/archive: reciprocal net-zero blocks archive, bad exact consent has zero effects, APPLIED offset leaves wallets unchanged; pending plan becomes STALE after actual debts paid/archive, repeat archive stable and historical proposal replay available.
- HTTP: standalone group summary/member/debt/split fields and outsider code; retained real-filter group/Event parity, permissions, stale route, capability-off POST/PUT and standalone financial route denial.
- Shared payment/offset robustness: 28 MemberPaymentPostgresTest cases exercise notification database failure rollback, installment/version/routing conflicts, equal total/different allocation consent, roles, simultaneous payments/offsets, closure/history and wallet deletion/refund.
- Personal/AI compatibility: TransactionWalletAnalyticsTest plus AiAgentWorkflowTest and AgentMoneyValidationTest. The old wallet unit fixture lacked findById stub for the existing delete convenience method; added it while keeping both wallet assertions. DebtReadModelPostgresTest constructor compile fixture updated for additive group ID (that legacy suite is compiled, not executed against its hardcoded DB).

## 8. Environment, commands and retained evidence

Docker execution authorized; Maven not installed on host. Maven cache image bb-gb01-maven-cache-v2 (Java17/Maven3.9.6), PostgreSQL16.15 bb-gb01-postgres, no host port bindings. Dedicated databases gb03_test (initial slice), gb03_v2 (revised candidate), gb03_v3 (final). No development/production data. Readonly source bind copied to /work before builds; simulated AI/push, schedulers off. Only GroupSettlementPostgresTest enables standalone capability via test properties; public default remains false.

```powershell
docker inspect bb-gb01-postgres --format '{{.Config.Image}} {{json .HostConfig.PortBindings}}'
docker start bb-gb01-postgres
docker exec bb-gb01-postgres createdb -U bb_test gb03_v3
docker run --name bb-gb03-final --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -w /work -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb03_v3 -e BB_ACCEPTANCE_DB_URL=jdbc:postgresql://localhost:5432/gb03_v3 bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && mvn -B -Dtest=GroupSettlementPostgresTest,GroupSettlementMigrationPostgresTest,GroupScopeMigrationPostgresTest,GroupTransactionScopePostgresTest,GroupBudgetManagementPostgresTest,GroupBudgetRemediationPostgresTest,GroupMetadataMigrationPostgresTest,GroupScopeRemediationPostgresTest,MemberPaymentPostgresTest,GroupExpensePostgresAcceptanceTest,AiAgentWorkflowTest,TransactionWalletAnalyticsTest,AgentMoneyValidationTest test'
docker start -a bb-gb03-final
```

Slice logs include an initial missing additive constructor argument, stale view-name barrier, missing joined_at fixture, fixture prelocking inversion, snapshot ordering against a composite-key table, and old personal mock stub. Each was inspected; tests retained valid financial assertions. Earlier first/prefinal failures retained separately, not called PASS. Earlier 36-, 68- and 71-test successful runs are intermediate evidence, not final source evidence. Final results/source equality are recorded below.

## 9. Changed files and limitations

Production: new V18; EventExpenseSplitEntity/AllocationService; GroupFinancialCapability; TransactionScopeNormalizer/TransactionService; DebtBalance/Query/Offset/MemberPaymentService; FinancialMutationGuard; GroupBudgetService/ExceptionHandler, TripService; new GroupFinancialController/ReadService/Lifecycle; AuthService and WalletService canonical obligation queries. Tests: new GroupSettlementPostgresTest and GroupSettlementMigrationPostgresTest; targeted fixture/barrier changes in GroupBudgetRemediationPostgresTest, MemberPaymentPostgresTest, DebtReadModelPostgresTest and TransactionWalletAnalyticsTest. Docs: contracts, handoff, this report, execution note. Supplied task contract preserved.

Known limits: no production-scale migration/restore, exhaustive race proof, browser/client nullable-ID validation or live AI/provider evidence. Replay fixture reconstructs exact V17 fingerprint strings and durable rows; it is not a restored production snapshot. Historical positive fixture is bounded, not a claim that all existing data is reconciled. Split/proposal consistency checks contain no financial arithmetic; business financial invariants continue in services.

Raw SQL Trip hard-delete limitation remains documented for GB-05; no new hard-delete writer. Pre-existing SecurityConfig release-security concern remains untouched. Group summary uses per-member queries (bounded existing unpaginated style); optimize only with measured scale evidence. Future tasks: separate GB-03R mirror review, GB-04 full alert/worker lifecycle, GB-05 independent backend/release acceptance, GB-06 frontend compatibility. No standalone public activation follows a test pass.

**Stop at independent GB-03 review gate.**

## 10. Final verified evidence

Final run ended 2026-11-30 11:24:53 UTC / 18:24:53 Asia/Saigon. BUILD SUCCESS. Independently summed final XML: **72 tests, zero failures/errors/skips**.

| Suite | Tests | Failures | Errors | Skips |
|---|---:|---:|---:|---:|
| AgentMoneyValidationTest | 1 | 0 | 0 | 0 |
| AiAgentWorkflowTest | 4 | 0 | 0 | 0 |
| GroupBudgetManagementPostgresTest | 9 | 0 | 0 | 0 |
| GroupBudgetRemediationPostgresTest | 6 | 0 | 0 | 0 |
| GroupExpensePostgresAcceptanceTest | 2 | 0 | 0 | 0 |
| GroupMetadataMigrationPostgresTest | 2 | 0 | 0 | 0 |
| GroupScopeMigrationPostgresTest | 2 | 0 | 0 | 0 |
| GroupScopeRemediationPostgresTest | 5 | 0 | 0 | 0 |
| GroupSettlementMigrationPostgresTest | 2 | 0 | 0 | 0 |
| GroupSettlementPostgresTest | 6 | 0 | 0 | 0 |
| GroupTransactionScopePostgresTest | 3 | 0 | 0 | 0 |
| MemberPaymentPostgresTest | 28 | 0 | 0 | 0 |
| TransactionWalletAnalyticsTest | 2 | 0 | 0 | 0 |

Final manifest `backend/target/gb03-source-hashes.json` SHA256: `2fce419f088f32aa8b5706fa05f5aa99ed32d22615d232b8106bb838f4e153cb`. Current backend/src and copied `/work/src` in `backend/target/gb03-tested-src` match every entry: **zero mismatches**. V1-V17 and SecurityConfig bytes match starting snapshot. Evidence paths: `backend/target/gb03-final-reports`, `gb03-final.log` (accumulated executions; use final footer/XML), `gb03-first-reports`, `gb03-first.log`, `gb03-prefinal-reports`, `gb03-prefinal.log`. No application/test source change after final run. Test DB stopped after evidence collection.

Independent review should inspect exact migration preflight/deferred/provenance checks, guard scope discovery and group-wide lower-order locking, Event adapter compatibility and canonical summary semantics. Runtime evidence proves the recorded schedules and bounded fixtures; it does not establish exhaustive race/production-scale behavior. **PASS candidate recommended for independent review; no automatic acceptance or later-phase execution.**

Final diff review explicitly added historical actual payers and proposal parties to canonical user discovery, avoiding reliance on membership retention as the only source. Full 72-test command passed again on this final source; copied tested source equality rechecked with zero mismatches.
