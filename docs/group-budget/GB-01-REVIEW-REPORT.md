# GB-01R - Independent architecture and acceptance review

Date: 2026-11-30, Asia/Saigon. **Final GB-01R.1 verdict: PASS for GB-01; ready for human acceptance and explicit GB-02 authorization.** The initial PARTIAL review below is retained as history; section 8 supersedes its open-item status and GB-02 recommendation. No GB-02 execution, commit or deployment is authorized by this report.

## 1. Reviewed snapshot and review scope

Branch `feat/ai-interface`, HEAD `a1c0a3b7f1a4e3ea12c2941fc92975b5eac10a7c`; candidate consists of tracked dirty files plus untracked GB-01 source/tests. Approved Domain/TD/Plan v1.1 and GB-01 implementation report reviewed. Applicable instruction file: root AGENTS.md only. No repository-specific instruction needed to substantiate the error-handling findings below; migration immutability was checked separately.

Inspected all GB-01 production changes: GroupBudgetEntity, TripService creation, TripMemberDto, FinancialMutationGuard, TransactionEntity; new GroupBudgetService/Controller/ExceptionHandler/Tag/GroupFinancialCapability and V16. Inspected both new tests completely, including all **nine** management test methods. Reviewed relevant existing AuthService closure, Event management/financial adapters, authentication filter, global exception handlers and AI creation call sites. Checked docs/contracts and actual XML/log evidence.

Pre-existing dirty SecurityConfig.java is outside GB-01 ownership. SHA256 `9D8D49ED46DCF33D92FB047C86E1FF30368F150F887478793ECFB297A7B0B177` matches the earlier recorded baseline. Its CSRF-disabled state remains a separate release concern; it is not classified as introduced by GB-01 and was not weakened for testing.

Source manifest: `backend/target/gb01r-source-hashes.json`. Aggregate SHA256 of sorted JSON map for all 256 files under backend/src: `cb5673fd5912c1664fc6004f49863fcb73b4e6697cd8ac88d696dc83b14346e8`. Compared all 256 files against retained `/work/src` in bb-gb01-acceptance: **zero mismatches**. Compared independent container `/review/src` against candidate: **zero mismatches** (one deliberately added temporary review test excluded from candidate comparison). Retained 44-test evidence therefore corresponds to this source candidate, rather than merely a matching branch name. Historical V1-V15 have no Git changes. No pom/frontend changes. No application source or migration edited during this review.

## 2. Architecture and ownership assessment

**Substantially compliant, with incomplete GB-01 acceptance.** Canonical GroupBudget metadata added without new financial model or artificial Event dates. M1 is additive V16 only. Required trimmed name and fixed six-tag validation exist. Historical names use Trip name/Group #id, tags OTHER; no tag inference or silent financial repair. V16 ownership preflight stops inconsistent active ownership and mismatched Trip creator. Backfill changes group audit updated_at through existing triggers; this is documented, not financial-history deletion.

Standalone management supports creation/list/filter/get/metadata, overall/category limits, membership/rejoin/leave/transfer and archive. Event adapters reuse existing Event services. Users -> groups -> Trips ordering is introduced into existing financial guard. Standalone management separately implements users -> group locking with participant recheck; duplication is noted below. AuthService already rejects closure of active-group owners and marks memberships left when closing a non-owner. Group operations lock actor/target and check active status afterward. Source supports intended coordination; standalone concurrent closure/rejoin/transfer is still not established by a deterministic test.

Financial capability remains unavailable. True configuration fails startup; transaction binding rejects any groupBudgetId, including null, before personal transaction creation. No M2 columns, standalone split/debt/payment endpoints or financial engine introduced. Archived standalone groups cannot mutate through management access checks; linked group archive directs to Event. Before M2, a group with no physical Trip cannot have a stored Event-linked expense/debt; no standalone financial association exists in this schema. Thus absence of a canonical group-debt archive check is not itself a GB-01 financial defect. Full canonical lifecycle is GB-03.

Ownership DTO requirement **PASS for tested creation/add/transfer flows**. TripMemberDto has no independent boolean field; both legacy owner and additive isOwner derive from role. Contradictory constructor/setOwner inputs cannot override role. Standalone SQL uses the same derivation. Test compares role/both booleans to group.owner_id and exactly one active OWNER on standalone, /events, /trips; linked Trip.createdBy checked after transfer. DB unique OWNER index guarantees at most one, while service creation/transfer establishes existence and owner identity. No second persisted ownership flag. This does not establish resilience to arbitrary out-of-band corrupting SQL, which is not promised.

## 3. Acceptance evidence matrix

PASS means the stated assertion/source invariant is supported; a PASS for a subset does not imply all boundary or race cases. Runtime sources: retained matching-snapshot ownership XML (44 tests); independently rerun management/migration (10 tests); separate temporary independent test (3 tests). Test method names below are exact.

| Applicable criterion | Implementation | Test / actual assertion / runtime evidence | Result |
|---|---|---|---|
| Empty PostgreSQL migration | V1-V16, V16 required columns/checks | Original acceptance log: empty public schema, validate/apply 16 migrations; subsequent independent validation succeeds. XML alone is not proof of empty migration | PASS |
| V15 upgrade metadata/backfill | V16 statements | GroupMetadataMigrationPostgresTest.upgradePreservesIdentityAndBackfillsArchivedAndStandalone: linked name Historical, standalone Group #id, 2 OTHER rows, 100000 limit and Trip group ID preserved. Independent rerun passed | PASS |
| Preserve populated financial data across M1 | V16 updates group metadata only | Upgrade fixture contains no wallets/transactions/splits/receipts. Existing financial suites create data after M1, not before it | NOT VERIFIED (mandatory bounded M1 gap) |
| Reject inconsistent migration ownership; transactional no partial update | V16 DO preflight before ALTER | No negative upgrade fixture/assertion; stopped-data behavior only inspected | NOT VERIFIED |
| Six tags, trimmed names, no artificial Trip | GroupBudgetEntity.validateName; service.create | tagsCreationMembershipAndAuthorization loops all enum values, asserts Test and null eventId, raw Trip count=0 | PASS |
| Required/null/blank/length/tag boundaries | Controller.text; entity validation; tag enum; DB checks | validation asserts blank/unknown tag/zero rejected; missing/null/255 vs 256/oversized/invalid-case fields not exercised; no raw CHECK rejection tests | PARTIAL: covered subset PASS; remaining NOT VERIFIED |
| Whole VND and zero restrictions | Controller.amount; validateLimit | httpValidationAndScopeDenial asserts 400 for decimal create; validation rejects zero service call. Negative/overflow and budget/category endpoints not tested | PARTIAL |
| Creation owner membership and identity | service.create | membershipOwnershipJsonAcrossStandaloneAndEventRoutes/assertMembershipJson verifies exactly one member OWNER, flags and actual owner_id | PASS |
| Member addition and membership-aware listing | service.add/list | tagsCreationMembershipAndAuthorization: added member can list group; JSON test checks member false flags | PASS |
| Listing filter/default behavior | Controller.list; service.list | Tests invoke STANDALONE only; no default HTTP/ALL/EVENT_LINKED/exclusion/left/archived list assertions | NOT VERIFIED for full criterion |
| Rejoin same composite identity | service.add ON CONFLICT | tagsCreationMembershipAndAuthorization removes/re-adds old owner and asserts size 2; PK/upsert inspected; joined_at/key identity not explicitly compared | PASS for row reuse mechanism; timestamp detail NOT VERIFIED |
| Leave/remove/owner protection | service.remove | successful MEMBER leave/rejoin tested; no full owner-cannot-leave/remove-owner/outsider/member-remove matrix | NOT VERIFIED for full criterion |
| Metadata authorization | service.access after lock | tagsCreationMembershipAndAuthorization uses broad assertThrows for MEMBER patch/outsider get. Independent realFilterAndRoleBoundary confirms 403 for both via real filter | PASS for these cases |
| Authorization for remaining management operations | access(id,actor,true) on budget/category/add/remove/transfer/archive | Source inspected; no complete HTTP role/closed-account matrix on these endpoints | NOT VERIFIED for full criterion |
| Exactly one owner under competing transfers | service.lock/transfer | concurrentTransfersHaveExactlyOneWinner: two futures/barrier, one success/one exact 403, count active OWNER=1 and owner_id matches user; independently rerun | PASS |
| Sequential closure compatibility | AuthService.deleteUser; group lock/requireActive | Independent sequentialClosureAndArchive: owner closure rejected, member closure sets left_at, closed successor rejected, owner can close after archive | PASS |
| Closure concurrent with group operation and membership change races | service.lock vs closure user locks | No standalone deterministic concurrent close vs transfer/rejoin/mutation test among nine methods. Existing payment closure tests exercise Event financial operations | NOT VERIFIED (mandatory AT-09 subset) |
| Event defaults and independent naming | TripService.createTrip setters | eventDefaultsAndIndependentNames: OTHER, rename group leaves Trip name Event | PASS |
| Event failure leaves no orphan group/Event | same atomic create method | eventFailureRollsBackGroupAndEvent: injected member-save failure root cause verified; raw group/Trip counts unchanged | PASS |
| Existing Event HTTP payload and aliases | existing TripController; new common defaults | JSON ownership test GETs both aliases; create compatibility via real service, not successful old-payload POST in current suite | PARTIAL; HTTP create NOT VERIFIED |
| AI Event creation compatibility | AgentToolExecutor:348; AiBuddyService:758 delegate createTrip | AiAgentWorkflowTest 4 passing tests use mocked TripService; real common-service metadata verified separately. No full provider-to-DB claim | PASS for source adapter compatibility; full integration NOT VERIFIED/nonblocking for provider architecture |
| Existing Event expense/payment regression | unchanged engine; added group locks | GroupExpensePostgresAcceptanceTest 2 and MemberPaymentPostgresTest 28 all pass in matching-snapshot XML; assertions include amounts/wallets, conflicts, rollback, history | PASS retained runtime, not repeated unnecessarily |
| groupBudgetId never silently personal | TransactionEntity.rejectGroupBudgetScope | groupScopeIsNeverSilentlyPersonal rejects integer and null deserialization; httpValidationAndScopeDenial expects 400; independent real-filter HTTP rejects it too | PASS |
| No financial side effects on rejected scope; PUT path | same setter before controller/service | Existing test only asserts status, not transaction/wallet row deltas, and does not exercise PUT | NOT VERIFIED for explicit zero-side-effect/PUT evidence |
| Standalone finance configuration cannot activate | GroupFinancialCapability constructor | Source throws if true; default false app starts in tested suites; no explicit true-startup assertion | PASS for default OFF; true fail-closed runtime NOT VERIFIED |
| Standalone archive/history/repeat/block writes | service.archive/access | Independent sequentialClosureAndArchive asserts archived_at, repeated archive success and patch rejection. No raw membership/limit row-count comparison or full post-archive write matrix | PARTIAL |
| Linked group archive rejection | service.archive event check | eventDefaultsAndIndependentNames broad assertThrows; source uses 409 EVENT_ARCHIVE_REQUIRED, no exact HTTP code assertion | PASS behavior subset; exact response NOT VERIFIED |
| Archived Trip group FK stays unique | untouched trips.group_budget_id unique FK | Source unchanged; no archived reference conflict assertion in current new suite | NOT VERIFIED runtime |
| Role/owner/isOwner compatibility | TripMemberDto; service.members | membershipOwnershipJsonAcrossStandaloneAndEventRoutes and dtoCannotRetainContradictoryOwnerFlag: exact booleans/role/ownerId, creation/add/transfer/aliases | PASS |
| Unauthenticated/invalid/closed credentials | unchanged filter protects all routes | Initial MockMvc suite disables filters. Independent realFilterAndRoleBoundary uses actual filter: absent/invalid/closed bearer 401, valid bearer 200, denied role 403 | PASS bearer coverage; cookie lifecycle NOT VERIFIED |
| Preserve unrelated work/history/schema boundary | full Git diff/hash | SecurityConfig hash matches; no old migration diff/pom/FE edits; reviewed manifests match | PASS |

Neither a production-scale restored ledger nor exhaustive historical receipt/proposal permutations is a GB-01 gate: those belong to GB-03/05. A small populated V15 financial fixture for M1 preservation is still required by GB-01. Similarly, provider-network AI testing is not needed to validate unchanged common creation defaults.

## 4. Independent runtime verification

Reused isolated bb-gb01-postgres: dedicated anonymous volume, no published ports or development volume bindings (docker inspect checked). Database gb01_final, disposable test user bb_test. PostgreSQL 16.15. No production/development database used. Maven 3.9.6/Java 17 cache image reused. AI/push simulated, schedulers off. SecurityConfig retained exactly as found.

Commands (PowerShell; Docker executed with authorized access):
```powershell
docker inspect bb-gb01-acceptance --format '{{json .Config.Cmd}}'
docker inspect bb-gb01-postgres --format '{{json .Mounts}} {{json .HostConfig.PortBindings}}'
docker start bb-gb01-postgres
docker create --name bb-gb01r-review --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb01_final -w /review bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && sleep 1800'
docker start bb-gb01r-review
# Temporary independent review test created in host TEMP only, copied into container:
docker cp "$env:TEMP\GB01IndependentReviewTest.java" bb-gb01r-review:/review/src/test/java/com/budgetbuddy/event/GB01IndependentReviewTest.java
docker exec bb-gb01r-review mvn -B '-Dtest=GB01IndependentReviewTest,GroupBudgetManagementPostgresTest,GroupMetadataMigrationPostgresTest' test
# Correct independent fixture authentication from MockHttpSession to real registered bearer:
docker cp "$env:TEMP\GB01IndependentReviewTest.java" bb-gb01r-review:/review/src/test/java/com/budgetbuddy/event/GB01IndependentReviewTest.java
docker exec bb-gb01r-review mvn -B '-Dtest=GB01IndependentReviewTest' test
```

First independent run: **13 tests, 2 failures, 0 errors/skips**. Original nine management and one migration test passed. Two temporary review tests expected a MockHttpSession to survive Spring Session JDBC filters; they received 401. This was a review-fixture defect, not evidence valid application credentials fail. Third independent test (sequential closure/archive) passed. Preserved first reports under backend/target/gb01r-first-reports.

Corrected fixture uses AuthService.registerToken and real bearer lookup through RequestAuthenticationFilter, without fake request identity or disabled security. Second run: **3 tests PASS, 0 failures/errors/skips**. Methods: realFilterAndRoleBoundary, sequentialClosureAndArchive, unknownEmailCurrentlyReturnsServerError. The last asserts the observed 500 intentionally: this is reproduction evidence, not an acceptance pass for that behavior. Minimum future persistent security tests should retain absent/invalid/closed bearer and role cases, add cookie login/session path and the management mutation role matrix; do not disable filters or change SecurityConfig.

Independent runtime: production compilation PASS; original focused 10 rerun PASS; additional 3 assertions/reproductions PASS after fixture correction. Existing matching-snapshot 44/44 XML independently inspected; no redundant rerun of the 30 financial tests or four mocked AI tests. Final evidence copied to backend/target/gb01r-final-reports; temporary test source copied to backend/target/gb01r-independent-test.java. Generated evidence is intentionally untracked/ignored, not application changes.

## 5. Findings and minimal remediation contracts

### R1 - P1 acceptance evidence blocker: standalone concurrency and management boundaries

Evidence: nine management methods above; standalone lock implementation at GroupBudgetService.java:25-34 and transfer at :66. Concurrent ownership transfer is covered and must not be requested again. Closure/member-change interactions required by Plan GB-01 steps 3/7 and AT-09 are not. Sequential reviewer closure verification helps, but does not prove after-lock actor checks under a race. No confirmed race bug is asserted.

**Sol contract:** add persistent, deterministic PostgreSQL tests only for missing GB-01 boundaries. Orchestrate closed actor winning user lock before pending group mutation; transfer vs successor closure; rejoin/add vs target closure. Use separate transactions, barriers/observable locks, join both outcomes and assert exact conflict/denial plus owner_id, active OWNER count, Trip creator where linked, membership left_at and no unauthorized metadata mutation. Cover OWNER cannot leave/remove OWNER and MEMBER/outsider denied member/limit/archive/transfer operations. Include successful null/positive limits, category validation, default/ALL/EVENT_LINKED filters, name 255/256/null/missing boundaries and archived write rejection. Extend existing fixture/role helpers; no service redesign or M2.

**Acceptance:** all new tests pass on isolated DB, assertions identify intended denial rather than broad assertThrows(Exception); retain nine current management assertions. Full-filter bearer smoke is already independently verified; promote a small permanent equivalent and cookie case, rather than blanket security refactoring. No claim these tests are necessary because a transfer arithmetic defect was found.

### R2 - P1 acceptance evidence blocker: bounded M1 migration safety

Evidence: GroupMetadataMigrationPostgresTest.upgradePreservesIdentityAndBackfillsArchivedAndStandalone inserts only users, groups, memberships, Trip; no finance before migration and no rejected-data fixture. V16 preflight is source-correct for inspected cases, but its negative behavior and required financial preservation have no runtime oracle.

**Sol contract:** extend V15 test fixture with one existing Event transaction/allocation and nonzero wallets (a small receipt if infrastructure makes it simple), snapshot IDs/money/scope before M1, migrate and compare exactly. Add isolated negative fixture for owner/member or Trip-owner mismatch and active closed owner; assert migration stops without metadata/data repair and no partial schema changes. Add raw DB rejection assertions for null/blank/oversized name and invalid tag. Prove archived Trip still occupies unique group reference. Do not require all receipt/proposal historical permutations, M2/M3 migrations or performance/production rollout rehearsal.

**Acceptance:** empty + V15 positive/negative fixture passes with no financial deltas or discarded records; old migrations unmodified; report actual Flyway result and raw DB assertions. This closes M1's assigned criterion, while GB-05 retains broad release rehearsal.

### F1 - P2 confirmed defect: unknown/closed member email returns 500

[GroupBudgetService.java:59](../../backend/src/main/java/com/budgetbuddy/event/GroupBudgetService.java:59) calls queryForObject for an optional lookup. Existing member email absent or filtered deleted_at -> EmptyResultDataAccessException -> generic 500. Independent unknownEmailCurrentlyReturnsServerError reproduced it with real authentication. Expected safe 404 (or explicitly agreed 400), not server failure; no membership change. An ID+email mismatch currently gets the intended validation path only if email exists.

**Sol contract:** use optional/list lookup and translate absent/closed target to the new group 404 GROUP_NOT_FOUND or a specifically agreed member-not-found code; preserve legacy Event route errors. Test nonexistent/closed/blank email and mismatched ID/email, zero side effects. No change to money logic. Nonblocking for storage migration; fix before exposing management UI.

### F2 - P2 confirmed contract mismatch: disabled scope loses agreed error code

[TransactionEntity.java:234](../../backend/src/main/java/com/budgetbuddy/transaction/TransactionEntity.java:234) throws an IllegalArgumentException containing GROUP_FINANCE_NOT_ENABLED during Jackson binding. GlobalExceptionHandler.handleUnreadableBody translates it to generic 400/message, dropping code. Existing test asserts 400 and real-filter check reproduced 400; source establishes loss of code. Approved TD ?5.1/?7.3 defines 409 GROUP_FINANCE_NOT_ENABLED for disabled standalone operations. Safety restriction works, so this is not evidence of a personal expense leak.

**Sol contract:** narrow conversion for this recognized phase restriction to agreed 409/code; keep malformed/fractional JSON generic 400 and legacy Event/personal payload compatibility. Test POST and PUT with integer/null groupBudgetId, exact response and unchanged transactions/wallets. Do not introduce M2 to fix error reporting. Update current tests/contracts together rather than silently changing the approved design.

### P2 technical debt (nonblocking): duplicated scope/DTO plumbing

GroupBudgetService.java compact methods, raw Maps and independent standalone lock discovery duplicate concepts in FinancialMutationGuard. This weakens readability and makes future integration harder, but no specific lost lock was demonstrated. Before extending in GB-02, use readable formatting/typed request/response mapping and a single shared scope helper where feasible; avoid changing financial algorithms during cleanup. It is not grounds for inventing another architecture or blocking M1 by itself.

## 6. Deferred requirements and limits

- GB-02: canonical transactions.group_budget_id/backfill, populated Event mirrors and input normalization; no request to implement them now.
- GB-03: canonical split/debt/payment/offset scope, full standalone financial activation tests, actual outstanding obligation archive and pending-proposal STALE integration. Existing Event guards remain operational.
- GB-03R: read-only Trip-column simplification investigation; no removal authorized.
- GB-04: group lifetime aggregation/alerts and worker/archive coordination; current standalone limit metadata is not a claim alerts are complete.
- GB-05: broad historical ledger/receipt/proposal replay, production-scale migration/restore, EXPLAIN/performance, release/security resolution. Existing CSRF state remains a separate release issue.
- GB-06: FE, cookie/browser integration and all relevant nullable Event-ID consumers; no frontend work requested here.

## 7. Decision

**PARTIAL; do not authorize GB-02 yet.** Architecture direction and ownership DTO correction are acceptable; isolated compilation and matching-snapshot test claims are credible. Confirmed defects are bounded error handling, not a demonstrated financial-integrity or authorization breach. Close R1/R2 mandatory GB-01 evidence gaps and preferably F1/F2 in one bounded Sol remediation slice, then review only that delta/evidence. No redesign, repeated full audit or automatic later-phase execution is required. Human approval remains the gate.

Review cleanup: dedicated review and test-PostgreSQL containers stopped; evidence retained. Final backend/src hash comparison against start manifest: zero mismatches. Application source unchanged by GB-01R. Only the requested review report is added as a deliverable.


## 8. GB-01R.1 final remediation closure review

**Final verdict: PASS. Recommend accepting GB-01 and authorizing the bounded GB-02 task after human approval. No mandatory GB-01 acceptance blocker remains in the reviewed remediation scope.** This conclusion is limited to the approved v1.1 phase boundaries, not production release readiness.

### 8.1 Final candidate and verified evidence

HEAD remains a1c0a3b7f1a4e3ea12c2941fc92975b5eac10a7c with dirty/untracked GB-01 work. Independently recomputed sorted backend/src relative-path hash-map digest: `7a605d2d2abde294c1c0a17d3c5cb675eb815e617b3634378464104e5861e486`. Current map equals backend/target/gb011-source-hashes.json exactly; current files also match backend/target/gb011-tested-src byte-for-byte by SHA256, with zero mismatches. Compared to original review snapshot, source changes are precisely:

- GroupBudgetService member lookup/validation.
- TransactionEntity typed scope exception; new GroupFinanceDisabledException; GlobalExceptionHandler typed-cause translation.
- Existing management test expected 409 correction; new six-method remediation test; extended two-method migration test.

No source files removed. No V1-V16 migration changes in remediation; no frontend/pom changes. SecurityConfig SHA256 remains `9D8D49ED46DCF33D92FB047C86E1FF30368F150F887478793ECFB297A7B0B177`. Prior ownership DTO and unaffected architecture evidence reused. Root AGENTS.md constraints continue to apply; no application source changed in this closure review.

Read every new/modified assertion and production delta against the retained previous source. Parsed all six final XMLs under backend/target/gb011-final-reports: management 9, remediation 6, migration 2, payment 28, group expenses 2, AI workflow 4 = **51 tests; failures/errors/skips all zero**. Inspected final segment of backend/target/gb011-tests.log: BUILD SUCCESS, 51/0/0/0, ended 2026-11-30 08:38:48 UTC (15:38:48 Asia/Saigon). Earlier compile/observer failures are retained in that accumulated log; they are not represented as final results. Latest Flyway log explicitly shows two negative-schema failures rolled back and positive V15-to-V16 success.

No additional suite execution was necessary: final source matches evidence, the specific assertions and production fixes resolve the reviewed gaps, and no concrete regression requiring rerun was found. Commands used this review were read-only Git diff/check, Python SHA256/JSON/XML comparison and PowerShell log selection. Docker/tests NOT RERUN in GB-01R.1; 51/51 is independently inspected existing runtime evidence, not a new execution claim.

### 8.2 Closure matrix

| Item | Verified implementation and assertions | Closure |
|---|---|---|
| R1 concurrency | closureWinsAgainstPendingMutationTransferAddAndRejoin holds target user row in one transaction, submits service work on a second thread/transaction, observes uniquely named PostgreSQL backend wait_event_type=Lock with refreshed statistics snapshot, then executes closure and commits. Future is joined; actor/transfer fail SecurityException; add/rejoin fail exact 404 MEMBER_NOT_FOUND. Final original owner/name unchanged, exactly one active OWNER, zero active membership for closed target. | CLOSED for bounded closure-first schedule |
| R1 auth/lifecycle | Full filters enabled. Real DB bearer tokens; unauthenticated/invalid/closed token 401; owner 200; denied member/outsider actions 403. Real Spring Session repository create/save plus encoded SESSION cookie yields 200. Role matrix covers budget/category/member add/transfer/archive, OWNER leave/remove-owner 409; sequential closure/archival, metadata null/missing/255/256, positive/null limit, category zero, filtering and post-archive rejection. | CLOSED |
| R2 M1 | Real Flyway target(15) fixture then V16. Full row_to_json equality for existing wallet/transaction/split preserves IDs, amounts, associations, audit/version fields. Original metadata/backfill assertions retained. Missing OWNER and active closed-owner fixtures throw FlywayException, leave group rows identical and no name/tag columns; logs confirm rollback. Raw null/blank/oversize/invalid-tag rejection; archived Trip reference still rejects duplicate group FK. | CLOSED |
| F1 | Optional email lookup; absent/closed ID checked under lock and receives same 404 MEMBER_NOT_FOUND. Malformed/blank email and mismatched identifiers remain 400. Tests verify missing/closed email status/code, membership count unchanged for blank/malformed/closed requests; concurrency exercises closed ID add/rejoin with zero active membership. Existing Event endpoints unchanged. | CLOSED |
| F2 | Distinct exception emitted by recognized groupBudgetId setter and translated through Jackson cause chain to 409 GROUP_FINANCE_NOT_ENABLED. Explicit integer/null tested in POST and PUT with real filters; transaction count and wallet ID/balance rows identical. Malformed JSON still 400; omitted-field source path unchanged; retained financial/Event regressions pass. | CLOSED |

### 8.3 Precise limits of the evidence (nonblocking)

- Race evidence is closure-first; mutation-first and every mixed Event/standalone schedule are not established by these new tests. Existing competing-owner transfer remains accepted. Polling has a bounded deadline and requires observed DB lock wait, rather than assuming a delay means a blocked request.
- The actor/PATCH scenario uses a MEMBER, who already lacks metadata edit authority. Its exact SecurityException checks the active-account guard before role rejection; it must not be described as proving an otherwise-authorized OWNER can be closed mid-PATCH. Active-group OWNER closure is explicitly blocked by the existing service and sequential assertion. Together with successor/add/rejoin races and inspected guard ordering, this is adequate for the bounded GB-01 closure review; no invented security finding is raised.
- Cookie test verifies repository-backed session resolution through the actual filters, not browser login, cookie transport or CSRF release readiness. Pre-existing SecurityConfig CSRF-disabled state is unchanged and remains the separately tracked release concern.
- F2 PUT uses an absent transaction ID and checks count plus balances, not complete transaction row equality. The rejection occurs during request-body binding before controller/service, so the source establishes no update can run. A future owned-row regression would strengthen evidence without blocking this fix. Generic malformed JSON without the recognized field is tested; no new guarantee about precedence when a body is both malformed and contains a disabled scope is inferred.
- Migration fixture has one payer self-share and no payment receipt; it tests storage preservation, not nonzero inter-member debt or replay. Receipts were requested only where practical; exhaustive financial replay remains GB-03/05. Negative migration assertions compare group rows and absence of metadata columns; no broad claim that every unrelated table was snapshot-tested.
- Some old convenience assertions still use broad assertThrows, and a raw SessionRepository produces an unchecked compiler warning. New critical HTTP role outcomes and concurrency outcomes are exact. Readability, raw Maps and duplicated scope plumbing remain nonblocking technical debt; no architecture refactor required to close this task.

### 8.4 Final gate

Original section 5 R1/R2 evidence blockers and F1/F2 errors are now closed for GB-01. No confirmed remaining P0/P1 in this delta. Ownership DTO acceptance remains PASS and unchanged. Keep section 6 future-phase boundaries: M2 transaction scope in GB-02, financial scope/lifecycle and replay in GB-03/05, read-only GB-03R, group alerts in GB-04, FE in GB-06. Do not import those requirements into GB-01 acceptance.

**Recommendation: GB-01 PASS; ready for explicit human GB-02 authorization.** The reviewer recommends acceptance but does not grant user approval or execute GB-02. Only this review document changed in GB-01R.1.
