# GroupBudget Implementation Plan

> Monorepo navigation, 2026-12-02: this is the original staged execution record. Preserve its historical approvals and evidence. Current completion is in [PROJECT_STATUS](../PROJECT_STATUS.md); remaining final MVP work is consolidated into exactly two packages in [MVP_FINAL_EXTENSION_PLAN](../MVP_FINAL_EXTENSION_PLAN.md). The domain's final scope addendum is authoritative; this document does not reauthorize or reopen completed slices.

**Version:** 1.1 — 2026-11-30 (Asia/Ho_Chi_Minh)  
**Status:** GB-00 APPROVED; GB-01 AUTHORIZED ONLY
**Authority:** [Domain Contract v1.1](GROUP_BUDGET_DOMAIN_CONTRACT.md)  
**Design:** [Technical Design](GROUP_BUDGET_TECHNICAL_DESIGN.md) (TD), same revision

## 1. Execution and approval contract

Task IDs GB-00..GB-06 below are execution slices, distinct from similarly numbered business rules in the Domain Contract. Preserve every approved rule; physical choices follow the approved D-01 through D-06 decisions. No automatic progression, commit, deployment or public feature activation follows a task's test pass.

At each start: read AGENTS.md/scoped guidance, accepted TD revision, current Git diff/HEAD and migrations. Record pre-existing changes; do not reset or absorb unrelated work. Baseline GB-00 found dirty SecurityConfig.java and untracked docs/group-budget; neither is owned by this task. Confirm scope before writing. Unanticipated application areas require a concrete scope amendment at the gate, not broad refactoring.

Each slice must leave Event/personal flows working, preserve financial history, and keep public standalone finance disabled until full acceptance and compatible clients. Test-only enablement is allowed only in the approved isolated environment for that slice. A metadata CRUD demo is not standalone financial acceptance.

Implementation approval authorizes its bounded source/docs/tests and new migration files; it does not authorize production migration/deployment. Financial data repairs and backup restore need their own concrete review/approval. No new dependencies, table renames, RAG changes, monthly budgets, standalone forecast, or group-Event attach/detach.

## 2. Dependency and migration map

| Task | Deliverable | Prerequisite | Deployment/feature state | Gate |
|---|---|---|---|---|
| GB-00 | Evidence-backed design, three ERDs, APIs, migration and task contracts | Domain v1.0 | Docs only; no test/migration execution | Approve TD revision and relevant D-01..06 decisions |
| GB-01 | Metadata and standalone management, common scope locking foundation | Approved GB-00 + explicit GB-01 authorization | M1 + matching app; standalone finance OFF | Approve metadata/auth/lifecycle boundaries |
| GB-02 | Canonical transaction association, backfill and compatible Event writers | Accepted GB-01 + explicit GB-02 authorization | M2 + matching app; standalone finance OFF | Approve transaction data integrity |
| GB-03 | Group allocation, debt, payment, offset and archive/closure integration | Accepted GB-02 + explicit GB-03 authorization | M3 + matching app; public OFF, test-only ON | Approve settlement/history/concurrency |
| GB-03R | Read-only transaction Trip-mirror simplification review | Accepted GB-03 + explicit authorization | No schema changes | Separate approval before any removal |
| GB-04 | Group totals, lifetime alerts and archived-worker handling | Accepted GB-03 and GB-03R review; D-01 approved; explicit authorization | No planned schema change; public OFF | Approve budget/worker semantics |
| GB-05 | Independent backend acceptance and release evidence | Accepted GB-01..04 + explicit authorization | Isolated full capability tests, public OFF | Approve backend readiness, not automatic release |
| GB-06 | Standalone FE workspace and shared financial integration | Approved APIs; accepted GB-05 for live integration; explicit authorization | Test UI against real isolated backend | Approve FE/BE integration; separate public activation decision |

M1/M2/M3 are logical additive migration units in TD §4, not filenames/version reservations. Current latest is V15; recheck before assigning unused versions. Do not ship M2/M3 separately from code that writes the matching scope fields. No mixed-version rolling deployment. Keep valid, consistent transaction Trip mirrors for every Event-linked transaction throughout GB-02 and GB-03. GB-03R reviews removal; execution requires separate human approval. Retain the mirror unless removal is separately approved.

## 3. GB-00 — documentation deliverable and gate

**Goal:** give the reviewer a concrete, evidence-backed implementation proposal without editing application source or the Domain Contract.

**Authorized files:** this file and GROUP_BUDGET_TECHNICAL_DESIGN.md only. Source/tests/schema may be read. No migrations, builds, DB writes, HTTP probes, new dependencies or FE edits.

**Completed content:** verified source baseline and citations; current/transitional/target ERDs; M1–M3/preflight/deployment/recovery; historical split distinction; shared service roles; authorization/locks; API/DTO/retry contracts; AT-01..14 acceptance; task scopes below.

**Verification:** inspect documentation scope and relative links, cross-check rules/ERD/schema/API/task consistency, confirm Domain Contract hash unchanged, confirm unrelated dirty source unchanged. Record application tests as NOT RUN; do not imply Mermaid rendering or runtime schema validation if not performed.

**GB-00 verification record (2026-11-30):** local Markdown file links resolved; three Mermaid source blocks and their cardinalities reviewed against migration evidence (not renderer-tested); no draft placeholders remain. Domain Contract SHA-256 stayed `22CB21FE3AC99E0D95A0E4C5AD31B843280306DFB055720B3EF92E5074154338`; pre-existing SecurityConfig.java SHA-256 stayed `9D8D49ED46DCF33D92FB047C86E1FF30368F150F887478793ECFB297A7B0B177`. Only these two design/plan documents were written. Application tests and deployed-schema verification: NOT RUN.

**Gate completed:** user approved D-01 through D-06 and authorized GB-01 only. Later execution requires separate approval.

## 4. GB-01 — metadata and standalone group management

**Goal:** create/manage a real standalone group without dates or a synthetic Trip, while preserving Event creation and group ownership semantics. No standalone expenses yet.

**Inputs:** accepted TD §1–6, §7 metadata routes, decisions/fallbacks; fresh preflight; approved isolated PostgreSQL configuration.

**File scope (existing unless marked proposed):**

- `backend/src/main/java/com/budgetbuddy/event/`: GroupBudgetEntity/Repository, GroupBudgetMemberEntity/Repository, GroupBudgetCategoryLimitEntity/Repository as needed, TripService/Repository and DTOs; proposed GroupBudgetService, GroupBudgetController, group request/response/tag types in this package/dto.
- `payment/FinancialMutationGuard.java` and `auth/AuthService.java`: common users/groups/Events discovery, ownership/closure coordination; no change to payment amounts or algorithms.
- `transaction/TransactionController.java` / request binding and a minimal shared capability configuration: reject not-yet-supported group-scope writes rather than silently bind as personal. Transaction persisted group column belongs to GB-02.
- A narrow group exception/handler extension under `common/exception` only for agreed group error codes; retain legacy error/security behavior. Do not edit unrelated dirty SecurityConfig.
- New M1 under `backend/src/main/resources/db/migration/`; safe example property documentation if needed for capability (no secret values).
- Focused tests under `backend/src/test/java/com/budgetbuddy/event/`, affected Trip tests and existing AI Event-creation tests; proposed `GroupBudgetManagementPostgresTest` and `GroupBudgetControllerHttpTest`.
- TD/plan evidence and `docs/FRONTEND-BACKEND-CONTRACT.md` metadata/member/API additions.

**Steps:**

1. Reconfirm approved metadata code set/fallbacks and existing rows on a restored test fixture. Validate owner/member/Trip agreement. Stop on inconsistent financial/ownership data; no repair.
2. Implement M1 additive name/tag backfill/constraints and matching creation service together. Event creation always creates a new group/OWNER in the same transaction; use Event name once and OTHER for legacy HTTP/AI calls. Do not modify AI architecture; defaults belong in common service.
3. Extend guard with common group scope (users -> groups -> Trips) used by existing Event adapters and new management paths. Resolve scope before locks, recheck afterward; member/ownership/closure paths share ordering. Keep lower-level financial behavior unchanged in this slice.
4. Implement create/list/get/metadata, membership, ownership and limit CRUD from TD §7. No summary/debt/payment promises for standalone yet. List by membership, not just owner. Enforce role at service layer, including actor closed after request authentication.
5. Standalone metadata-only archive is allowed only after locked checks prove no current financial associations/obligations; if unexpected finance exists, fail closed. Linked-group DELETE directs to Event. Keep Event archive guards and paired archive; full canonical archive arrives in GB-03 before any standalone expenses are accepted.
6. Block standalone transaction inputs and finance paths, including unknown groupBudgetId that an old binding might otherwise ignore. Limits may be configured but no claim of evaluated standalone alerts until GB-04.
7. Update contract, review diff, run focused migration/HTTP/role/concurrent membership and Event-creation regression tests. Verify AI callers still create valid metadata without provider network.

**Acceptance:** AT-01 M1, AT-03, AT-04, relevant AT-09 ownership/member races, AT-13 boundary rejection. Include null/blank/length/tag validation, whole-VND limit, exactly one OWNER after simultaneous transfer attempts, Event rollback leaves no group, standalone no Trip, independent rename, rejoin same key, archived reference still unique. Old Event payload without tag succeeds; new standalone without required tag fails.

**Output/gate:** changed files, M1 data comparison, test results, capability OFF proof and documented metadata API. STOP for GB-01 approval. Do not treat finance denial as a bug to bypass or proceed to GB-02 automatically.

## 5. GB-02 — canonical transaction scope and migration

**Goal:** move transaction scope to GroupBudget safely while existing Event allocation/debt still works and standalone finance stays unavailable.

**File scope:** TransactionEntity/Repository/Service/Controller and transaction DTOs; TripService transaction adapters; GroupBudgetService/Controller transaction reads/attach interfaces as gated; TripEntity/Repository for composite reference support; FinancialMutationGuard; narrow EventExpenseAllocationService retirement ordering changes if needed; new M2; migration/test fixtures and focused tests; general FE contract. Proposed `GroupBudgetScopeMigrationPostgresTest`, `GroupTransactionScopePostgresTest`. No new standalone settlement implementation.

**Steps:**

1. Preflight physical data including deleted expenses. Capture row IDs, wallet balances, Event totals, active/retired allocations and existing debt values.
2. Add/backfill groupBudgetId, composite FK/check/indexes from TD §4. Keep personal null and Event Trip mirrors populated. M2 and all writers deploy together in maintenance.
3. Normalize omitted/null/both scope inputs, derive mirrors server-side, reject conflicts. Audit every `tripId == null`/Trip query branch in TransactionService, TripService, allocation guard, enqueue and mutation guard; write an inventory of changed/retained uses with justification.
4. Use group scope for shared permissions and current expense queries; old Event routes resolve group. Preserve own-record edit, OWNER delete, category/wallet checks, active-account-after-lock and archived immutability. Centralize attach/detach so both service entry paths use identical logic.
5. Lock source/target first. Retire old allocations before association changes, preserving historical source scope. Keep existing Event splitting and the old view usable until M3. Association changes never mutate wallet balances.
6. Standalone finance stays OFF and cannot be enabled publicly at this stage; schema has no standalone allocation/debt support yet. Tests of group-aware permissions can use Event-linked groups; full standalone positive cases belong to GB-03.
7. Review M2/diff and run migration, Event/personal expense CRUD, input conflict, rollback and move tests. Update API null/omission/ID contract and task evidence.

**Acceptance:** AT-01 M2, AT-02 transaction FK checks, AT-05 Event/personal subset, AT-06 expense access, AT-13. Raw DB cross-pair FK must reject mismatched Trip/group. No double expense counting or wallet debit; no old/new route divergence. Old Event archive/expense behavior remains supported with populated mirrors. Historical retired splits remain untouched.

**Output/gate:** complete writer/predicate inventory, migration comparison, test evidence and explicit disabled standalone state. STOP for data-integrity approval before GB-03. Do not expose group expenses just because transaction storage now permits them.

## 6. GB-03 — allocation, debt, settlement and financial lifecycle

**Goal:** standalone and Event groups use the same complete financial engine; historical requests/receipts/proposals survive the migration unchanged.

**File scope:** EventExpenseSplitEntity/Repository/AllocationService; DebtBalance, DebtQueryService/Controller; MemberPaymentService/Controller only for group scope/locking/DTO integration; DebtOffsetService/Controller; FinancialMutationGuard; TransactionService and TripService/GroupBudgetService orchestration; AuthService closure/eligibility queries; new M3 and review-view updates; scoped group DTO/controllers; financial/general contracts; payment, offset, lifecycle and scope tests. Proposed `GroupSettlementPostgresTest`, `GroupLifecycleConcurrencyPostgresTest`; extend MemberPaymentPostgresTest and GroupExpensePostgresAcceptanceTest. No push transport or wallet-registration redesign.

**Steps:**

1. Preflight fixture includes retired split whose transaction moved groups, pending proposal referencing it, APPLIED bidirectional allocations, partial/legacy settlements and receipts. Record exact old request bodies, keys, fingerprints and versions for replay after migration.
2. M3 backfills split/proposal group from their own Trip, not current transaction. Preserve all IDs/status/version/receipt links. Install active-only deferred scope consistency checks and canonical debt view/legacy projection. Fail on incompatible live data rather than infer financial repair.
3. Generalize allocation once; exact sum, active unique participants, self-share exclusion and paid-expense immutability remain. Integrate standalone create/update through same TransactionService and enable capability only in isolated test configuration.
4. Generalize debt/access reads, own-debt/receipt history and nullable eventId. Event API remains adapter. Metadata/expense data remains active-member scoped; former members see only own financial obligations/receipts and party proposals.
5. Generalize payment/offset scope locks, explicitly acquiring splits before wallets for both Event and standalone. Preserve historical payment fingerprint strings and request-key uniqueness. Offset replay compares canonical group and original exact expectedPlan. Do not change money arithmetic or route-version semantics.
6. Complete archive/closure against canonical outstanding obligations under the common guard. Linked group archive only through Event; both archive atomically. Stale pending proposals/notifications atomically per D-05; preserve historical access. Remove temporary metadata-only archive assumptions from GB-01.
7. Implement consistent GroupSummary and member-summary APIs using one snapshot. Resolve review/eligibility queries that still assume any group expense has a Trip. No double counting payments/offsets as spending.
8. Run migration/HTTP/replay/financial/concurrency tests; review diff after schema, service and test subgroups. Update both FE contracts and DTO compatibility notes. Keep public capability OFF.

**Acceptance:** AT-01 M3, AT-02 deferred/history checks, full AT-05..10, AT-12 financial replay, AT-13 recovery. Third installment must clear remaining; 40000.9 produces 400 with zero side effects. Force notification failure to prove all-or-nothing. Test both wallets and both notification branches after joined concurrent payment/offset requests. Prepare receiving wallets before X->Y->X token snapshot. Consent test must change allocation while preserving total. Never weaken old Event replay assertions to accept changed fingerprints.

**Output/gate:** data/replay equivalence, atomicity and deterministic concurrency evidence, old Event regression, exact remaining limitations. STOP for settlement-integrity approval; passing these tests alone does not activate standalone finance or prove alert readiness.

## GB-03R ? Transaction Scope Simplification Review

**Prerequisite:** accepted GB-03 and explicit review authorization. Runs immediately after GB-03, before GB-04.

**Goal:** determine whether transactions.trip_id can safely be removed after financial engine migration. Read-only technical review; no schema/application changes or removal authorized.

**Scope:** remaining services/repositories; constraints/views/indexes; Event API compatibility; authorization and lock ordering; aggregation/alerts; historical data and payment replay; frontend nullable-ID compatibility; query performance; migration and rollback strategy.

**Deliverable:** dependency inventory with source evidence, retain/remove recommendation, compatibility and data-integrity test plan, measured performance evidence or UNVERIFIED status, migration/rollback proposal and risks. Retain the mirror when removal is not justified.

**Gate:** separate human approval for any removal implementation. Investigation approval is not execution approval. Later phases assume the mirror remains unless a separately approved design amendment says otherwise.

## 7. GB-04 — limits, alerts and worker lifecycle

**Goal:** correctly evaluate lifetime group spending while retaining existing Event/personal behavior and lease ownership guarantees.

**Inputs:** accepted GB-03, explicit D-01 resolution. If Product requires a new Event-date forecast, pause and obtain a scoped design/plan change; do not invent it in this task.

**File scope:** GroupAlertEvaluationService, GroupAlertEvaluationWorkerService, GroupAlertJobLeaseService/Repository only if integration needs it, GroupAlertEvaluationJobEnqueueService; TransactionRepository aggregate queries; shared group limit/member/archive hooks and guard; group summary query; GroupBudgetAlertIntegrationTest and focused worker tests; contracts. New migration only if a concrete index/constraint need is demonstrated and approved; none is assumed. Do not edit personal forecast arithmetic, FCM transport, credentials or device pruning.

**Steps:**

1. Replace Trip spending aggregation with canonical group totals. Preserve Event before/after values and personal month reporting under approved D-01 interpretation.
2. Apply null-overall/positive-lifetime/category rules; no zero or monthly reset. Use Trip.name for Event notifications and group.name for standalone. Keep existing scope keys, episode states and deduplication.
3. Verify transactional enqueue on expense/limit/member changes and both sides of moves. Avoid duplicate job/notification insertion from old Event and new group adapters.
4. Serialize evaluation with archive in the agreed users->group order; keep claim separate and evaluation+conditional fenced acknowledgement atomic. Archived queued work is no-op; historical notifications retained.
5. Test lifetime across months, category-only alerts, equality threshold, recovery, member departure/join, archived queue and lost/superseded lease. Explicit worker lifecycle tests, not evaluator-only tests, establish fencing.
6. Review diff and run affected alerts plus Event/personal regression. Publish contract on lifecycle/date semantics. Public capability remains OFF.

**Acceptance:** AT-10 worker/archive interaction, AT-11, aggregate portion of AT-12. No false claim that Event forecasting was implemented if preservation of actual behavior was approved. No new side effects from expired workers and no post-archive breach creation.

**Output/gate:** D-01 resolution reference, before/after totals and notification/state evidence, worker-race outcome. STOP for budget/worker approval before backend acceptance.

## 8. GB-05 — independent backend acceptance

**Goal:** independently determine whether implementation is safe to release; do not assume executor logs or prior PASS totals are sufficient.

**Scope:** read/review application diff and approved decisions; run authorized isolated migration/integration/HTTP/concurrency suites; add/fix focused acceptance fixtures/tests if authorized by this task; document results. Application defects found are reported for a bounded remediation approval, not silently refactored during independent review.

**Steps:**

1. Pin actual commit + dirty diff, TD revision, migration chain, test environment and capability configuration. Verify no unexpected dependencies, schema renames, edited historical migrations or out-of-scope features.
2. Rehearse empty DB and V15-to-target restored-data upgrades. Compare live debt vectors, money, IDs, retired scope, pending exact consent, replay, notifications and owner invariants, including archived/deleted data. Inspect PostgreSQL constraints/indexes, not only JPA mappings.
3. Run AT-01..13 across Event/personal/standalone, including fail-closed feature-off paths and enabling only in test. Use true separate connections/transactions and deterministic barriers for concurrency. Inspect raw test results, failures, stderr and assertions.
4. Run old Event/personal/payment/alert regressions. Triage old hard-delete tests explicitly; correct them to approved soft-delete semantics without dropping financial/history checks. Adapt hard-coded DB fixtures safely before execution or report NOT RUN as a gap.
5. Review access and consistent snapshots, source/target move locks, account closure, linked archive, worker lease loss and pending-proposal behavior. Review representative EXPLAIN plans and dataset size for broad locks/list APIs; do not claim a performance SLA without measurements.
6. Check rollout: maintenance drain plan, backup/restore rehearsal, latest migration numbering, no mixed writers, compatible shared-debt clients and public feature OFF. Pre-existing dirty SecurityConfig/CSRF state is a separate release risk requiring owner resolution, not GB ownership.
7. Report PASS/PARTIAL/FAIL with concrete blockers and tests NOT RUN; recommend backend acceptance only when mandatory financial/security tests and rollout evidence pass.

**Output/gate:** independent evidence tied to exact source snapshot, migration/rollback boundary, regression results and unresolved risks. No commit, production DB operation, public enablement or GB-06 execution follows automatically. Backend acceptance is distinct from compatible-client/public release approval.

## 9. GB-06 — frontend workspace and integration

**Goal:** deliver standalone group UX using accepted real APIs, preserving Event Details and payment recovery.

**Inputs:** approved TD API/DTO contract and accepted backend; real isolated integration environment. Static design may be reviewed earlier but cannot claim implemented API availability.

**File scope:** frontend API constants/adapters/domain group DTO/repository; new group workspace feature under `frontend/lib/features/`; existing `features/trips/`, shared expense split/member/finance widgets, payments/journal and own-debt decoders as needed; app navigation/providers; focused widget/repository/integration tests; general/financial FE contracts. Reuse current design system. No backend rule changes or dependency additions without separate approval.

**Steps:**

1. Add group adapter/types and standalone/Event entry points with distinct ID namespaces. Parse nullable eventId in own debts/proposals; continue decoding old Event responses. Do not use group ID as route Event ID.
2. Build create/list/detail/metadata/member/owner/limits states. Standalone needs no dates; required name/tag and tracking-only/lifetime choices follow server validation. Names independent; leader badge authoritative.
3. Share financial panels using canonical scope adapters, not duplicated financial calculations. Load whole-group expenses/summary; show contribution versus current debt separately. Expense multiselect uses real active IDs and exact shares; no mock-only success claims.
4. Implement conflict/loading/error/empty states, per-item member/limit partial outcomes and refetch permissions after member/owner changes. Block archived writes. Preserve own-debt/receipt access after departure.
5. Wire existing payment/offset actions, preview invalidation, immutable unknown-outcome journal per request key, receipt lookup/retry and terminal success. Refresh both affected wallet data available to the actor, debt and group summaries after success; never expose the counterparty's private wallet balance.
6. Run AT-14 with live isolated backend, including forced response loss, reload, two independent pending requests and route/consent 409. Test responsive browser/mobile layout and role/archived states. No live transfer outside test accounts.
7. Review contract/UI behavior and report evidence. Quantitative FE performance/SLA work is a separate task after UI stabilizes; basic responsiveness/errors are required here.

**Acceptance:** AT-12 client compatibility and AT-14, plus API-role smoke for OWNER/MEMBER/former/outsider. No silent mock fallback, fabricated IDs, duplicate submission after uncertain outcome, or stale preview payload differing from visible confirmation. Correct Event name vs standalone group name, null limit and negative remaining.

**Output/gate:** changed files, FE tests/browser evidence, exact API/backend revision, unresolved gaps and public activation proposal. STOP for UI/integration and separate activation approval.

## 10. Common evidence and stop conditions

Every task report includes:

1. Approved revision/scope, actual starting/ending commit and worktree diff; files changed and unrelated changes preserved.
2. Migration version(s), fixture/DB isolation, expected/actual row-count and financial comparisons; secrets omitted.
3. Exact test commands/environment options (credentials redacted), raw result locations, pass/fail/skip counts, failures and NOT RUN. No invented totals or inherited evidence from another source snapshot.
4. Review of money, roles, lifecycle, ID/route compatibility, idempotency, locking and history relevant to that slice. Note obsolete tests corrected and why.
5. Contract updates, capability state, PASS/PARTIAL/FAIL, remaining blockers and next explicit approval gate.

Stop on unapproved business reinterpretation, inconsistent migration data needing repair, unexpected historical ID/money/version changes, incomplete scope protection, unsafe test DB identity or unapproved deployment. A task may refine internal code structure within scope; it cannot choose a new budget period or loosen access/idempotency to make tests pass.

## 11. Current readiness

GB-00 approved; final decisions recorded below. GB-01 source implementation and runtime validation remain pending. Operational data is unverified.

**GB-01 is authorized by the user approval dated 2026-11-30. Stop after its implementation and validation report; GB-02 and later tasks require separate approval.**


## Final approval record ? 2026-11-30

This record supersedes proposal/gate wording in the original GB-00 evidence sections; those sections describe the prior review, not the current authorization.

| Decision | Approved resolution |
|---|---|
| D-01 | APPROVED: existing evaluation/alerts preserved; advanced evaluation and forecasts deferred | Recorded in Domain v1.1 |
| D-02 | Required trimmed name 1..255 and tag up to 32: FAMILY, FRIENDS, WORK, TRAVEL, CELEBRATION, OTHER. Event name initializes group name; standalone fallback Group #<id>; historical unknown tag OTHER. Names subsequently independent. |
| D-03 | Canonical group financial scope; preserve Trip NOT NULL UNIQUE group FK. Every Event-linked transaction has valid consistent Trip mirror during GB-02/03. Active split matches current group; retired split retains historical group. Preserve IDs, consent, fingerprints and wallet atomicity. GB-03R review only; no column removal authorized. |
| D-04 | Additive M1-M3 and maintenance deployment approved. Recheck actual migration numbering. Isolated PostgreSQL only; stop on inconsistent data; no production migration authorization. |
| D-05 | Actual outstanding obligations block archive. Event/group archive atomic; linked group cannot independently archive. Preserve history; pending proposals become STALE with notifications in assigned lifecycle phase. |
| D-06 | Canonical /api/group-budgets, preserve Event/Trip APIs and ID semantics. Nullable Event IDs for standalone. Expense-group listing defaults to STANDALONE. Shared financial logic only. |

GB-01 only is authorized. Standalone finance remains unavailable; no M2/M3, frontend changes, new forecasting or automatic phase progression.


## GB-01 execution checkpoint - 2026-11-30

Implementation candidate and V16/M1 completed; isolated Docker compilation and 42 focused/regression tests passed (0 failures/errors/skips). See [execution report](GB-01-IMPLEMENTATION-REPORT.md) for exact environment, commands, migration fixture, changed files and retained evidence. Acceptance verdict PARTIAL: broader historical financial-data upgrade, full security-filter and old-suite evidence gaps remain explicit. GB-02 not started or authorized; stop for independent review and GB-01 acceptance.


## Accepted GB-01 / GB-02 execution record - 2026-11-30

User accepted GB-01 and authorized GB-02 only. See GB-01-CHECKPOINT.md for exact pre-GB02 staging recommendation and archived file versions; no commit made. GB-02 candidate implemented with M2/V17 and 55 passing focused/regression tests; see GB-02-IMPLEMENTATION-REPORT.md. Stop for independent GB-02 review/human acceptance. No GB-03 or GB-03R execution authorized by this record.


## GB-02.1 remediation execution - 2026-11-30

R1/R2 shared-writer corrections, bounded R3 migration/HTTP evidence, R4 ordered PostgreSQL payment/move schedules, DTO mapping and membership/read consistency completed. Final affected regression run: 61 tests, zero failures/errors/skips. See [remediation report](GB-02-REMEDIATION-REPORT.md) for source manifest, exact commands, assertions, retained evidence and raw SQL parent-delete limitation. Implementation recommends PASS pending independent closure review and human acceptance. GB-03/GB-03R not executed or automatically authorized.


## GB-03 execution record - 2026-11-30

Complete saved task contract authorized execution. Candidate M3/V18, canonical allocation/debt/payment/offset/lifecycle APIs and test-only capability implemented. Final affected suite run: 72/72 pass, zero failures/errors/skips; source-matched evidence and limits in [GB-03 implementation report](GB-03-IMPLEMENTATION-REPORT.md). Public standalone finance OFF. Stop for independent GB-03 review; GB-03R/GB-04 not executed. No commit/push/deployment.


## GB-03R decision and GB-04 execution record - 2026-11-30

GB-03R ([review](GB-03R-ARCHITECTURE-REVIEW.md)) recommended retaining `transactions.trip_id`; the Product Owner approved this on executing GB-04: retain the Transaction Trip mirror, GroupBudget remains canonical, new financial logic uses `group_budget_id` where Event identity is unnecessary, no linking of an existing standalone group to a new Event, no mirror-removal migration, release consistency checks and scale measurements deferred to GB-05.

GB-04 implementation candidate: canonical group lifetime aggregation for alerts, evaluation serialized with archive/writers through the existing users -> groups -> Events lock order, standalone limit/category/member enqueue hooks, TripService comment correction; no migration. Evidence and limits: [GB-04 implementation report](GB-04-IMPLEMENTATION-REPORT.md). Awaiting independent GB-04 review.

**Added GB-05 requirements (from GB-03R):** (1) run a read-only mirror consistency query on a restored production-sized copy: every transaction whose group has a Trip must have `trip_id` equal to it, and no transaction may have `trip_id` without a group; (2) inspect database dependencies on `transactions.trip_id` with `pg_depend`/`pg_constraint`/`pg_trigger`/index catalogs, not only migration text; (3) scale measurements (EXPLAIN on Event expense list, guard discovery, alert evaluation aggregate, group summary) on production-sized data; (4) lock-cost measurement of the group-wide row locks used by financial writers.

## GB-04 acceptance record - 2026-11-30

GB-04 accepted after independent review PASS ([review](GB-04-REVIEW-REPORT.md)); affected regression 86/86, legacy `GroupBudgetAlertIntegrationTest` 17/17, four legacy failing methods confirmed pre-existing, no migration (latest V18). Local checkpoint `feat(groups): generalize budget evaluation and alert lifecycle`. The tested snapshot included the unrelated `SecurityConfig.java` modification; the commit excludes it (release security stays a GB-05 item, R-01).

**GB-05 follow-ups recorded from GB-04:**
1. Required dependencies: verify in the real application context that `FinancialMutationGuard` and `GroupAlertEvaluationJobEnqueueService` are injected everywhere they are required (the guard on the evaluator is optional-injected; the enqueue service is optional in `GroupBudgetService`/`TripService`/`TransactionService`); consider failing closed instead of silently skipping.
2. Legacy test fixture and constructor-contract maintenance: stale `FlywayMigrationIntegrationTest` (expects 4 migrations), `AlertAndNotificationPersistenceIntegrationTest` (groups without V16 name), `AlertEvaluationJobEnqueueIntegrationTest` constructor null-contract test, plus `DebtReadModelPostgresTest`/`EventMemberSummaryTest`.
3. Mirror consistency verification query (transactions.trip_id vs trips.group_budget_id) on a restored copy.
4. Actual PostgreSQL dependency inspection (`pg_depend`, constraints, triggers, indexes) for `transactions.trip_id`.
5. Migration and restore readiness: empty and V15-to-V18 restored-data rehearsal, rollback/restore procedure.
6. Measured query and lock costs: alert evaluation user/group locks, group-wide row locks, aggregates, EXPLAIN on production-sized data.
7. Release-security assessment, including the pre-existing `SecurityConfig` CSRF change.

## GB-05A acceptance record - 2026-12-01

GB-05A (targeted hardening) accepted after independent review PASS ([review](GB-05A-REVIEW-REPORT.md), [report](GB-05A-HARDENING-REPORT.md)): `FinancialMutationGuard` and the alert enqueue service are mandatory constructor dependencies; four legacy failing tests corrected; `DebtReadModelPostgresTest` and `EventMemberSummaryTest` restored on canonical fixtures. Evidence 151/151, 273 files, compact copy in `evidence/GB-05A-review/`. The tested snapshot contained the unrelated uncommitted `SecurityConfig.java` modification; the checkpoint excludes it.

Documentation consolidation for reports: [docs/report-reference/](../report-reference/README.md).

**Remaining GB-05 work (pending, not implemented):**
- **GB-05S** release security: restore/decide CSRF (the working-tree disablement is not accepted), cookie/CORS/docs/H2/schema-authority release configuration, real-filter security tests.
- **GB-05B** migration and restore rehearsal (V15-to-V18 restored data), mirror consistency query, `pg_depend`/catalog dependency inspection for `transactions.trip_id`.
- **GB-05C** measured query and lock costs (EXPLAIN, evaluation user locks, group-wide row locks).
- Follow-ups: P2 constructor-test naming/coverage (see GB-05A review section 4), optional fail-closed group enqueue in `TripService`/`TransactionService`, future Compose and end-to-end test layers ([policy](../report-reference/TESTING_AND_VALIDATION.md#5-approved-future-testing-policy-not-implemented)).

## GB-05S implementation record - 2026-12-01 (candidate, awaiting independent review)

CSRF restored (the earlier uncommitted CSRF-disabling edit is preserved as a patch in evidence), `release` profile with fail-closed startup checks, Layer-2 Compose integration and smoke, constructor-test rename. See [GB-05S-IMPLEMENTATION-REPORT.md](GB-05S-IMPLEMENTATION-REPORT.md). Evidence: 111/111 Layer 1, Compose smoke 31+6+7. Not committed. Remaining: GB-05B, GB-05C, GB-06; browser/TLS verification and Layer 3 pending.

## GB-05S.1 remediation record - 2026-12-01 (candidate, awaiting independent review)

Independent GB-05S verdict PARTIAL; remediation of R1 (per-run ownership, lock, refusal, scoped cleanup), R2 (structural release guard on the effective configuration), R3 (lifecycle/query failure propagation and attestation) and F1 (CSRF contract). See [GB-05S-REMEDIATION-REPORT.md](GB-05S-REMEDIATION-REPORT.md). Not committed. Remaining: GB-05B, GB-05C, GB-06; browser/TLS and Layer 3.

## GB-05S / GB-05S.1 acceptance record - 2026-12-01

Independent closure PASS ([GB-05S-REVIEW-REPORT §7](GB-05S-REVIEW-REPORT.md)): R1/R2/R3/F1 closed; 28/28 focused tests, 88/88 failure-injection assertions, fresh Compose smoke (main 31, restart 6, release 7, fail-closed, cleanup). Layer 2 implemented and accepted; Layer 3 pending. Disclosed limitations: original smoke exit status and image binary not independently re-checkable; no browser/TLS/proxy verification. Checkpoint: `feat(security): enforce release configuration and safe compose integration`. Remaining: GB-05B, GB-05C, GB-06, FE-SEC-01 live integration.


## Final MVP delivery decisions — 2026-12-02 (Human Owner approved)

- **Standalone GroupBudget finance** is approved MVP scope (activation remains an explicit per-environment configuration, default OFF; no public activation without owner acceptance). Reuse the existing engine; no second financial engine.
- **D1-A approved:** Personal Budget utilization and alerts keep *gross recorded expense* accounting. Allocated-share Personal Budget accounting is **not** implemented. A group expense paid by A counts fully in A's recorded expense/budget; allocations create receivables/payables; repayments never reduce gross expense or budget utilization.
- **D2-A approved:** Comprehensive **Wallet Movement History is Future Development** and entirely out of the current MVP: no `wallet_movements` table, recorder, cash-history migration, wallet-service instrumentation, historical balance reconstruction or client-side ledger, and no further feasibility study. Personal statistics use existing authoritative data only (`GET /api/finance/statistics`: gross recorded expenses, current receivables/payables, confirmed repayments received/sent).
- Implemented in the backend delivery: `GET /api/finance/statistics`; Flyway V19 (system category name repair); Vietnamese payment/offset/archive notification text; simulated Buddy Vietnamese budget parsing (`2 triệu`, `2tr`, `200k`); `BBIT_STANDALONE_FINANCE` runtime opt-in. See the FE/BE contract final MVP addendum.
