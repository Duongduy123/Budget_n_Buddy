# GB-03 independent architecture and financial integrity review

Reviewed 2026-11-30, Asia/Saigon. **Verdict: FAIL acceptance — targeted remediation required.** The common financial engine is substantially implemented and the reported 72-test run is genuine and source-matched. One financial-summary regression and one mandatory historical-fixture evidence gap remain. No confirmed P0 defect was found. This review does not authorize checkpointing an accepted GB-03, GB-03R, GB-04 or public standalone activation.

## 1. Reviewed snapshot and actual delta

- Branch `feat/ai-interface`; HEAD `90af7f12f695619a3fe3ac4efcc3cc4ef0d1fe5e`, accepted GB-02. Index empty. No commit, restore, reset or staging performed.
- Reviewed tracked changes **and all new GB-03 source/test files**, not only the implementation report. There are 15 modified production Java files, three new production Java files, V18, four modified tests and two new tests. Contracts/implementation-plan changes and untracked handoff/task/implementation reports were also read. Pre-existing SecurityConfig is excluded from the GB-03 change assessment.
- Final manifest: `backend/target/gb03-source-hashes.json`, SHA256 `2fce419f088f32aa8b5706fa05f5aa99ed32d22615d232b8106bb838f4e153cb`.
- All **269** manifest entries match both current `backend/src` and `backend/target/gb03-tested-src`; current source also has 269 files. Zero mismatches, including test sources. Independent probe containers used the same application source; their additional probe classes live only in copied container source and ignored `backend/target/gb03-review`.
- All 17 historical migrations match `gb03-baseline-hashes.json`; no V1–V17 Git diff. SecurityConfig SHA256 remains `9d8d49ed46dcf33d92fb047c86e1ff30368f150f887478793ecfb297a7b0b177`.
- Final retained XML: 13 suites, **72 tests, 0 failures, 0 errors, 0 skips**. Final log footer: `BUILD SUCCESS`, `2026-11-30T11:24:53Z` / 18:24:53 local. Earlier failed and successful runs in the accumulated log are not counted as final evidence.
- `git diff --check` passes. Review adds this report and ignored probe/evidence files only; application, repository tests, migrations, frontend and SecurityConfig were not edited.

## 2. Architecture compliance

The candidate follows the approved central design: GroupBudget is canonical; Event/Trip remains a compatibility context; transaction Trip mirrors remain; one TransactionService/allocation writer, one debt view, one payment/offset engine. No synthetic Trip, second ledger, duplicated payment arithmetic, dependency or public activation was introduced.

M3 is V18. Metadata/ownership remain GB-01 behavior, including role-derived owner flags. Group-only moves now compare group IDs even when both Trip IDs are null. Event adapters retain their ID namespace. A new group read service is reused by Event member summaries; **that replacement loses an existing historical-participant fallback (R1)**.

The architecture is acceptable in direction, but full compliance cannot be signed off until R1/R2 are closed. The audit-trigger policy discrepancy is recorded separately in section 4 rather than silently treating it as compliant.

## 3. Acceptance evidence matrix

`Retained` means source/assertions and the final 72-test XML/log were verified, not that the suite was rerun in this review. `Probe` means executed independently during this review. Status is bounded to the stated assertion.

| Requirement | Implementation | Test/method and actual oracle | Evidence / result |
|---|---|---|---|
| Empty PostgreSQL migration through M3 | V18 and Flyway | Independent `Gb03IndependentReviewTest` context starts on fresh `gb03_review`; Flyway applies V1–V18 | Probe PASS |
| Historical split/proposal backfill and retained provenance | V18 own-Trip joins; immutable provenance triggers | `GroupSettlementMigrationPostgresTest.historicalReceiptConsentAndProvenanceSurviveM3AndReplay`: exact old split/proposal/payment/wallet/allocation rows excluding only new group column; retired split keeps old group | Retained PASS for row preservation; valid-history qualification R2 |
| Historical Event debt-view equality | Canonical view and Event projection | Same migration test compares all Event view rows before/after | Retained PASS on supplied fixture, R2 limits representativeness |
| Exact historical payment/proposal replay from valid V17 behavior | MemberPaymentService/DebtOffsetService | Migration test returns original receipt/proposal and unchanged rows, but constructs an invalid/incomplete V17 execution fixture | **FAIL acceptance evidence, R2** |
| Invalid active scope preflight | V18 preflight | `inconsistentActiveScopeFailsWithoutPartialSchemaChanges`: rows, columns, constraints unchanged, no new group column/V18 history | Retained PASS; error occurs before DDL |
| Rollback after schema changes/backfill | Transactional Flyway migration | `Gb03MigrationRollbackReviewTest.failedViewCreationRollsBackColumnsConstraintsTriggersAndBackfill`: inject late view-name collision; compare exact columns, constraints, triggers, split/wallet rows and V18 history | Probe PASS |
| Deferred child/parent scope and immutable history | V18 constraint/provenance triggers | `GroupSettlementPostgresTest.deferredParentScopeConstraintRollsBackAndRetiredProvenanceCannotChange`, `deferredOffsetAndChildScopeChecksRejectCrossGroupRows`: rejected parent reassociation/soft-delete, foreign split/allocation; whole financial snapshot unchanged; legal move retains old splits | Retained PASS |
| Equal/manual whole-VND allocations | EventExpenseAllocationService | `GroupExpensePostgresAcceptanceTest.fourAccountsShareRemainderSettleReloadAndRetainHistory`: 100001 -> 25001+25000+25000+25000; `invalidManualAllocationRollsBackTheExpenseAndWallet`; standalone allocation test | Retained PASS |
| Standalone-to-standalone move; zero wallet delta on association | TransactionService/normalizer | New parent-scope test asserts null-Trip group move and retained old group; `GroupTransactionScopePostgresTest.normalizedEventScopesAndMovesPreserveHistoryAndWallet` asserts Event/personal moves and unchanged balance | Retained PASS for these paths; not every Cartesian combination was run |
| Same-scope attach including paid/manual/pending consent | Common mutateTransaction | `GroupScopeRemediationPostgresTest.sameScopeHttpAttachPreservesManualPaidAndPendingConsent`: exact financial snapshot, unchanged pending proposal across aliases | Retained PASS |
| Expected source under lock, omitted/null inputs | Common mutateTransaction/normalizer | `staleDetachAfterDiscoveryCannotMutateDestination`: resumed stale request gets FINANCIAL_SCOPE_CHANGED and identical snapshot; scope tests cover retained/explicit-null/conflicting inputs | Retained PASS |
| Debt equation, no JOIN multiplication | group_debt_balances, DebtBalance | Independent `multiplePaymentsAndAppliedOffsetsArePreaggregatedAndEventTotalsStayCompatible`: one 100000 debt with two payments/two applied offsets -> paid 20000, offset 20000, remaining 60000, count 2, version 4 | Probe PASS |
| Partial/three-payment rule, replay, invalid routing/funds | MemberPaymentService | `debtCanBePaidInThreeInstallmentsWithLastPaymentClearingRemainder`, `invalidSourceFundsAndStaleDestinationOrVersionHaveNoSideEffects`; standalone 20000+10000+20000; invalid third partial rejected | Retained PASS |
| Fractional VND rejection | WholeVndDeserializer/HTTP | Standalone payment test sends 40000.9 -> 400 and exact financial snapshot equality | Retained PASS |
| Atomic wallet/receipt/version/notification changes | MemberPaymentService | `notificationDatabaseFailureRollsBackBothWalletsReceiptAndDebt`, duplicate-key/concurrent request tests; both wallet balances and notifications asserted | Retained PASS |
| Exact bilateral consent / route independent of obligation version | DebtOffsetService/receiving route version | `unchangedOffsetTotalWithChangedAllocationsRequiresNewConsent`, `changedOffsetAmountRequiresNewConsentWithoutCreatingAnything`, `routingChangesInvalidateOldPaymentsButPreserveOffsetConsent`, reject/cancel roles | Retained PASS; X/Y wallets precede old token snapshot |
| Offsets never move wallets | DebtOffsetService | Existing bilateral tests; independent mixed-ledger probe compares each wallet row before/after each APPLIED offset | Retained + probe PASS |
| Former-member own access / departure during read | DebtQueryService SQL predicates | `departureAndNewDebtBetweenAuthorizationAndReadDoNotLeakDebt`: pause reader, departure/new debt commit, only old own debt returned; standalone former-member/receipt test; summary outsider HTTP 403 | Retained PASS |
| Membership/owner consistency | GroupBudgetService/TripService/role DTO | Nine management tests, particularly `membershipOwnershipJsonAcrossStandaloneAndEventRoutes`, `dtoCannotRetainContradictoryOwnerFlag`, concurrent transfer test | Retained PASS, accepted evidence reused |
| Real security filters | Existing authentication/filter and scoped controllers | `GroupBudgetRemediationPostgresTest.realFilterAndRoleBoundary`, `fullFilterCookieAndErrorBoundaries`: bearer and persisted JDBC session, outsider/member/closed-user denial | Retained PASS; not a new CSRF review |
| Actual debt blocks archive, including net-zero reciprocal | GroupFinancialLifecycle | `reciprocalNetZeroBlocksArchiveAndExactOffsetConsentSurvivesHistory`; pending-consent archive test | Retained PASS |
| Event/group archive, proposal history and notifications | TripService + common lifecycle | Existing Event archive test asserts Trip archive and debt/receipt preservation; new standalone archive test asserts STALE, three proposal notifications total, replay, repeated archive snapshot equality | PASS for stated tests; paired Event/group write is source-verified, no dedicated injected Event second-write failure test |
| Account closure / receiving wallet protection | Guard/AuthService/WalletService | Closure tests assert debt blocks, soft-close keeps receipts/balances, pending proposals stale and notified; wallet archive test; canonical receiving-debt query inspected | Retained PASS for executed cases; standalone receiving-wallet archive-specific case not separately executed |
| Consistent summary snapshots | GroupFinancialReadService and outer TripService RR | Both public entry points start RR; normal mixed-ledger summary fields independently asserted | Source + probe PASS for snapshot design/normal arithmetic; **historical participant case FAIL R1** |
| Capability OFF including recovery after use | Normalizer + common writer | Existing off POST/PUT/association tests; independent `disabledCapabilityRejectsExpenseMutationsButAllowsExistingDebtRecovery`: six mutation attempts fail with identical financial state; existing list/debt/payment/replay works | Retained + probe PASS for stated entry points |
| Personal/AI/Event regression | Shared writer/unchanged AI path | AiAgentWorkflowTest 4, AgentMoneyValidationTest 1, TransactionWalletAnalyticsTest 2; Event expense/scope suites above | Retained PASS |

GB-04 alerts/worker lifecycle, production activation, GB-03R mirror-removal investigation and GB-06 browser integration are not GB-03 acceptance additions.

## 4. Migration and constraint assessment

V18 maps every split/proposal from its **own stored Trip**. Retired splits may disagree with their moved parent's current group; this is deliberately preserved. Required INTEGER group FKs, nullable Trip fields, composite Trip/group FKs, indexes and immutable split transaction/group/Trip provenance are present. Receipts/request keys/fingerprints are not rewritten.

Deferred checks cover the permitted allocation insertion/retirement, transaction reassociation and soft-deletion, proposal creation/status change and allocation association paths. Parent deletion also has FK behavior; absence of a parent from an inner join is not itself universal delete protection. The known unsupported raw SQL Trip hard-delete issue remains deferred; no new hard-delete API is introduced. Composite FKs alone allow nullable split/proposal Trip mirrors; application writers derive valid Event mirrors, while transactions retain V17's stricter mirror rule.

Preflight diagnoses unmappable split/proposal IDs, active-scope mismatch and cross-group proposal allocations. The negative debt/count diagnostic is generic and omits offending debt IDs (P2 diagnostic improvement). Neither negative arithmetic nor migration side effects are silently repaired.

**Trigger safety:** at the accepted V17 schema, the affected split table has its audit USER trigger; proposals have no existing USER audit trigger. Internal FK triggers are not disabled. The ALTER/backfill/re-enable sequence runs in one Flyway transaction. Independent late-DDL failure, after those statements, restored columns, constraints, trigger definitions/enabled states and financial rows exactly; successful review DB introspection showed the audit and new scope/provenance triggers enabled. No suppressed unrelated integrity behavior was found for the known schema.

**Policy discrepancy to resolve explicitly:** Technical Design §4.4 says “Do not disable triggers to fake unchanged audit data”, whereas V18 lines 18–23 disable all USER triggers to preserve timestamps. The execution contract also asks to preserve historical timestamps. Transactional safety above is established; it does not make these instructions identical. Record a bounded decision on audit `updated_at` semantics or align the migration/comparison with the approved audit policy. Prefer a named audit-trigger operation if an exception is approved, rather than blanket USER suppression. This is recorded as a P2 design/document alignment concern, not a fabricated financial-corruption finding.

## 5. Historical provenance and replay

Source comparison against accepted GB-02 confirms that MemberPaymentService's fingerprint concatenation and hashing are unchanged. Replay is still attempted before current debt/routing eligibility and again after serialization. Offset replay compares the same parties, request key and **stored exact plan**, now using canonical group identity. A linked Event resolves unambiguously through its retained unique association.

However, the positive M3 fixture is not a faithful V17 financial execution:

- `GroupSettlementMigrationPostgresTest` line 33 hardcodes `0:0` after creating wallets on a V17 schema. V13 increments each user's route version on wallet insertion. Retained fixture SQL confirms both user route versions are **1**, with split route version **0**. Submitting that request at its construction point to accepted V17 would fail the destination check; the test inserts its receipt directly instead.
- Lines 44–45 insert an APPLIED 5000 offset but never increment either affected split's settlement version. Retained rows show versions **1/0**, including the earlier payment, while V17 resolve increments both on apply. The opposite debt is 10000 before application, so 5000 also does not match the unchanged maximum bilateral preview in this particular constructed state.
- No payment/offset notifications are created, and the test explicitly expects zero. This proves preservation of those synthetic rows, not preservation of a complete committed payment/consent transaction.

A historical `0:0` token is not inherently impossible in all older databases. The issue is this fixture's actual setup and unsupported state transitions, not the string by itself. Exact row equality and unchanged production fingerprint source remain valuable evidence. **R2 is an acceptance-fixture correction, not proof of broken production replay.**

## 6. Allocation, debt, payment and offset integrity

Allocation still validates payer=recorder, active unique participants, exact manual sum, deterministic equal remainder and settled/paid/offset immutability. Group normalization and source revalidation run through TransactionService; old allocations retire before changing group. Source and destination are locked. Wallet changes use existing delta logic; association-only changes have zero delta. Accepted same-scope no-op and route-specific detach fixes remain present and source-matched regression tests pass.

Canonical debt SQL retains V12's separate payment and APPLIED-offset aggregation before joining splits. It excludes retired/deleted/self/zero obligations and joins current parent group. Numeric-to-long conversion is exact; DebtBalance checks the equation, nonnegative amounts and installment bounds. Event projection preserves the previous column names/order; existing row equality is tested. Independent two-payment/two-offset execution additionally rules out multiplication for that concrete case.

Payment debit/credit, receipt/key, settlement version and two notifications remain one transaction. Offset resolution changes obligations and durable notifications, not wallets. No newly introduced overpayment, duplicate debit, changed fingerprint, rounding or consent bypass was confirmed in this review.

## 7. Locking and concurrency

Guard discovery now includes canonical groups, linked Trips, owners, historical membership, recorder/actual payer, split users and proposal parties. It locks users, groups, Trips in sorted order, rediscovering before locking sorted group transactions, proposals and splits. Payment/receiving-route writers explicitly lock the split before wallets. Expense JPA state is refreshed after lock. Source/target reassociation is revalidated before mutation.

The implementation does **not** maintain an explicit transaction-bound held-scope registry: nested calls repeat discovery and reacquire locks already held in the reviewed normal call graph. In create/update/move, the outer guard covers old/new groups; newly inserted rows belong to that held scope. In group-to-Event management delegation, the group and linked Event participants are already covered. No concrete new reverse-order expansion/deadlock was established from these paths. Do not interpret this as a proof for arbitrary future callers invoking several independent operations inside one transaction.

Group-wide lower-row locks simplify ordering and serialize unrelated expenses within the same group. Shared historical users also serialize operations across groups; this is not a database-global mutex. Cost at large row counts is unmeasured and remains a performance question, not a reason to demand a speculative lock redesign.

| Schedule | Actual evidence and limit |
|---|---|
| Payment-first and move-first | `GroupScopeRemediationPostgresTest.paymentFirstAndMoveFirstSerializeWithExactSideEffects`, both branches, actual `pg_blocking_pids`, joined rejection types/messages, wallets, old/new splits, receipt/replay and notification assertions. Retained PASS. |
| Standalone archive-first and expense-first | New test holds sorted users, proves DB Lock wait/blocking PID, joins loser, asserts wallet/expense/archive/receipt/notification outcome. Retained PASS. It asserts an exception exists rather than its exact domain reason; tighten when extending this test, do not describe it as an exact-error oracle. |
| Payment versus offset | Existing simultaneous test releases both through a latch, joins both, accepts only payment+STALE or offset+stale-payment rejection; checks two wallets, both debt directions, count and notifications. Retained PASS for the observed interleaving. It does not force both winner orders or prove a DB wait. |
| Duplicate/different payments and opposing transfers | Existing MemberPaymentPostgresTest concurrent methods assert bounded financial outcomes; these are simultaneous starts, not every ordered schedule. |
| Closure versus mutation/transfer/add/rejoin | Remediation test has actual DB lock waits and exact authorization/404 outcomes; ownership/name/member invariants checked. Modified fixture prelocks owner and target in ascending order instead of holding only the higher target before invoking broader guard. Assertions were not weakened. |
| Closure versus personal expense update/delete | Existing payment-suite tests coordinate at guard boundaries and check resulting balance/transaction/account state. Not evidence for every standalone membership/financial combination. |

## 8. Authorization and lifecycle

Group debts authorize/select using a single SQL statement predicate for active broad access versus former party-only access. The preliminary membership check cannot expand the subsequent data predicate. Own debts and payment/offset party history remain usable after departure. Public authentication still rejects closed actors. Broad summary/split reads use a consistent active-account/member snapshot.

Closure now discovers standalone ownership/membership/splits and uses canonical obligations; actual debt blocks closure. Wallet receiving-debt restrictions use the canonical view. Archive checks actual individual remaining obligations, so reciprocal net-zero balances cannot bypass it. Group/Trip archive and proposal STALE notifications share the enclosing transaction; direct linked-group archive remains rejected. Source confirms no wallet movement during archive.

The historical summary omission in R1 does not grant unauthorized access or delete debt; it produces an incomplete financial breakdown for authorized readers. The archived-summary status mismatch F1 does not expose data.

## 9. Capability boundary

Default remains `budgetbuddy.groups.standalone-financial-enabled=false`. No production property, environment or deployment was changed. Only isolated test configuration enables it. All existing application callers of allocation go through TransactionService; allocation is an internal collaborator, not a separate HTTP writer. No public bypass was found.

Source inspection covers create/update/delete, generic explicit-null moves, Event/group attach/detach and internal TransactionService paths. AI remains on the same existing writer/Event path. Standalone new mutations consult the normalizer/capability; Event writes do not require standalone enablement. Debt/payment/offset recovery deliberately does not consult the expense gate.

The independent disable-after-use probe rejects create, edit, detach, delete, same-scope association and group detach with unchanged financial tables; reads and one payment/replay still work. Offset recovery while disabled is source-confirmed, not a separate runtime probe here. No automatic public activation is recommended.

## 10. API and summary compatibility

DebtBalance/Proposal add `groupBudgetId` and nullable Event ID. Existing Event IDs remain actual Trip IDs. TransactionDto mapping is reused; ownership DTO role derivation is unchanged. New summary/member/split/debt/proposal endpoints use group IDs; global settlement/receipt routes remain shared. Private wallet balances are not returned by the new reads. Integer conversion rejects non-integer IDs; there is no explicit positive-ID validator on new financial controller parameters (invalid nonpositive group IDs are denied, not accepted as resources).

REPEATABLE_READ is effective at both actual summary entry points: GroupFinancialController calls the separate proxied read bean; TripService.getMemberSummaries has its own outer RR annotation before delegating. No reviewed outer READ_COMMITTED wrapper defeats it. This is source verification, not a newly executed snapshot-race test.

Normal summary arithmetic was independently checked: expenses 240000, lifetime limit 500000 -> remaining 260000; one remaining debt 60000 counted once; payer totals 200000/40000; shares 120000/120000; net balances +80000/-80000; outstanding receivable/payable 60000; payments/offsets do not alter spending. Tracking-only nulls are retained. **Historical participant parity fails R1.**

Archived/missing canonical summary currently emits 403 because resource existence/archive and authorization are conflated; declared group not-found behavior is 404. Probe confirms this F1 mismatch. New exception advice also broadly labels IllegalStateException as FINANCIAL_SCOPE_CHANGED; retain clear distinctions in future error-contract work rather than telling clients every failure is a reassociation conflict.

The legacy `DebtReadModelPostgresTest` was read, not run. Contrary to the implementation report's “hardcoded DB” characterization, it supports `BB_TEST_DB_URL` with a localhost fallback. Its SQL proposal insert now omits required group scope, and its direct soft-delete leaves active splits, which correctly violates V18. Its valid business assertions should be ported to current fixtures; blindly running it would mix fixture failures with regressions. The critical mixed payment/offset summary behavior was exercised by the independent probe above. The old Mockito EventMemberSummaryTest also needs a current collaborator fixture; it is not fresh runtime acceptance evidence.

## 11. Independent runtime verification and commands

No production/development database was used. Inspected containers: stopped `bb-gb01-postgres` (`postgres:16-alpine`, no host port bindings), stopped `bb-gb03-final` (exit 0, `bb-gb01-maven-cache-v2`). Started only the isolated PostgreSQL container and created **gb03_review**. Java 17.0.11/Maven 3.9.6 compile copied source; no host Maven installation. Simulated AI/push, schedulers off.

```powershell
docker inspect bb-gb01-postgres bb-gb03-final --format '{{.Name}} {{.Config.Image}} {{.State.Status}} {{.State.ExitCode}} {{json .HostConfig.PortBindings}}'
docker start bb-gb01-postgres
docker exec bb-gb01-postgres createdb -U bb_test gb03_review
docker run --name bb-gb03-review --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -w /work -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb03_review bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && cp /src/target/gb03-review/probes/Gb03IndependentReviewTest.java src/test/java/com/budgetbuddy/event/ && mvn -B -Dtest=Gb03IndependentReviewTest test'
docker run --name bb-gb03-review-migration --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -w /work -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb03_review bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && cp /src/target/gb03-review/probes/Gb03MigrationRollbackReviewTest.java src/test/java/com/budgetbuddy/event/ && mvn -B -Dtest=Gb03MigrationRollbackReviewTest test'
```

| New execution | Result | Footer UTC |
|---|---|---|
| Gb03IndependentReviewTest | 4 tests: **2 pass, 2 failures**, 0 errors/skips. Expected-contract assertions expose R1/F1. BUILD FAILURE, container exit 1. | 11:38:50 |
| Gb03MigrationRollbackReviewTest | **1 pass**, 0 failures/errors/skips. Injected migration error is expected and asserted. BUILD SUCCESS, container exit 0. | 11:42:00 |

New total: **5 tests, 3 pass, 2 failures, 0 errors/skips**. Do not merge this with the retained 72 PASS into a misleading all-green total.

Evidence retained under `backend/target/gb03-review/`: `probes/`, `reports/`, `probe.log`, `tested-src/`, `migration-reports/`, `migration-probe.log`, `migration-tested-src/`, `historical-fixture.txt`, `triggers.txt`. Copies taken with `docker cp <container>:/work/src/. <destination>` and corresponding `/work/target/surefire-reports/.`; full `docker logs` saved separately. Original GB-03 evidence is unchanged.

Read-only retained-fixture SQL used database `gb03_v3`, schema `m3_0f190f8f03bb4ab6a2a1abdcbdf90686` (schema printed by final positive M3 XML/log). Queried users' route versions, split settlement/route versions and proposal states; results support R2. Review DB pg_trigger inspection supports section 4. No retained fixture was repaired.

Final verification: all 269 candidate files also match both independent containers' copied source (zero mismatches); SecurityConfig hash and empty index unchanged; diff whitespace check passes. `docker stop bb-gb01-postgres` completed, returning the isolated database container to its original stopped state. Probe containers, databases and original evidence are retained. Git emitted a read-permission warning for the host-global ignore file; repository status/diff/hash verification completed successfully.

## 12. Confirmed findings and minimal remediation contracts

### R1 — P1, runtime-confirmed: preserve historical participants in summaries

**Location:** [GroupFinancialReadService.java](../../backend/src/main/java/com/budgetbuddy/event/GroupFinancialReadService.java), `members`, lines 23–28; replaced Event fallback at TripService.getMemberSummaries. Approved TD §7.1 requires historical participants plus active state; accepted GB-02 explicitly unions financial participant IDs with membership rows.

**Example:** B historically pays 100000 for A/B. B's membership row was removed by a legacy hard-removal flow, while expense/splits/user rows remain. Owner A's group summary correctly says spent 100000 and debt 50000, but new member summary returns only A; B's paid 100000, share 50000 and receivable 50000 vanish. Probe expected two summaries and got one. This represents supported legacy retained financial data, not a recommendation to add a new hard-delete membership API.

**Sol task:** build the participant set from membership **union current live scoped expense payers and active allocation users**, then derive summaries using the existing canonical debt calculation. Left join historical membership/user information as necessary; absent membership means inactive, not restored access. Keep the current RR boundary and active-reader authorization. Do not manufacture a membership row or a second debt algorithm.

**Acceptance:** reproduce historical payer and historical split-only participant without membership; both Event/group summaries include them with correct paid/share/net/outstanding/count/unallocated values and `active=false`; deleted/retired allocations remain excluded. Sum of displayed paid totals matches live scoped spending. Existing left_at members and owner flags unchanged. Former/outsider broad access still rejected. Normal summaries and payment/offset tests remain green.

### R2 — P1, source/DB-confirmed acceptance gap: use valid pre-M3 financial history

**Location:** [GroupSettlementMigrationPostgresTest.java](../../backend/src/test/java/com/budgetbuddy/event/GroupSettlementMigrationPostgresTest.java), lines 33–45, replay assertions later in the same method. Evidence detailed in section 5.

**Sol task:** replace the inconsistent synthetic receipt/APPLIED history with a bounded fixture demonstrably consistent with accepted V17 service behavior. Prefer generating the payment/proposals with accepted code in an isolated V17 setup; a faithful explicit fixture is sufficient if it derives the actual pre-request route/version and reproduces all resulting wallet, installment, settlement-version and notification effects. Use a valid exact bilateral plan and immutable original request/key; do not update the fingerprint after migration to make replay pass. Keep retired historical scope and pending/applied/legacy cases.

**Acceptance:** assert pre-migration request is valid at creation; store exact body/key/hash/receipt and proposal expectedPlan; assert valid wallet deltas, both notifications, obligation versions and balanced APPLIED allocations. Actual V17->V18 preserves all financial identities/rows and Event debt totals; same request returns original receipt/proposal with zero extra wallet, version, receipt or notification changes. A changed body/key mismatch still rejects. No old-binary production run or broad financial replay is required.

### F1 — P2, runtime-confirmed: archived summary returns the wrong error contract

**Location:** GroupFinancialReadService.access, line 13, shared by summary/member-summary/splits.

Existing group endpoints return 404 GROUP_NOT_FOUND for archived groups. The new helper combines archive and membership checks into EXISTS and throws SecurityException on either; authenticated owner gets 403 GROUP_ACCESS_DENIED after archive. The independent HTTP probe asserts 404 and receives 403.

**Minimal fix:** distinguish absent/archived resource from forbidden actor within the same RR snapshot; preserve 403 for outsiders/former broad access. Test summary/member-summary/splits for missing, archived, active unauthorized and active authorized cases. Retain debt/receipt/proposal historical access. This is nonblocking on financial integrity but should be fixed with the small read-service remediation.

## 13. Nonblocking limits and deferred work

- Audit-trigger policy alignment and generic preflight diagnostics: section 4. No runtime trigger-state corruption observed.
- Group-wide lock cost, per-member summary queries and unpaginated lists: unmeasured scale/performance; avoid broad refactoring without data.
- Compressed formatting in the new financial classes makes lock/authorization review harder; improve locally while touching the relevant methods, without changing architecture.
- Legacy test fixture maintenance: section 10. Do not weaken debt assertions or run against fallback developer databases.
- No exhaustive race proof. Exact archive-race error assertions, both forced payment/offset winner schedules, a standalone receiving-wallet archive case and an Event second-write rollback injection are useful targeted additions; their absence alone is not treated as a newly confirmed financial defect.
- Raw SQL Trip hard-delete and operational restore/scale/security release concerns remain GB-05; pre-existing SecurityConfig change is preserved.
- Worker/archive fencing, standalone budget/alert behavior remain GB-04; nullable-ID frontend/browser/recovery/activation validation remains GB-06. No production deployment or public capability enablement was performed.

## 14. Final verdict

**FAIL GB-03 acceptance at this candidate.** R1 is a confirmed regression in financial reporting. R2 leaves the required valid historical migration/replay acceptance evidence incomplete. F1 is a confirmed nonblocking HTTP compatibility defect. No confirmed new defect in wallet atomicity, overpayment protection, fingerprint logic, exact offset consent or canonical arithmetic was found in the reviewed scope.

This verdict does not invalidate the genuine source-matched 72/72 result; the independent probes and fixture inspection identify cases that run did not establish.

## 15. Readiness recommendation and stop gate

Give Sol the bounded R1/R2 contracts above; include F1 and resolve the explicit audit-policy discrepancy without reopening GB-00. Preserve all unrelated work and historical migrations. Review the remediation delta and fresh source-matched focused evidence, reusing unaffected evidence.

**Do not accept GB-03 or authorize GB-03R yet.** Once mandatory remediation passes independent closure review and human approval, create the accepted GB-03 Git checkpoint before separately authorizing GB-03R. No automatic commit/push, activation or next-phase work follows this report.

---

## 16. GB-03.1 remediation closure review

Reviewed 2026-11-30, Asia/Saigon, by Sonnet B (review only; no application source, permanent test, migration, frontend or SecurityConfig change; no commit, push, deployment or activation). **Verdict: PASS — recommend GB-03 acceptance, subject to human approval.**

### 16.1 Reviewed source snapshot

- Branch `feat/ai-interface`, HEAD `90af7f12f695619a3fe3ac4efcc3cc4ef0d1fe5e`; index empty; `git diff --check` clean.
- Manifest `backend/target/gb031-source-hashes.json`: SHA256 `e03e7ac6379b9f90ad3b6d05caf5b5f49e361adce47e652a6e18e7b189fd8ac1` (matches expected). Recomputed independently: 271 manifest entries = 271 files in `backend/src` = 271 files in `backend/target/gb031-tested-src`; **0 content mismatches, 0 extra or missing**.
- Delta against the original GB-03 manifest is exactly the five claimed files: `GroupFinancialReadService.java`, `V18__canonical_group_settlement_scope.sql`, `GroupSettlementMigrationPostgresTest.java`, `GroupSettlementRollbackPostgresTest.java` (new), `GroupSummaryRemediationPostgresTest.java` (new).
- V1–V17: no Git diff against HEAD (checked per file). V18 is the only untracked migration. SecurityConfig SHA256 unchanged: `9d8d49ed…b177`.
- Final XML (`gb031-final-reports`): 15 suites, **77 tests, 0 failures, 0 errors, 0 skips**; log footer BUILD SUCCESS 2026-11-30T12:00:51Z.

### 16.2 Closure matrix

| Item | Evidence inspected | Result |
|---|---|---|
| **R1** historical participants | `GroupFinancialReadService.members`: participants = UNION of all membership rows, live scoped payers (`coalesce(paid_by_user_id,user_id)`, not deleted) and non-retired split users on live expenses; LEFT JOIN membership/users; absent membership gives `active=false`, role `MEMBER`; no membership row is created. `access()` authorization is unchanged. Test `historicalParticipantWithoutMembershipMustRemainInEventSummary` removes B/C/excluded memberships, then asserts for **both** `reads.members` and `events.getMemberSummaries`: IDs `[a,b,c,left]`; B paid 125000 / share 30000 / net 95000 / receivable 90000 / count 2 / unallocated 5000 / inactive; C paid 0 / share 70000 / payable 70000 / inactive; paid sum = live spending 125000; deleted expense and retired-only participant excluded; `left_at` member inactive; owner stays OWNER; financial state identical before/after and no membership rows created; B, C, the left member and an outsider get `SecurityException` on both entry points. `group_budget_members` PK `(group,user)` rules out duplicate-row inflation. | **CLOSED** |
| **R2** valid V17 fixture and replay | Fixture derives the route token from actual user/split route versions (asserted `1:0`) and checks default VND wallet, remaining 50000, count 0, version 0 before the request. Payment transition matches `MemberPaymentService` lines 130–145: receipt with key and SHA-256 fingerprint of `debtId:recipient:from:to:amount:version:route`, wallet −/+10000, `settlement_version+1`, `PAYMENT_SENT`/`PAYMENT_RECEIVED` with the same title/message/`payment:{id}:{type}` key. Offset plan 10000 = min(40000, 10000); the helper recomputes the exact bilateral allocation from the debt view and asserts equality (identities, amounts, versions 1/0) before inserting. The APPLIED transition matches `DebtOffsetService` (`settlement_version+1` on both splits, settled flag from remaining, `OFFSET_APPLIED` to both parties), giving versions 2/1, remaining 30000/0, wallets unchanged. Retired-split case derives from its own Trip; pending, applied and legacy-settled cases are retained. After the real V17→V18 upgrade: exact equality of splits and proposals (excluding only `group_budget_id`), payments, wallets, allocations, notifications, users (incl. route versions), transactions and the Event debt view; all triggers on splits/proposals enabled. Replay returns the original receipt and the original pending proposal ID; a changed payment amount and a changed proposal plan under the existing keys throw `IllegalStateException`, with wallets, receipts, splits, proposals, allocations and notifications unchanged. No fingerprint is recomputed after migration. | **CLOSED** (explicit-fixture approach, as authorized) |
| **F1** HTTP contract | `access()` checks the active group first (`NoSuchElementException` → 404 `GROUP_NOT_FOUND`), then active membership (`SecurityException` → 403 `GROUP_ACCESS_DENIED`); handler mapping confirmed. Real-filter MockMvc test covers summary, member summary and splits: owner/member 200, outsider 403, nonexistent 404, departed member 403, archived 404. Recovery stays intact: after archive, the departed member's replay of the same payment returns the original receipt, receipt retrieval works, and own group debt is still listed. FE/BE contracts document the same status codes. | **CLOSED** |
| **M3 audit policy** | V18 lines 17–22 disable and re-enable only `trg_event_expense_splits_audit`; no blanket `DISABLE TRIGGER USER/ALL`. V1–V17 sources confirm this is the only audit trigger on `event_expense_splits` (V7) and that `debt_offset_proposals` has none. Provenance/scope triggers are created after re-enable. Successful migration asserts exact `updated_at` preservation (JSON row equality) and all trigger flags enabled (`O`). `GroupSettlementRollbackPostgresTest` forces a view-name collision after the column/FK/trigger/backfill work: Flyway fails, and columns, constraints, trigger definitions and enabled states, eight financial tables and Flyway history are all unchanged (no V18 row). Technical Design §4.4 records the bounded exception. | **CLOSED** |

### 16.3 Verified evidence and probes

Verified by inspection and recomputation: manifest/source/tested-source equality, V1–V17 immutability, SecurityConfig hash, five-file delta, final XML totals, source of the five changed files, the production formats the fixture mimics, and document updates. Unaffected independent evidence from §3–§11 is reused.

**Additional probes: none.** Source inspection and retained evidence left no concrete acceptance uncertainty, so no tests were rerun. This closure rests on source review plus the retained 77/77 result, not on a fresh execution by this reviewer.

### 16.4 Remaining blockers and limitations

**Mandatory blockers: none.**

- R2 remains a faithful explicit V17 fixture, not an old-binary or restored-production execution; a production-restore rehearsal belongs with release hardening (GB-05).
- Evidence under `backend/target/` is machine-local and git-ignored; it is not portable CI evidence.
- The 403/404 split lets an authenticated caller tell whether an active group ID exists. That matches the documented contract and the existing group endpoints.
- Unchanged and outside this remediation: per-participant summary queries and unmeasured lock/scale cost, raw SQL Trip hard-delete, generic negative-debt preflight diagnostic, legacy fixture maintenance for `DebtReadModelPostgresTest`/`EventMemberSummaryTest`, GB-04 workers/alerts, GB-06 frontend and activation. Public standalone finance stays OFF.

### 16.5 Final verdict and recommendation

**PASS.** R1, R2, F1 and the M3 audit-policy discrepancy are closed with source-matched evidence; no new financial, authorization or migration defect was found in the remediation delta.

Recommended checkpoint once the human approves: commit the verified working tree (the 271-file manifest, including V18, the new tests and the documentation updates) on `feat/ai-interface` on top of `90af7f12` as the accepted GB-03 checkpoint, **excluding the pre-existing unrelated SecurityConfig change unless the human decides otherwise**, and without `backend/target/`. I did not commit.

**Stop at the human approval gate.** GB-03R, GB-04 and public activation are not authorized by this review.
