# GroupBudget Technical Design

> Current-context note (2026-12-02): the source-baseline tables and V1–V15 descriptions below belong to the original design. Current source includes V16–V18. Use [project status](../PROJECT_STATUS.md) and [final extension plan](../MVP_FINAL_EXTENSION_PLAN.md) for remaining work, and [domain v1.2](GROUP_BUDGET_DOMAIN_CONTRACT.md) for approved scope. Retain the Trip mirror and all accepted history/locking rules. The earlier phrase "payer/cash-expense semantics" means gross recorded expense totals; it is not proof of wallet cash movements. Personal Budget allocation semantics remain an owner decision.

**Version:** 1.1 — 2026-11-30 (Asia/Ho_Chi_Minh)  
**Status:** GB-00 APPROVED; GB-01 AUTHORIZED ONLY
**Authority:** [Domain Contract v1.1](GROUP_BUDGET_DOMAIN_CONTRACT.md)  
**Execution contracts:** [Implementation Plan](GROUP_BUDGET_IMPLEMENTATION_PLAN.md)

## 1. Decisions and approved boundaries

Retain `GroupBudget` / `group_budgets` as the common financial domain and `Trip` / `trips` as the existing Event representation. EventBudget is a contextual term, not a new entity. Add no second ledger, inheritance hierarchy, distributed lock or dependency.

Proposed design: nullable `transactions.group_budget_id` becomes the canonical shared financial scope. Splits and offset proposals receive required group scope. Reuse allocation, debt, payments, offsets and notifications. Keep all financial IDs and existing `trip_id` columns as compatibility/provenance fields. Event endpoints resolve Event ID to group ID and delegate. Personal expenses have no group.

Use a coordinated maintenance deployment, not mixed old/new writers. Standalone expense creation stays disabled until financial, lifecycle, alert and acceptance gates pass. Metadata-only group management does not imply financial readiness.

| Domain Contract rules (not task IDs) | Design obligation |
|---|---|
| GB-01..04, GB-11 | One common group; preserve Trip NOT NULL UNIQUE FK; transaction has zero or one group (§3–4) |
| GB-05..07 | Event atomically creates its own group; no attach-existing-group or detach-group operation (§5–7) |
| GB-08..10 | Archive Event and group together, only without outstanding obligations, preserving history (§6) |
| GB-12..13 | Required name/tag; fixed validated tag set including OTHER (§4.1) |
| GB-14..15 | Standalone tracking-only/lifetime; no monthly reset or standalone forecast (§8) |
| GB-16..18 | Initial group name copies Event name; later names independent; Event UI uses Trip.name (§5, §7) |

**D-01 - APPROVED WITH CLARIFICATION:** Preserve existing Event/personal evaluation and alerts. No new date-based Event evaluation; advanced Event Evaluation, Event Forecast and Standalone Forecast deferred. See Domain Contract v1.1.

## 2. Source baseline and evidence

Branch `feat/ai-interface`; HEAD `a1c0a3b7f1a4e3ea12c2941fc92975b5eac10a7c`. Initial worktree: pre-existing modification to `backend/src/main/java/com/budgetbuddy/config/SecurityConfig.java`, and untracked `docs/group-budget/`. Preserve unrelated edits. Migrations present: V1–V15; recheck the latest version before reserving new migration numbers.

Domain Contract SHA-256: `22CB21FE3AC99E0D95A0E4C5AD31B843280306DFB055720B3EF92E5074154338`.

BB-BACKEND-AUDIT-01 findings were rechecked against relevant source. No DB introspection, build, test, HTTP request or migration was run in GB-00. Current ERD is verified against migration source, not a deployed DB. Transitional/target ERDs are proposals checked against that baseline, not implemented schemas. Line numbers below belong to this inspection and may move later.

| Ref | Verified evidence |
|---|---|
| E01 | [V1](../../backend/src/main/resources/db/migration/V1__initial_schema.sql), lines 108–193: nullable positive group limit, required owner, Trip NOT NULL UNIQUE group FK, optional transaction Trip, group-scoped membership/limits. OWNER index guarantees at most one OWNER, not existence or equality to owner_id. |
| E02 | [V7](../../backend/src/main/resources/db/migration/V7__wallets_event_splits_and_activity_catalog.sql), lines 43–66: wallet/payer fields and required transaction/Trip/user on splits. |
| E03 | [V10](../../backend/src/main/resources/db/migration/V10__payment_and_soft_deletion_foundation.sql), lines 3–68: archive, soft deletion, receipts, installment/request uniqueness, Trip proposals and allocations. |
| E04 | [V12](../../backend/src/main/resources/db/migration/V12__retain_superseded_expense_allocations.sql), lines 1–29: retained retired splits, active-only uniqueness, preaggregated debt view. [V13](../../backend/src/main/resources/db/migration/V13__receiving_route_versions.sql): routing versions separate from obligation versions. |
| E05 | [GroupBudgetEntity](../../backend/src/main/java/com/budgetbuddy/event/GroupBudgetEntity.java), lines 20–42: archive filtering, no name/tag. [GroupBudgetRepository](../../backend/src/main/java/com/budgetbuddy/event/GroupBudgetRepository.java), lines 9–11: owner finder, not member-aware public listing. |
| E06 | [TripService](../../backend/src/main/java/com/budgetbuddy/event/TripService.java), lines 125–158, 238–254: atomic creation and archive both entities after debt check. Lines 425–446: role, ownerId and Trip.createdBy updated on ownership transfer. |
| E07 | [TripService](../../backend/src/main/java/com/budgetbuddy/event/TripService.java), lines 333–404: all-member expenses and REPEATABLE_READ summary. Lines 585–638: moving/detaching retires splits retaining historical Trip. |
| E08 | [TransactionService](../../backend/src/main/java/com/budgetbuddy/transaction/TransactionService.java), lines 122–207, 218–312, 319–420: Trip validation, enqueue, allocation and personal/shared deletion branch. [TransactionEntity](../../backend/src/main/java/com/budgetbuddy/transaction/TransactionEntity.java), lines 87–100, 194–196: nullable field presence tracking. |
| E09 | [EventExpenseAllocationService](../../backend/src/main/java/com/budgetbuddy/event/EventExpenseAllocationService.java), lines 30–43, 57–121: paid/offset immutability, recorder=payer, active participants, exact allocation, retirement. |
| E10 | [DebtQueryService](../../backend/src/main/java/com/budgetbuddy/payment/DebtQueryService.java), lines 32–72: own obligations after departure; membership/debt in one SQL snapshot. |
| E11 | [MemberPaymentService](../../backend/src/main/java/com/budgetbuddy/payment/MemberPaymentService.java), lines 14–20, 60–144, 161–171: DTOs, replay fingerprint, versions, installments, atomic two-wallet payment/notifications. |
| E12 | [DebtOffsetService](../../backend/src/main/java/com/budgetbuddy/payment/DebtOffsetService.java), lines 11–14, 53–75, 95–113, 121–167: exact bilateral consent, allocations, party access, STALE. |
| E13 | [FinancialMutationGuard](../../backend/src/main/java/com/budgetbuddy/payment/FinancialMutationGuard.java), lines 25–100: users then Trips, discovery/recheck. [AuthService](../../backend/src/main/java/com/budgetbuddy/auth/AuthService.java), lines 198–235: ownership/debt closure checks. |
| E14 | [GroupAlertEvaluationService](../../backend/src/main/java/com/budgetbuddy/alert/GroupAlertEvaluationService.java), lines 95–140, 173–217: no Trip means zero spending; actual/category overrun, no Event-date window. [AlertEvaluationService](../../backend/src/main/java/com/budgetbuddy/alert/AlertEvaluationService.java), lines 106–116: personal calendar-month aggregation. |
| E15 | [GroupAlertEvaluationWorkerService](../../backend/src/main/java/com/budgetbuddy/alert/GroupAlertEvaluationWorkerService.java), lines 102–128; [GroupAlertJobLeaseService](../../backend/src/main/java/com/budgetbuddy/alert/GroupAlertJobLeaseService.java): evaluation and DB-time fenced acknowledgement commit together. |
| E16 | [TripController](../../backend/src/main/java/com/budgetbuddy/event/TripController.java), lines 24–287; [DebtController](../../backend/src/main/java/com/budgetbuddy/payment/DebtController.java), lines 12–16; [MemberPaymentController](../../backend/src/main/java/com/budgetbuddy/payment/MemberPaymentController.java), lines 13–34; [DebtOffsetController](../../backend/src/main/java/com/budgetbuddy/payment/DebtOffsetController.java), lines 14–23: actual routes. |
| E17 | [FE/BE contract](../FRONTEND-BACKEND-CONTRACT.md), lines 124–155: aliases/IDs, owner vs recorder rights, per-item mutations and historical debt. [Financial contract](../FRONTEND-FINANCIAL-ACTION-CONTRACT.md): payment recovery. |
| E18 | [Persistence tests](../../backend/src/test/java/com/budgetbuddy/TripAndGroupBudgetPersistenceIntegrationTest.java), lines 198–214, 358–397: standalone record/cardinality. [Old service tests](../../backend/src/test/java/com/budgetbuddy/TripAndGroupBudgetServiceIntegrationTest.java), lines 564–641: stale hard-delete expectations. |
| E19 | [MemberPaymentPostgresTest](../../backend/src/test/java/com/budgetbuddy/event/MemberPaymentPostgresTest.java), lines 148–234, 296–444, 446–497: rollback/concurrency/history scenarios. [GroupExpensePostgresAcceptanceTest](../../backend/src/test/java/com/budgetbuddy/event/GroupExpensePostgresAcceptanceTest.java), lines 41–112: allocation/wallet rollback. Source inspected; NOT RUN. |
| E20 | [AgentToolExecutor](../../backend/src/main/java/com/budgetbuddy/ai/AgentToolExecutor.java), around line 348; [AiBuddyService](../../backend/src/main/java/com/budgetbuddy/ai/AiBuddyService.java), around line 758: Event creation through TripService needs metadata defaults too. No AI/RAG redesign. |

## 3. Current, transitional and target ERDs

Common relationships omitted from repeated diagrams: users own groups/wallets; membership PK is `(group_budget_id,user_id)`; category limit PK is `(group_budget_id,category_id)`; transactions retain user/category/wallet/payer. No ID conversion.

### 3.1 Current physical schema, V1–V15

```mermaid
erDiagram
    GROUP_BUDGETS ||--o| TRIPS : "NOT NULL UNIQUE group_budget_id"
    GROUP_BUDGETS ||--o{ GROUP_BUDGET_MEMBERS : has
    GROUP_BUDGETS ||--o{ GROUP_BUDGET_CATEGORY_LIMITS : limits
    TRIPS o|--o{ TRANSACTIONS : "nullable trip_id"
    TRIPS ||--o{ EVENT_EXPENSE_SPLITS : "required trip_id"
    TRANSACTIONS ||--o{ EVENT_EXPENSE_SPLITS : allocates
    EVENT_EXPENSE_SPLITS o|--o{ MEMBER_PAYMENTS : "nullable debt_split_id"
    TRIPS ||--o{ DEBT_OFFSET_PROPOSALS : scopes
    DEBT_OFFSET_PROPOSALS ||--o{ DEBT_OFFSET_ALLOCATIONS : contains
    EVENT_EXPENSE_SPLITS ||--o{ DEBT_OFFSET_ALLOCATIONS : references
```

DB membership is zero-to-many; service creation ensures an OWNER. Hard-delete cascades group -> Trip/members/limits, not Trip -> group; transaction.trip_id has SET NULL. Payment/proposal FKs restrict some hard deletions. Archive updates timestamps, not cascades. An archived Trip still occupies its unique group reference.

### 3.2 Transitional: GB-02 complete, standalone finance disabled

```mermaid
erDiagram
    GROUP_BUDGETS {
        int id PK
        string name "required"
        string tag "fixed code"
    }
    GROUP_BUDGETS ||--o| TRIPS : "unchanged unique FK"
    GROUP_BUDGETS o|--o{ TRANSACTIONS : "new canonical group_budget_id"
    TRIPS o|--o{ TRANSACTIONS : "compatibility FK"
    TRIPS ||--o{ EVENT_EXPENSE_SPLITS : "still required in GB-02"
    TRANSACTIONS ||--o{ EVENT_EXPENSE_SPLITS : allocates
    EVENT_EXPENSE_SPLITS o|--o{ MEMBER_PAYMENTS : settles
    TRIPS ||--o{ DEBT_OFFSET_PROPOSALS : "still required in GB-02"
    DEBT_OFFSET_PROPOSALS ||--o{ DEBT_OFFSET_ALLOCATIONS : contains
    EVENT_EXPENSE_SPLITS ||--o{ DEBT_OFFSET_ALLOCATIONS : references
```

GB-01 adds metadata/management. GB-02 backfills transaction scope and changes all writers; Event allocation/debt still uses populated Trip mirrors. No standalone expense is allowed via HTTP, AI, attach/detach or internal services. No old binary may write Trip-only rows after canonical readers/constraints switch.

### 3.3 Target for this delivery, including compatibility columns

```mermaid
erDiagram
    GROUP_BUDGETS ||--o| TRIPS : "unchanged NOT NULL UNIQUE FK"
    GROUP_BUDGETS ||--o{ GROUP_BUDGET_MEMBERS : has
    GROUP_BUDGETS ||--o{ GROUP_BUDGET_CATEGORY_LIMITS : limits
    GROUP_BUDGETS o|--o{ TRANSACTIONS : "nullable canonical FK"
    GROUP_BUDGETS ||--o{ EVENT_EXPENSE_SPLITS : "required historical scope"
    GROUP_BUDGETS ||--o{ DEBT_OFFSET_PROPOSALS : "required scope"
    TRIPS o|--o{ TRANSACTIONS : "optional compatibility FK"
    TRIPS o|--o{ EVENT_EXPENSE_SPLITS : "optional compatibility FK"
    TRIPS o|--o{ DEBT_OFFSET_PROPOSALS : "optional compatibility FK"
    TRANSACTIONS ||--o{ EVENT_EXPENSE_SPLITS : allocates
    EVENT_EXPENSE_SPLITS o|--o{ MEMBER_PAYMENTS : settles
    DEBT_OFFSET_PROPOSALS ||--o{ DEBT_OFFSET_ALLOCATIONS : contains
    EVENT_EXPENSE_SPLITS ||--o{ DEBT_OFFSET_ALLOCATIONS : references
```

Retain physical name `event_expense_splits`. A retired split can retain a different group from its transaction's current group after a move. Proposal history still references that split. Do not force ALL historical splits to match current transaction scope.

## 4. Schema and migration contract

### 4.1 Columns, constraints and indexes

| Object | Proposal |
|---|---|
| group_budgets | Add `name VARCHAR(255) NOT NULL`, trimmed nonempty; `tag VARCHAR(32) NOT NULL` with matching DB CHECK/Java validation. Approved exact codes: FAMILY, FRIENDS, WORK, TRAVEL, CELEBRATION, OTHER. Keep owner, nullable-positive BIGINT limit, archive/audit fields. No dates, persisted mode or monthly period. |
| Historical metadata | Linked group name from its Trip, including archived rows; unlinked legacy name `Group #<id>`. All historical tags OTHER, never inferred from names. Requires D-02 approval. New standalone requests supply name/tag; legacy Event callers without tag get OTHER. |
| transactions | Add nullable INTEGER group FK, NO ACTION on delete. Keep trip_id. CHECK `trip_id IS NULL OR group_budget_id IS NOT NULL`; composite FK `(trip_id,group_budget_id)` -> `trips(id,group_budget_id)` prevents conflicting non-null associations. Add required referenced UNIQUE pair on trips, retaining unique(group_budget_id). |
| event_expense_splits | Add required INTEGER group FK, NO ACTION; relax trip_id to nullable, same optional composite Trip/group FK. Keep IDs, retirement, money, routing/obligation versions and active unique `(transaction_id,user_id) WHERE retired_at IS NULL`. |
| debt_offset_proposals | Add required INTEGER group FK, NO ACTION; nullable trip_id and composite Trip/group FK. Preserve IDs, request uniqueness, statuses, participants and timestamps. |
| member_payments / allocations / notifications | No copied records/new ledger. Keep keys/fingerprints/versions. Payment scope derives from split; direct transfer is not a group expense. No group column needed on member_payments. |
| Query indexes | Proposed transactions `(group_budget_id,date,id) WHERE deleted_at IS NULL`; splits `(group_budget_id,user_id,id) WHERE retired_at IS NULL`; proposals `(group_budget_id,id)`; membership `(user_id,group_budget_id) WHERE left_at IS NULL` if no equivalent. Retain old indexes; add further category/party indexes only after representative EXPLAIN evidence. |

Transaction Trip mirrors are required and consistent for Event-linked groups during GB-02/03; standalone transactions have null Trip. Group remains canonical scope. GB-03R is read-only; removal needs separate approval. New writers populate the linked Trip or null for standalone; any non-null mirror must match group by FK. A null transaction mirror for an Event-linked group is invalid during GB-02/03; reject it. Event reads resolve group ID. Do not retain Trip-only financial predicates.

Proposed narrow DB consistency checks (D-03):

1. Deferred constraint checks on split writes and parent transaction scope/deletion changes require each **non-retired** split to have the same non-null group as its non-deleted parent at commit. Check final state after retire/update/insert, not an intermediate flush. Retired splits are exempt; legacy expenses without splits remain representable.
2. Deferred constraint checks on offset allocation writes and proposal/split scope changes require proposal and referenced split to have the same group, including retired history. Historical proposals do not require currently active splits.

These checks contain no money movement or allocation arithmetic. Test both child and parent changes, including deletion, not INSERT alone. Split/proposal scopes are immutable after creation; expense moves retire old splits. Do not copy group IDs onto every association to avoid two focused scope checks. Business writers must still take §6 locks; deferred validation alone is not a replacement for concurrency control.

Exactly one active OWNER matching group.ownerId is a **service invariant under locks**; the DB index only enforces at most one OWNER. Keep matching Trip.createdBy on ownership transfer for compatibility, despite its name. Preflight/tests verify owner existence/equality; do not claim the DB already guarantees it.

### 4.2 Debt view and single accounting path

Add authoritative `group_debt_balances` using V12 arithmetic with group_budget_id and nullable trip_id. Preaggregate payments/count and APPLIED offsets **per split** before joining. Match active split/transaction by group. Exclude deleted expenses, retired splits, zero and self-funded shares. Retained history is not live debt.

Keep `event_debt_balances` as a projection over this view restricted to event-linked groups, with existing column order/names/types. Resolve Event through trips.group_budget_id, not optional mirrors. Do not maintain a second debt calculation.

Preserve `originalAmount = paidAmount + offsetAmount + legacySettledAmount + remainingAmount`, nonnegative balances and paymentCount 0..3. Spending is live expense amounts once. Payments/offsets reduce debt, not spending; transfers are not expenses. Keep personal reporting's current payer/cash-expense semantics; do not replace personal expense amounts with fairShare.

### 4.3 Migration units and preflight

These are logical units, not reserved Flyway versions or runnable SQL. Add new migrations after the latest branch version (currently V15); never edit V1–V15 or Flyway history.

| Unit / task | Contents | Validation |
|---|---|---|
| M1 / GB-01 | Add nullable metadata, explicit backfill, then constraints; update every Event creation path | Active/archived metadata valid; owner/member/Trip agreement; no final default hiding missing standalone input |
| M2 / GB-02 | Backfill transaction group from its own stored Trip, including deleted rows; group/composite FKs and indexes | Personal rows stay null; IDs/money/date/wallet and Event spending unchanged |
| M3 / GB-03 | Backfill splits/proposals from **their own stored Trip**, including retired/resolved rows; relax Trip nullability; scope checks; group view and compatibility projection | Preserve IDs, receipts, live debts, pending exact plans/versions and retired historical group |

Preflight uses physical SQL/JDBC including archived/deleted/retired rows, not filtered Hibernate repositories. Inspect FK/cardinality, OWNER existence/equality, Trip.createdBy, archive pairing, unmappable associations, active split-parent mismatch, proposal-allocation scope mismatch, debt equation/nonnegative remaining, installment limits and counts/totals. Review Trip predicates in `transactions_requiring_review` and related queries. Report legacy unallocated expenses; do not guess splits or claim all legacy data is reconciled.

Require an active OWNER/account for an **active** group. An archived group's historical OWNER may legitimately have left or closed their account; preserve that state rather than reopening accounts/memberships or treating it as an active-group violation. Check historical identity/FK consistency separately. Nullable mirrors are not standalone classification: classify a group using the actual Trip reference, including archived Trips.

Financial/ownership inconsistency stops migration with row IDs/reasons. No automatic duplicate deletion, owner choice, allocation repair, payment inference or settled-flag rewriting. Obtain separate data-repair approval. Approved OTHER/name fallbacks are not permission to repair finances.

### 4.4 Deployment and recovery

- Reconfirm source/schema, row counts, restored representative data, backup/restore evidence and downtime capacity. These operational facts are NOT VERIFIED in GB-00.
- Drain requests/in-flight transactions and stop all app writers, schedulers, workers and external writers. One migrator runs the unit and validations; migration plus matching binary is one deployment gate. No old Trip-only writers resume.
- Restart matching code with standalone finance disabled; run Event/personal regression before restoring normal traffic. Every task boundary keeps Event features usable.
- Retain audit triggers/sequences. Backfill may advance updated_at; record that expected effect. Preserve created_at, expense date, settlement timestamps, IDs, amounts, receipts and consent versions. Do not disable triggers to fake unchanged audit data. **Approved GB-03.1 M3-only exception (2026-11-30):** normalization backfill may preserve historical updated_at by disabling only the V17 split audit trigger `trg_event_expense_splits_audit`, re-enabling it within the same Flyway transaction. Proposals have no audit trigger to suspend. Never disable all USER, FK or financial integrity triggers. Verify timestamp preservation, enabled trigger states and late-DDL rollback. This exception does not establish a general audit bypass.
- Failed transactional migration must not partially commit. After successful migration, prefer forward correction; do not remove Flyway history or assume binary downgrade safety. Restore requires approved maintenance recovery and must not silently discard post-release payments.
- Once standalone finances exist, old Trip-only code is unsafe. Disabling the capability is not DB rollback; reads, receipt replay and settlement must still work.
- If measured volume cannot fit maintenance, reopen D-04 for online migration design; do not improvise dual writers/backfill synchronization.

## 5. Service responsibilities and write normalization

Keep existing classes/packages where practical. Group-oriented methods do not require repository-wide naming changes.

| Component | Target responsibility |
|---|---|
| New GroupBudgetService in event package | Standalone/internal Event group creation; metadata, membership, transfer, limits, authorized lookup and shared archive validation |
| TripService | Event name/dates, atomic new Event/group and paired archive; adapters to group operations; no duplicate finance rules |
| TransactionService | Single wallet/expense path; normalize scope, validate payer/category/wallet, allocation, soft deletion, old/new group enqueue |
| EventExpenseAllocationService | Shared implementation despite legacy name; group membership/locking; equal/manual rules; retain retired scope |
| DebtQueryService | Canonical group view, group/own authorized access and Event adapter |
| MemberPaymentService | Same atomic wallet/receipt/notification flow, replay, routing and installments; lock debt.groupId |
| DebtOffsetService | Same bilateral consent/allocations and resolution; group-scoped with Event adapter |
| FinancialMutationGuard | Complete users/groups/Events discovery and shared lock order before financial changes |
| AuthService | Closure discovery includes standalone ownership, membership, expenses and obligations; preserve history |
| Alert services | Existing group queue/states/lease fence; group totals, Event-aware display names |

Normalization and invariants:

- Event routes take Event IDs; group routes take group IDs. Never pass groupId to forEvent because both are integers.
- Create with tripId only: derive group. groupBudgetId only: authorize group and derive linked Trip. Both non-null must agree, otherwise 400; never silently prefer a conflicting field.
- Update: both omitted retains scope; explicit group null detaches; legacy explicit trip null retains detach meaning. Explicit null on one field plus explicit non-null other scope is 400. Matching non-null fields allowed. Track omission separately from null, as current transaction updates do.
- Personal/shared classification is groupBudgetId null/non-null, not tripId. Archived shared expenses cannot be changed through a personal route.
- Expense attach/detach is not the forbidden GroupBudget–Event attach/detach. Preserve unpaid recorder-only reassociation rules and target active-membership checks. Lock source/target before changing either; no other user's expense attachment.
- Retire allocations while expense still has old scope; change association; allocate in target. Paid/applied-offset/legacy-settled expenses cannot move/edit/delete. Retired scope stays immutable. Association-only changes never debit/credit wallets.
- Shared expense delete is group OWNER-only, refunds original expense wallet once; OWNER does not acquire another recorder's edit rights. Amount/wallet edits use existing delta logic.
- Recheck actor/membership after locks. Payer=recorder, wallet owned/active, category exists and allowed by current system/private policy. Group membership does not expose another user's wallets/private categories. Category-limit ownership moves from Trip.createdBy to group.ownerId without a shared category catalog.
- All new group expenses receive valid allocation atomically. Legacy unallocated rows remain identified, not auto-settled.

### 5.1 Capability boundary

Propose `budgetbuddy.groups.standalone-financial-enabled=false`. While false, standalone expense/allocation create/update/attach/move/delete is denied in the common service across all entry points with 409 GROUP_FINANCE_NOT_ENABLED. Event finance remains available. Metadata/membership work after GB-01; configured limits do not imply alerts are integrated before GB-04.

Before groupBudgetId is supported on the transaction entity, recognize/reject attempted standalone scope at the request boundary; do not silently ignore it and create a personal expense. Enable only in isolated GB-03/04 acceptance tests. Public enablement needs GB-05 approval and compatible clients (§7.4). Turning it off after use preserves reads, replay and payment/offset settlement of existing debts. No user-level experiment framework needed.

## 6. Authorization, concurrency and lifecycle

### 6.1 Rights

All requests require an active authenticated account. Roles are evaluated by backend, never accepted from client.

| Action | Rights |
|---|---|
| Active group metadata/members/all expenses/summary | Active OWNER or MEMBER; no broad former/outsider access |
| Metadata/limits, add/remove member, transfer/archive | Active OWNER; successor active member; OWNER cannot remove/leave itself without transfer |
| Create expense | Active member, recorder=payer, own permitted wallet/category, valid participants |
| Edit/attach/detach expense | Recorder only, editable/unpaid and mutable scope; target active membership. Preserve existing recorder-specific historical rights, without new broad former-member reads |
| Soft-delete shared expense | Active OWNER only, unpaid/editable, never archived |
| Read group debts | Active: all; former: own debtor/creditor rows; outsider denied |
| Payment / receiving wallet | Debtor / creditor respectively, including former members with own debt; no owner proxy payment |
| Offset list/preview/propose/resolve | Parties only; historical members retain settlement access; exact consent/resolve roles preserved |

Archived metadata/expense lists remain hidden as current Event APIs do; no new archive browser. Own debts/receipts/proposals retain authorized access through SQL intentionally including archived scopes. Group debt reads mirror Event historical rules. A cached active flag must never authorize debts committed after departure: authorize/select in one SQL or consistent snapshot.

### 6.2 One lock order

All business writers, including legacy Event adapters, use:

`users ascending -> group_budgets ascending -> existing trips ascending -> transactions ascending -> proposals ascending -> splits ascending -> wallets ascending`.

Discover complete scope first: actor, counterparties/new members/new owner, source/target groups and linked Events, historical members, owners/payers/debt participants. Preserve historical discovery for closure. Lock, then rediscover with current JDBC reads; changed/expanded scope aborts 409 FINANCIAL_SCOPE_CHANGED without effects. Never acquire extra user/group locks late. Nested calls reuse a complete held scope, not expand it after lower-order locks. Refresh previously read JPA entities after locking to avoid cached stale state.

Current payment locks wallets before updating splits; generalization must explicitly lock needed splits first and update old Event paths too. Offset resolve locks proposal before splits. Direct transfers use users then wallets. New group creation locks actor first; new uncommitted rows have no external contenders. Group row serializes archive against expense/member/ownership/settlement. Closure includes standalone groups/obligations.

Wallet changes, receipt/key, debt version and durable notifications share one transaction; no network under locks. Writes use current reads after locks, not a stale REPEATABLE_READ write snapshot. Multi-query group summaries use REPEATABLE_READ; list authorization/data share one statement snapshot. A read authorized before departure may return that snapshot, never later data using a stale role.

### 6.3 Archive and workers

1. Event DELETE locks full scope, verifies OWNER, archives Event/group together. Standalone DELETE uses group scope. Direct group DELETE on event-linked group returns 409 EVENT_ARCHIVE_REQUIRED; never leave active Event with archived group.
2. Check canonical obligations under lock: any nonzero remaining blocks. A->B 100 and B->A 100 still block despite net zero. Negative/inconsistent balance is an integrity error, not settled.
3. Proposed D-05: remaining PENDING proposals become STALE with existing per-party durable notifications in the archive transaction. Never apply consent automatically; retain rows.
4. No wallet mutation for archive. The new standalone DELETE may return 204 again after historical-owner verification; retain the existing Event DELETE not-found behavior on an already hidden archived Event. Both cases leave rows untouched and produce no duplicate notifications. Entity invisibility is not proof of deletion. Expense first means archive sees debt; archive first means expense rejects. Self-funded/no-debt expense may precede archive normally.
5. Alert evaluation serializes with archive using users-before-group ordering for recipients (system operation, no actor-role check). This avoids group-lock then user-FK lock inversion against financial writers. Claim transaction completes before evaluation. Evaluation and fenced acknowledgement remain atomic with DB-time lease checks.
6. Work evaluated after archive is acknowledged no-op, no new breach effect. Previously committed notifications remain history and may finish delivery; no retroactive deletion. Do not rewrite FCM/subscription behavior.

## 7. Proposed API and FE contracts

### 7.1 Group routes

All paths have `/api` prefix. IDs are positive integers. VND is whole-number Long; reject fractional JSON at HTTP boundary. totalLimit null means tracking-only; zero/negative is 400. No group currency/period override.

| Method/path | Request | Response / authorization |
|---|---|---|
| POST /group-budgets | `{name,tag,totalLimit?}`; trimmed name 1..255, exact uppercase code; omitted limit=null; reject ownerId/Event/membership inputs | 201 GroupDto + Location; standalone+actor OWNER atomic |
| GET /group-budgets?kind=STANDALONE\|EVENT_LINKED\|ALL | Default STANDALONE; active groups, stable ID order | 200 GroupDto[] for active membership; [] valid |
| GET /group-budgets/{gid} | — | 200 GroupDto; active member; missing/archived 404 |
| PATCH /group-budgets/{gid} | `{name?,tag?}`; at least one, omission unchanged, null invalid | 200 GroupDto; OWNER |
| PUT /group-budgets/{gid}/budget | `{totalLimit:integer|null}`, field required | 200 GroupDto; OWNER; last serialized write wins |
| GET /group-budgets/{gid}/members | — | 200 TripMemberDto[]; active members |
| POST /group-budgets/{gid}/members | `{userId?,email?}`; at least one, both identify same active account | 201 member DTO; OWNER; active duplicate 409; rejoin same composite row |
| DELETE /group-budgets/{gid}/members/{uid} | — | 204; OWNER; cannot remove OWNER; sets left_at |
| POST /group-budgets/{gid}/leave | — | 204; MEMBER; OWNER transfers first |
| POST /group-budgets/{gid}/transfer-ownership | `{userId}` | 200 GroupDto; active successor, atomic role/owner changes |
| GET /group-budgets/{gid}/budget/categories | — | 200 GroupBudgetCategoryLimitDto[] |
| PUT/DELETE /group-budgets/{gid}/budget/categories/{cid} | PUT `{limit:positive integer}` | 200 limit DTO / 204; OWNER; category visibility checks |
| GET /group-budgets/{gid}/transactions | — | 200 TransactionDto[] for whole authorized group |
| GET /group-budgets/{gid}/transactions/{tid}/splits | — | 200 active split DTO[]; transaction belongs to route group |
| POST/DELETE /group-budgets/{gid}/transactions/{tid} | — | 200 TransactionDto / 204; attach/detach own editable expense |
| GET /group-budgets/{gid}/members/summary | — | 200 EventMemberSummaryDto[], historical participants and active flag |
| GET /group-budgets/{gid}/summary | — | 200 GroupSummaryDto, one snapshot; active member |
| DELETE /group-budgets/{gid} | — | 204 standalone archive; linked group 409 EVENT_ARCHIVE_REQUIRED |
| GET /group-budgets/{gid}/debts | — | 200 DebtBalance[]; active all, former own; history rules §6 |
| GET /group-budgets/{gid}/debt-offset-proposals | — | 200 Proposal[] involving actor only |
| GET /group-budgets/{gid}/debt-offset-proposals/preview?counterpartyUserId={uid} | — | 200 Preview; this pair's reciprocal debts in this group |
| POST /group-budgets/{gid}/debt-offset-proposals | `{counterpartyUserId,idempotencyKey,expectedPlan}` | 200 Proposal; existing Event replay/status semantics |

No second expense creation engine: extend existing POST/PUT `/transactions` with groupBudgetId and §5 normalization; retain status/response semantics. GET `/transactions` stays actor-history scoped. Global DELETE `/transactions/{id}` soft-deletes; group-route DELETE above only detaches. No bulk member/limit transaction is promised. Initially retain unpaginated list style; measure scale risk rather than truncating accounting totals.

### 7.2 DTOs

- `GroupDto`: id, name, tag, ownerId, totalLimit nullable, eventId nullable, derived kind STANDALONE/EVENT_LINKED, actorRole OWNER/MEMBER, createdAt, updatedAt. No persisted kind/fake dates. Active membership DTO only; no fabricated active role for historical debt responses.
- `GroupSummaryDto`: groupBudgetId, totalLimit nullable, totalSpent, remainingBudget nullable, activeMemberCount, totalOutstandingDebt, unallocatedAmount. Remaining=limit-spent, may be negative, null without limit. Outstanding sums each obligation once, not both payables and receivables. No category-breakdown field initially; existing category-limit/expense endpoints remain. Do not assume category limits sum to overall limit.
- Transaction DTO/response gains nullable groupBudgetId; keeps nullable tripId and existing fields. Split DTO preserves existing fields, adds groupBudgetId/nullable tripId; no foreign wallet balance exposure.
- Member summary preserves totalPaid (expense payer total), fairShare (allocated responsibility), netBalance (paid-share), outstandingPayable/Receivable (after payments/offset), unallocatedAmount, transactionCount, role and active. A settled creditor may retain positive netBalance; never drive archive/payment from it.
- DebtBalance adds required groupBudgetId; eventId becomes nullable Integer internally. Preserve debt/transaction/party IDs, original/paid/offset/legacySettled/remaining amounts, paymentCount, receivingWalletId, version and status. Event rows keep non-null eventId; standalone null, never zero or group ID as Event ID.
- Proposal adds groupBudgetId and nullable eventId; keeps id, parties, amount, status and allocations. Preview stays `{amount,allocations:[{debtId,amount,expectedVersion}]}`. Each direction sums to amount; combined allocations sum to **2 * amount**. Preserve canonical ordering/exact comparison.
- PaymentRequest, Destination and Receipt remain E11 shapes. Routing tokens stay opaque; obligation and route versions remain distinct.

### 7.3 Payment, offsets, errors and retries

Retain global `/debts/mine`, `/debts/{id}/receiving-wallet`, `/debts/{id}/payments`, `/wallet-transfers`, receipt/by-request-key and `/debt-offset-proposals/{id}/{accept|reject|cancel}` routes. No duplicate implementations per group. Sender selects own active VND source; creditor controls receiving wallet; sender confirms resolved wallet ID/route token, not arbitrary foreign wallet IDs.

Payment: debtor only; positive amount <= remaining; at most three successful installments, third clears remainder. Debit+credit+receipt/key+debt version+two notifications all-or-nothing. Preserve `(sender_user_id,request_key)` and the **existing fingerprint algorithm**: do not add group ID to old fingerprints and break replay. Same key/body returns receipt; changed body 409; rollback leaves no successful receipt/key. Direct transfers never implicitly settle debt.

Offset: recompute exact amount/ordered allocations/versions under group lock before proposal; mismatch 409 with no proposal/notification, including equal total/different allocations. Change after creation -> STALE at accept, no application. Group replay checks scope/counterparty/original expectedPlan; Event adapter resolves same group. Keep pending plans/versions during migration. Routing X->Y->X invalidates old payment destinations, not offset consent. Offset moves no wallet money.

New group expected-error shape: `{status,code,message}`. Preserve legacy global fields/handlers; no system-wide error rewrite. Proposed codes: 400 INVALID_GROUP_INPUT/INVALID_SCOPE/INVALID_AMOUNT; 401 AUTHENTICATION_REQUIRED; 403 GROUP_ACCESS_DENIED; 404 GROUP_NOT_FOUND; 409 GROUP_ARCHIVED/GROUP_HAS_OUTSTANDING_DEBT/EVENT_ARCHIVE_REQUIRED/FINANCIAL_SCOPE_CHANGED/GROUP_FINANCE_NOT_ENABLED. Financial conflicts stay 409. Never expose SQL/constraints. For unauthenticated requests, retain the existing security-entry-point 401/message shape; FE must not require a code on that pre-controller response.

No idempotency guarantee is added for group/expense creation. Disable duplicate submit; ambiguous create POST requires reconciliation, not automatic retry. Metadata/limits are not monetary requests; remove/rejoin sequences are not globally idempotent. Payment/proposal journals store immutable body per actor+request key, typed group/Event/direct scope. Retry original key/body; lost response is unknown; lookup 404 alone does not prove no in-flight request. Success read-only, definite failure notified, unknown recoverable.

### 7.4 Compatibility and FE obligations

- Keep Event/Trip aliases, IDs and existing request/response/status semantics. Old create without tag gets OTHER in shared service, including AI callers; no fake Event ID for standalone.
- Event create always allocates new group/OWNER. Event update changes Trip.name only; group PATCH changes group.name only. Event UI uses Trip.name; standalone UI group.name. Badge uses group.ownerId/role, not presumed immutable creator.
- Event group operations resolve once and delegate. Old `/settle` stays rejected. No group-Event attach/detach capability.
- Preserve legacy DTO envelopes and validation/status behavior at the adapter boundary; new GroupDto and stricter new-group required-field rules do not replace old Event budget/member DTOs. For example, an existing Event duplicate-member validation must not silently acquire a new status just because the group endpoint defines 409. Capture route-specific golden HTTP tests before sharing services; translate errors at the adapter, not by duplicating business logic.
- Additive fields only on Event responses. Shared own-debt/proposal consumers must tolerate standalone eventId:null before public activation. Do not hide valid debt to accommodate old decoders. GB-06/client compatibility is an activation gate; Event-only routes keep non-null IDs.
- Separate standalone/Event navigation and cache ID namespaces; shared financial panels allowed. Load authorized whole-group data instead of filtering personal transactions.
- Multi-select: nonempty unique active participant IDs, exact manual sum. Multiple member/limit calls report per-item outcome, not fake all-or-nothing. Null limit is tracking-only; negative remaining is overspending.
- Successful mutation reloads affected wallets, expenses, summary, contributions and debts. Editing an unsent preview invalidates it; uncertain submitted payload stays immutable. Persist separate pending-request journals.
- Update [general contract](../FRONTEND-BACKEND-CONTRACT.md) and [financial contract](../FRONTEND-FINANCIAL-ACTION-CONTRACT.md) in the task implementing each behavior. GB-00 edits only this design and plan.

## 8. Limits, alerts and forecast

Standalone mode derives from limit: null tracking-only, positive lifetime. No zero, monthly reset or standalone forecast. Category limits remain positive/independent; tracking-only can produce category alerts. All live group expenses across dates count. Limits never alter wallets/debt.

Group queries use group ID once. Event before/after totals match verified behavior under approved D-01; no new Trip-date filtering. Personal monthly queries/forecast unchanged. Queue/state/episode keys `group:{id}` and `group:{id}:cat:{categoryId}` remain; no deployment-triggered replay of old breaches.

Enqueue/coalesce in the financial transaction on expense/limit/member changes, both groups on moves. Event notification name is Trip.name, standalone group.name. Preserve removed-limit recovery. Retain lease-fenced evaluation, retry/backoff and FCM/credential rules in AGENTS.md. Archive/worker serialization is §6.3. Tests use simulated transport.

## 9. Acceptance test design

Use real PostgreSQL/Flyway, isolated test DB/schema and controlled fixtures. Use configurable BB_TEST_DB_URL/USER/PASSWORD (modern payment suite convention); never run destructive fixture setup on a developer DB or blindly run old hard-coded 5432 suites. AI/push simulated, schedulers off unless under test. Explicitly invoke worker claim/evaluate/ack for fencing. No production credentials/network. GB-00 tests: **NOT RUN**.

| ID | Scenario and oracle | Task |
|---|---|---|
| AT-01 | Upgrade V15 fixture: personal/Event, archived/deleted, retired moved splits, pending/APPLIED offsets, legacy settlement, receipts. Compare IDs/money/dates, debt, pending consent, Event totals, sequences. Empty DB migration too. | 01–03 |
| AT-02 | Bad owner/scope preflight stops without repair; Trip/group mismatch rejected; active split mismatch rejected; retired split in old group after move accepted. Proposal allocations cannot cross groups. | 02–03 |
| AT-03 | Event via HTTP/existing AI service -> one group/OWNER; injected failure rolls back. Standalone no Trip/date; uniqueness includes archived rows. Independent renames/defaults. | 01 |
| AT-04 | Name/tag/null/zero/decimal boundaries; MEMBER/outsider management denied; transfer fields consistent; OWNER cannot leave; rejoin same membership identity. | 01 |
| AT-05 | Personal/standalone/Event lifecycle; actual payer/own wallet/category; equal remainder/manual sum. Move no wallet delta. Shared delete OWNER-only/refunds payer once; paid expense immutable. | 02–03 |
| AT-06 | Former D sees own old debt/receipt, no later A/B debt; orchestrate departure during read. Cross-group IDs fail; archived expense mutation through personal API fails. | 02–03 |
| AT-07 | 100k paid 40k+30k+30k; third partial/overpay/decimal fail. Notification failure -> both wallets, receipt/key, debt/count/version and notifications unchanged. Replay once; changed body conflicts. | 03 |
| AT-08 | Exact consent, same total/different allocation, both directions balanced; reject/cancel roles; stale after payment/edit. Route X->Y->X rejects old payment, preserves offset; prepare wallets before old-token snapshot. | 03 |
| AT-09 | Two payments/duplicate key/opposing transfers/payment vs offset/move vs payment/member or owner change vs write/closure vs write/archive vs expense. Two connections, barriers, both outcomes joined; exact conflict reason and final two wallets/debt/count/receipt/proposal/notifications. No sleep-only proof. | 01–05 |
| AT-10 | Reciprocal net-zero open debt blocks archive; success preserves history, pairs Event/group, stales pending proposals once; linked group DELETE conflict; standalone no synthetic Trip. | 03–04 |
| AT-11 | Lifetime across months, null overall plus category limit, equality/recovery/recipients; Event totals unchanged; lost worker lease -> no effects; archive race -> no post-archive breach. Old notifications retained. | 04 |
| AT-12 | Old Event API regression, pre-migration payment/proposal replay without version/fingerprint changes; nullable eventId decoding; no ID namespace confusion. | 03–06 |
| AT-13 | Flag off blocks all standalone expense paths including generic/internal/AI/move; no silent personal expense; existing-debt recovery after disabling; Event unchanged. | 01–05 |
| AT-14 | Real FE navigation/names/badges, full group expenses, split selection, null/negative budget, refresh, preview edits, lost-response/reload recovery, independent journals. | 06 |

Existing test source is evidence of scenarios, not execution. Old Trip tests expect hard-delete/null tripId/deleted members. Replace obsolete assertions with archive/history checks using raw DB, not weaker repository invisibility. Record pre-existing failures separately; previous pass totals are not fresh acceptance. Add focused migration/HTTP/concurrency tests, not tests mirroring implementation.

## 10. Decisions, risks and readiness

| ID | Proposed decision / unresolved evidence | Gate |
|---|---|---|
| D-01 | APPROVED: existing evaluation/alerts preserved; advanced evaluation and forecasts deferred | Recorded in Domain v1.1 |
| D-02 | Exact tags, OTHER backfill, unlinked Group #id fallback, required standalone fields | GB-01 |
| D-03 | Approved direct group FK, required Event transaction mirrors in GB-02/03, historical checks, one debt view; GB-03R review only | GB-02/03 via design approval |
| D-04 | Maintenance deployment/no old-binary downgrade; size/downtime/restore unknown | Design approval and evidence before migrations |
| D-05 | Linked-group archive conflict and STALE pending proposal notifications | GB-01 routing / GB-03 lifecycle |
| D-06 | Routes/DTOs/null eventId and compatible-client activation | GB-01 contracts / GB-05–06 activation |
| R-01 | Pre-existing dirty SecurityConfig disables CSRF in inspected worktree; untouched, not GB-caused. Separate security review/resolution before release | GB-05 |
| R-02 | Broad historical locks/unpaginated lists may cost at scale; row counts/EXPLAIN/latency unknown. Optimize with evidence/concurrency proof | GB-05 |
| R-03 | Legacy owner/finance mismatch may stop migration; no DB inspection; retired scope derives from its own Trip | Preflight, no automatic repair |
| R-04 | Old tests/docs contain hard-delete assumptions; source is not runtime PASS | Baseline triage/regression |

GB-00 is APPROVED with the final decisions below. GB-01 is authorized. Production deployment and GB-02 onward are not authorized.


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
