# MVP final extension plan

2026-12-02 (Asia/Saigon). Source inspected at `92b9a444a627f24a7c93cddbe9931485ceae8c90`, `integration/monorepo`. **Planning deliverable (Astra). Execution update 2026-12-02:** the Human Owner approved D1-A and D2-A (section 6) and assigned both work packages to one unified full-stack Sonnet (MVP-FINAL-DELIVERY). Package A (backend) and Package B (frontend/live integration) below are now **internal phases** of that single assignment, not separate Sonnet B / Sonnet A hand-offs; those names are kept in the text below as historical plan wording. Astra maintains cross-stack decisions; Sol is optional bounded verification; the Human Owner gives final acceptance. Outcome: [final delivery report](MVP_FINAL_DELIVERY_REPORT.md).

> **Approved modifications to this plan (override the text below where they conflict):** (1) **D1-A** — Personal Budget utilization stays gross recorded expense; `allocatedPersonalExpenses` is not implemented. (2) **D2-A** — Wallet Movement History is Future Development: the A2 wallet-movement table/recorder, `walletCashInflows/Outflows`, `cashCoverage` and A4 cash probes are **not implemented**. (3) The statistics endpoint is reduced to gross recorded expenses, outstanding receivables/payables with counterparties, and confirmed repayments received/sent (field shape in the FE/BE contract).

## 1. Approved scope and unchanged invariants

The [domain contract](group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md) is authoritative. Activate standalone GroupBudget membership, expenses, allocations, limits, debts, payments and summaries by reusing the existing financial engine. Each Event creates exactly one independent GroupBudget; a group has at most one Event. No attaching/detaching existing groups, shared Event scope or synthetic Trips. Preserve `transactions.trip_id` as an Event compatibility mirror; classify personal/group expenses using `group_budget_id`.

Select members from one or multiple groups accessible to the actor when creating/managing an Event. Membership becomes independent: copy selected user identities only, never source roles, expenses, limits, allocations, debt or other financial data. No synchronization. Event creation still atomically creates its own group and OWNER; subsequent member additions may partially succeed and must be reported individually.

**DEFER:** shared GroupFund, group wallets, contributions, allocations of funds across Events, fund transfers, existing-group attach/detach, monthly standalone budgets, standalone/Event forecasting extensions, new offset UI, persistent receipt-image storage, synchronized savings, income-entry subsystem and previously deferred optional features. Existing implemented offset/history behavior remains intact. No framework, table rename, new state-management system or broad visual redesign.

**REUSE:** exact whole-VND money, user/group/Event/wallet lock ordering, optimistic versions, atomic balance/receipt changes, payment request-key fingerprints, soft deletion and retired splits, lease-fenced workers, HTTP 409 token ownership, CSRF and actor isolation. Personal Budget utilization remains current gross recorded expense until an owner explicitly selects otherwise.

Disposition meanings: **IMPLEMENT** a bounded missing change; **REUSE** existing code/evidence; **CONTAIN** an explicit limitation without fabricated behavior; **DEFER** outside final MVP; **OWNER DECISION** blocks only its dependent behavior.

## 2. Current source inventory

Backend source paths below are relative to `backend/src/main/java/com/budgetbuddy/`; frontend paths are relative to `frontend/lib/`. Method names are stable locators; line numbers describe the inspected checkpoint.

| Capability | Source evidence / current behavior | Disposition |
|---|---|---|
| Standalone metadata/membership/limits | `event/GroupBudgetController.java:18–35`, `GroupBudgetService`: member-filtered list, create/name/tag, nullable positive totalLimit, category limits, owner transfer/leave/remove | REUSE; no new CRUD engine |
| Expense scope/allocations | `transaction/TransactionScopeNormalizer`, `TransactionService`, `event/EventExpenseAllocationService.replaceSplits`: group canonicalization, Event mirror, equal/manual splits and editable/unpaid constraints | REUSE |
| Capability | `event/GroupFinancialCapability.java:7`: default false; scope normalization and standalone association call it. Existing debts/payment/receipts do not become unavailable merely because new standalone writes are disabled | IMPLEMENT explicit runtime wiring/activation verification, not a new finance service |
| Debt/payment/history | `payment/DebtQueryService`, `MemberPaymentService`, `DebtOffsetService`; V18 `group_debt_balances`; receipts remain in `member_payments` | REUSE |
| Group summaries | `event/GroupFinancialReadService.summary/members/splits`: total spending, unallocated amount, active count and gross outstanding obligations; summary access requires active unarchived group membership | REUSE; do not derive debts from paid-minus-share |
| Lifecycle/history | `GroupBudgetService.archive`, `GroupFinancialLifecycle.validateAndStale`; outstanding debt blocks archive, pending offsets stale; archived metadata/lists hidden. `DebtQueryService.listForActor/listForGroupMember` and receipt APIs preserve party/history access | REUSE; no new archive browser |
| Limits/alerts | `alert/GroupAlertEvaluationService` uses group lifetime totals, category limits and active recipients; GB-04/05A safety services are present | REUSE; no monthly reset or new forecast policy |
| Personal analytics | `transaction/TransactionService.java:420–505`, `TransactionRepository.java:24–40`: full live recorded expense amounts by user/date, categories, trends; wallet balance is a stock | IMPLEMENT separate statistics contract; do not relabel existing totals as cash flow |
| Frontend group support | `domain/entities/transaction.dart` has `tripId` but no `groupBudgetId`; `data/repos/api_transaction_repo.dart:152–185` writes Trip scope. `ApiTripRepo` already calls group summary/split endpoints | IMPLEMENT group identity through model, forms, routes, writes, classification and refresh |
| Event UI/payment reuse | `features/trips/.../event_workspace_controller.dart`, `trip_detail_page.dart`, `expense_split_selector.dart`, `api_payment_repo.dart`, `payment_controller.dart`; `member_payment.dart` already carries debt group ID | REUSE presentation/financial flows, extend with explicit group scope |

Original [GB-01..05 slice plan](group-budget/GROUP_BUDGET_IMPLEMENTATION_PLAN.md) and reviews remain the evidence trail; do not reopen accepted milestones. GB-05S.1 closure fixed the earlier release guard/Compose findings. GB-05B restored-data/dependency and GB-05C scale work are not complete and are not silently promoted by this plan.

## 3. Package A — Sonnet B: backend completion and isolated runtime handoff

### A1. Standalone activation and shared financial API — REUSE / IMPLEMENT

Keep `GroupBudgetService`, `TransactionService`, `EventExpenseAllocationService`, `DebtQueryService`, `MemberPaymentService`, `GroupFinancialReadService`, `GroupFinancialLifecycle`, existing migrations V16–V18 and group alert workers. No new schema is needed merely to activate standalone finance or import members.

Make `budgetbuddy.groups.standalone-financial-enabled` explicit in safe configuration examples and the assigned integration runtime. The current `docker-compose.integration.yml`/`scripts/compose-smoke/runtime.sh` leave it OFF and do not forward an opt-in capability setting; a host environment variable alone does not put it into that container. Add a small explicit runtime option forwarded to the effective backend configuration, retain default OFF for old smoke expectations, and record the ON value in the new handoff. Do not weaken isolation/cleanup ownership or alter shared developer resources. Public activation follows compatible-client acceptance, not simply changing the Java default.

Audit affected DTOs for nullable Event IDs and canonical group IDs; reuse current group financial endpoints. Keep OFF-mode new-write rejection and existing-debt settlement/replay access. Do not call `/trips` to emulate standalone creation. Event aliases continue resolving their own group; each Event creation must allocate a distinct group.

Membership/import needs no new endpoint: `GET /group-budgets?kind=ALL`, authorized `GET /group-budgets/{id}/members`, then target Event/group member POST by `userId`. Source read rights do not grant target OWNER rights. The target API creates MEMBER, never a copied OWNER. Import is a client selection operation, not a server-maintained relationship or atomic bulk job.

### A2. Personal statistics contract — IMPLEMENT / OWNER DECISION / CONTAIN

Keep existing `/transactions/summary` and `/transactions/analytics` fields/meaning compatible. Add one authenticated read endpoint, proposed **`GET /api/finance/statistics?year=YYYY&month=M`**, with a bounded service/query DTO. This route is **new, not currently available**. Sonnet B finalizes field names in the canonical FE/BE contract before Sonnet A binds it. Do not aggregate only the client's visible receipts list: `recentReceipts` is a limited history surface, not a complete reporting query.

| Metric | Minimal rule / source | Important boundary |
|---|---|---|
| `grossRecordedExpenses` | Sum live transactions recorded by the actor in expense-date period, including full group outlays recorded by that actor | Current source enforces recorder = payer. No payment/offset added; not a wallet-debit claim |
| `allocatedPersonalExpenses` | Actor's live personal expenses (`group_budget_id IS NULL`) + actor's active split shares of live group expenses in the expense-date period, including expenses recorded by others | Include historical participant shares after departure/archive; never require current group membership to count the actor's own share. No inferred equal share for legacy unallocated rows |
| `unallocatedRecordedGroupExpenses` | Actor's live recorded group outlays lacking active splits, separately counted | Partial allocation coverage is disclosed; do not silently assign them wholly to the payer or all current members |
| `outstandingReceivables` / `outstandingPayables` | Sum positive `remaining_amount` by creditor/debtor in the authoritative `group_debt_balances` view for the authenticated actor | Current snapshot, across periods; not netted together or filtered by current membership/archived group. No claim of historical month-end debt |
| `debtRepaymentsReceived` / `debtRepaymentsSent` | Confirmed `member_payments` of type `DEBT_PAYMENT`, by recipient/sender and UTC creation time mapped into the reporting period | Money movements only; not ordinary income or a second expense. Same-key replay contributes once |
| `walletCashInflows` / `walletCashOutflows` | Actual recorded wallet movements with period and coverage stated; include confirmed inter-user payments, exclude own-wallet transfer legs from aggregate external cash flow | Wallet-less expenses contribute no debit. Opening balance is stock, not income; offsets and legacy settled flags are non-cash |

Proposed response includes `period`, `currency: VND`, `asOf`, separate expense/debt/cash objects, and `cashCoverage: {status, completeFrom, reason}`. Unknown historical cash totals are **null/unavailable**, not zero. Period is a half-open Asia/Ho_Chi_Minh calendar month; expense `date` is the existing local date-time, while receipt/audit timestamps are UTC without offset in current storage. Return an offset-bearing `asOf` in the new DTO. Preserve the [timestamp clarification](group-budget/FDI-CONTRACT-CLARIFICATION-T06-B02.md) for old endpoints. Query in a consistent read snapshot; preaggregate payment/offset amounts before joining to avoid fan-out/double counting. Keep whole-VND integers and checked sums through API/UI boundaries.

**Actual cash-history limitation and minimum implementation:** expense create/edit/delete mutates balances in `TransactionService.adjustWalletBalance`, and `WalletService` maintains current balances. Transactions preserve latest values plus soft-delete state, not every historical amount/wallet correction. Receipt history proves member payments, but no existing general movement table proves all expense debits/refunds over time. Do not reconstruct actual cash flow by subtracting balances, using transaction `date`, or joining only current expenses.

Recommended small solution, subject to D2 below: one additive append-only wallet-movement table and a narrow recorder called within existing locked financial transactions. Record user/wallet, signed delta, currency, database UTC occurrence time, source ID/kind and operation identity; retain rows through archival. Record expense debit/refund/correction legs, member-payment legs and own-wallet transfer legs (tagged INTERNAL and excluded from external totals). Opening/cutover balance is a separately tagged reconciliation anchor, excluded from flow. Read-only queries aggregate this table; balances and existing debt services remain authoritative. Do not build event sourcing, a second debt ledger or a generic accounting framework.

Instrument actual balance-changing sites once: `TransactionService`, relevant `WalletService` paths and `MemberPaymentService`. Replays return before adding movements; append/rollback must be atomic with the original change and existing lock order. A metadata-only expense edit produces no artificial debit/refund. A wallet reassignment records the actual refund/debit, not a new expense. No historical synthetic expense movements: declare a cutover and incomplete earlier coverage. Existing payment receipts can still provide explicitly identified repayment history before cutover, without double-counting post-cutover movement rows. This new table is justified only by the approved requirement for actual cash history; if D2 selects a limited MVP, contain incomplete cash totals and ship the other metrics without pretending full cash-flow coverage.

**Personal Budget dependency:** `AlertEvaluationService.java:111–116` uses the same gross expense aggregates as current personal reporting. D1 is required before changing utilization. If allocated utilization is approved, use one shared allocation aggregate for total/category budget progress, personal alerts/forecast inputs, dashboard and finance; enqueue all affected split participants on allocation edits/moves/deletes, not only the payer. Preserve lease fencing and exact threshold policy. Do not make a frontend-only substitution or reset historical notifications. Default for this delivery plan is to retain current utilization with honest labels.

### A3. Remaining integration findings — IMPLEMENT / REUSE / CONTAIN

| Finding and current evidence | Minimal completion / acceptance |
|---|---|
| Corrupted system category names remain in `V8__system_categories_and_bearer_sessions.sql:4–5`; correct Unicode literals in `DataInitializer` are demo-only and do not repair existing PostgreSQL rows | IMPLEMENT a new Flyway data migration for exact known corrupted **system** names (`user_id IS NULL`); preserve category IDs and every FK. Do not edit V8 or V1, rename user categories, merge/delete duplicates or blindly replace `?` characters. If duplicates/collisions make a rename ambiguous, report IDs for a bounded data decision. Validate both fresh migration chain and an existing fixture; ten known labels map to their Unicode forms |
| English payment/offset text remains (`MemberPaymentService.java:144–145`, `GroupFinancialLifecycle` and `DebtOffsetService`); alerts also need a bounded message audit | IMPLEMENT Vietnamese text at notification creation for final MVP flows; preserve notification type, target IDs, dedupe key, worker behavior and receipt amounts. No general localization framework or rewrite of historical notifications. Existing English history is CONTAINED |
| Simulated `AiBuddyService.extractBudgetFromFreeText/parseAmount`: regex detects `tr/triệu`, but normalization strips those letters before multiplier handling; small parsed values fall back to 600000 | IMPLEMENT bounded Vietnamese unit parsing before normalization; focused `2 triệu`, `2tr`, `200k`, whole-VND/overflow and group-size examples. Preserve FREE_CHAT handling and explicit review/confirm; no auto-write or real-provider quality claim |
| Earlier CSRF/release findings | REUSE corrected `SecurityConfig`, `ReleaseConfigurationGuard`, `application-release.properties`, owned Compose tooling and scoped GB-05S.1 evidence. Do not reopen accepted hardening |
| Release prerequisites | IMPLEMENT a concrete configuration/handoff checklist: effective `postgres,release`, Hibernate none/Flyway on, H2/public docs off, Secure cookies, explicit HTTPS origins, TLS/proxy/session behavior, non-demo database credentials, appropriate backups, declared AI/push modes and fail-closed real FCM credentials. Existing base Compose is development configuration, not release deployment. Actual TLS/provider/deployment verification remains CONTAINED until an assigned environment exists |

Other historical minor endpoint quirks from P3-INT-01 are not new blockers: use documented parameters and supported routes. Correct only if an essential final journey reproduces a failure; do not refactor global error handling speculatively.

### A4. Essential tests, dependencies and handoff

Focused tests in `backend/src/test/java/com/budgetbuddy/`: extend/reuse `event/GroupBudgetManagementPostgresTest`, `GroupTransactionScopePostgresTest`, `GroupSettlementPostgresTest`, `GroupSummaryRemediationPostgresTest`, `MemberPaymentPostgresTest`, `alert/GroupAlertLifecyclePostgresTest`, and `transaction/TransactionWalletAnalyticsTest` only where the delta touches them. Add statistics/cash-recorder and category-repair tests for new behavior. Reuse unaffected GB reviews; no full regression requirement.

Acceptance probes on a separately authorized disposable runtime:

1. OFF rejects new standalone expenses without rows/balance changes; ON creates a real standalone group with no Trip, one equal and one manual allocation, exact summary, limits and one lifetime alert. Two Events have distinct groups; Event mirrors remain consistent.
2. OWNER/member/outsider checks; duplicate member response; independent membership after source removal; ownership transfer/leave; authorized former-member own debts/receipts. Archive rejects positive obligations even if reciprocal net is zero, succeeds after settlement, preserves history, and blocks new writes. Event archive remains paired.
3. Partial payment, stale-version 409, third installment clears balance, same-key replay and receipt lookup: exactly one receipt and wallet mutation. Direct member transfer leaves debt unchanged. Existing offsets are non-cash and do not change expense totals. Use one relevant concurrency/rollback test for changed transactional writers; do not repeat the full old schedule matrix.
4. Statistics fixture: A records group expense 300000, split A=100000/B=200000; A gross=300000, allocated=100000, receivable=200000; B gross=0, allocated=200000, payable=200000. With A wallet, cash out=300000; without it, zero expense debit. B pays 50000: remaining=150000, A cash in/B cash out=50000, both expense metrics unchanged. Own transfer changes neither aggregate external flow nor expenses. Edit/refund across month boundary stays in actual movement period. Legacy unallocated expense and pre-cutover cash coverage stay explicit. Departed/archived participants retain own reporting and receipt history; outsider learns nothing.
5. Unicode category repair preserves references and user labels; Vietnamese notification type/target/dedupe unchanged; simulated `2 triệu` proposal is 2000000 and performs no financial write before confirmation. Changed release/runtime wiring gets focused effective-config and ownership checks, not another unrelated security audit.

Deliver canonical API delta/examples, focused results, exact commit plus dirty-diff/source manifest, configuration with secrets redacted, known limits and a **fresh isolated runtime handoff**. Include run/project/container/image identities, profiles, effective capability ON, loopback API URL, allowed frontend origin, migrations, simulated modes, startup/health results and owner/cleanup responsibility. Existing runtime script is reused with the minimal option above; Sonnet B owns lifecycle. Keep the runtime for package B only when its execution is explicitly assigned. Never reuse an old handoff port as proof of current availability.

Dependencies: D1 only for changed budget basis; D2 for actual cash history; optional category-collision decision only if observed. Exclusions: no deployment/public activation, full restored-production-data audit, scale benchmark, provider rollout or general import subsystem in this package.

## 4. Package B — Sonnet A: frontend completion, practical UI/performance, final live integration

### B1. Standalone group workspace — IMPLEMENT / REUSE

Add a small GroupBudget model/repository using `FinancialApi`/`ApiFields` and `/group-budgets`; wire providers/routes in `app.dart` and `core/constants/app_routes.dart` / `api_constants.dart`. Model `id`, nullable `eventId`, kind, name/tag, owner/actorRole and nullable limit independently from `Trip`. Add standalone list/detail/create/name/tag/membership/transfer/leave/archive controls. Home “Nhóm chi tiêu” must open the group list; Event routes retain Event identity/name. OWNER-only controls follow server permissions; server remains authority.

Extract only reusable portions of `features/trips/presentation/pages/trip_detail_page.dart`, `controllers/event_workspace_controller.dart`, member and category-limit widgets. A small explicit group workspace controller can load group ledger/summary/member-summary endpoints; keep Event metadata/date/cover presentation separate. No generic workspace framework or artificial Event dates. Show total spent, tracking-only/lifetime limit, unallocated amount, member shares and authoritative receivable/payable values; paid-minus-share is not outstanding debt. Display unavailable/error states per resource.

Extend `domain/entities/transaction.dart`, `data/repos/api_transaction_repo.dart`, expense drafts/routes/review pages and `record_expense_page.dart` with nullable `groupBudgetId`. Preserve input field presence: omission means unchanged where supported; explicit null means clear scope; do not send `{tripId:null, groupBudgetId:G}` because the backend rejects conflicting supplied scope. Standalone sends group ID and omits Trip; Event may send its consistent pair or existing Trip input. Personal/group UI classification uses group ID. Reuse `expense_split_selector.dart` for explicit nonempty participants and exact equal/manual amounts. Carry the scope through manual/OCR/voice/text review paths; unavailable optional input methods remain honestly unavailable. Reassignment/edit/delete obey existing settled-expense and owner/recorder rules.

Reuse `api_payment_repo.dart`, `member_payment.dart`, `payment_controller.dart`, `payment_page.dart`, `debts_page.dart`, local pending-operation stores and `financial_refresh.dart`. Filter/select by canonical group ID, allow nullable Event references, retain own debt and receipts access after departure. No local settlement toggles, inferred balances or duplicated repayment expenses. Archived groups leave active lists; historical access uses existing own-debt/receipt surfaces, not a new archive browser.

### B2. Multi-group member selection — IMPLEMENT using existing APIs

Load accessible groups with `kind=ALL`, fetch members only for selected groups, deduplicate by `userId`, exclude existing target members and the target OWNER. Show source group labels for selection only. On Event creation wait for confirmed new Event identity, then add selected users using target member POST. On management reuse the same selector. Do not copy OWNER flags or any financial fields.

Handle confirmed adds, duplicate 409, forbidden/closed accounts and unknown responses individually; refetch target membership before deciding whether to retry. Preserve successful additions, list failures, and retry only unresolved selected users after confirmation. Do not auto-delete the Event to “roll back” a partial import or recreate it after an ambiguous create response. Server does not offer idempotent Event creation/bulk import; do not invent guarantees. Source groups are never mutated and later membership changes do not synchronize.

### B3. Personal statistics — IMPLEMENT with approved semantics

Bind the package-A DTO through a narrow repository/controller and update `personal_finance_page.dart`, dashboard and affected budget/transaction summary widgets. Display recorded expense, allocated expense, cash inflow/outflow, repayment movements and receivables/payables separately. Labels must distinguish current outstanding debt from period expense/flow. Payment received is repayment, never ordinary income; own transfers do not inflate either external flow. Coverage gaps show unavailable/partial values, not fabricated zeros. Unallocated legacy amounts are disclosed. No client-only budget accounting fork; D1 controls utilization everywhere.

Rename the ambiguous Home “Số dư khả dụng” according to the actual value (remaining monthly budget versus wallet balance); do not silently swap data sources under one label. Preserve server refresh after writes, actor-switch cache clearing and unknown-write recovery.

### B4. Practical UI and P3-FINAL-07 — IMPLEMENT / CONTAIN

Reuse [page recipes](../frontend/docs/design/PAGE_ATMOSPHERE_RECIPES.md), existing design tokens, persistent headers, soft-glass components and approved Event workspace. Keep all P3-INT-01 corrections: removed prototype banner; `forgetPreviousOutcome` on new payment page; payment notification routes to debts/receipts; non-budget Buddy FREE_CHAT routing; explicit wallet-less label; corrected dark-mode text/split contrast.

Address the recorded small issues where visible in final journeys: common desktop width for Budgets/Debts/Payment, readable dark-mode remaining tiles/chart/form states, Vietnamese framework picker labels/tooltips, clear no-budget state rather than an implied saved 5000000 default, stable category-editor row layout, loading/empty/error/partial-import feedback. No new art direction or blanket theme rewrite.

Measure before optimizing: duplicate Budget/summary fetches reported by P3-INT-01, Home/Activity reloads, and `ApiTripRepo` per-Event budget/member requests (including null tracking-only limits triggering fallback). Use existing request sharing/refresh boundaries, distinguish present null from absent fields, parallelize independent reads, defer offscreen data and narrow rebuilds only where measurements show waste. Preserve actor/data-revision cache invalidation. Avoid a new batching API unless measurements demonstrate it is essential.

Take a small baseline and final profile/release trace set for navigation, period/filter changes, group detail/expense form, member picker and payment opening. Record device/browser, renderer, viewport/DPR, data size, build/source, request counts and sample counts. For representative measured actions follow the existing target p95 feedback <50 ms and sample max <=100 ms, preferably 30 repeats where feasible; separate network completion, feedback, animation and startup. Frame callback/handler duration alone is not presentation latency. Mark unavailable measurements UNVERIFIED; no universal speed claim. Visual smoke at 390x844 plus desktop, then narrow/large-text/keyboard checks on changed forms; expand only on observed issues. Preserve baseline and final appearance.

### B5. Essential tests, dependencies and final handoff

Extend targeted `frontend/test/` coverage: `event_workspace_test.dart`, `event_expense_entry_test.dart`, `payment_flow_test.dart`, `final_delivery_test.dart`, exact-money/financial-mutation safety and account-isolation tests touched by new group/statistics flows. Add group API/model/route and partial-import tests. Run `flutter analyze` and that focused set from `frontend/`; do not claim historical full-suite counts as fresh. The P3-INT-01 report records baseline failures: preserve/disclose them, do not weaken assertions to obtain a clean headline.

Essential acceptance: standalone create/members/expense explicit split/limits/ledger/debt/payment/receipt/archive; Event creation imports a deduplicated selection from two accessible groups and remains financially independent; source roles/data unchanged; ordinary member/outsider denied owner operations; ambiguous creation/add/payment response does not produce replacement writes. New group notifications navigate by group ID. Account switch/reload isolates group state and pending operations. Expense/statistics values match backend read-backs and the A4 fixture; unavailable cash history stays explicit. Preserve one existing Event expense/payment journey and all six P3-INT-01 corrections.

Final live integration uses package A's fresh isolated runtime and disposable users: one two-source-group import, standalone equal/manual split, a payment plus lost-response same-key/receipt recovery, archive/history, and a control Event journey. Read back authoritative amounts/IDs/wallets/debts before and after; do not substitute HTTP success for financial evidence. Retain screenshots, concise API/read-back evidence, tests and measured performance limits. Wrong-password/session-expiry or other earlier NOT RUN cases are added only where changed auth/cache behavior or the actual release target requires them; optional real AI/push/native platform matrices remain explicit exclusions.

Dependencies: stable existing group APIs support early frontend work; new statistics binding and final live acceptance wait for A. D1/D2 gate only their affected UI. Sonnet A does not operate Docker/database or alter runtime security. Final report separates implemented, offline-verified, live-verified, simulated-provider and NOT RUN. Stop after delivery and owner acceptance; no push, deployment or automatic public activation.

## 5. API handoff checklist

All existing routes below have `/api` prefix. Keep current status/body conventions; the new statistics route is proposed above.

| Flow | Existing contract / required delta |
|---|---|
| Groups | `GET/POST /group-budgets`, `GET/PATCH/DELETE /group-budgets/{id}`; list `kind=STANDALONE|EVENT_LINKED|ALL`, default STANDALONE. Create `{name,tag,totalLimit?}`; `null` limit is tracking-only, never zero. Required fixed tag codes from domain contract |
| Membership | `GET/POST /group-budgets/{id}/members`, DELETE member, POST leave/transfer-ownership; add `{userId}` or `{email}`. Import uses these reads plus target `/trips/{eventId}/members` or associated group member POST; no new import endpoint |
| Limits | `PUT /group-budgets/{id}/budget` `{totalLimit:null|positiveInteger}`; GET category limits, PUT/DELETE category path with `{limit:positiveInteger}` |
| Expenses | Existing `POST /transactions`, `PUT/DELETE /transactions/{id}`; standalone `groupBudgetId`, Event mirror normalized server-side; explicit `splitMode`, `participantUserIds`, `splitAmounts` (JSON map keyed by user ID) as applicable. GET group transactions/splits; existing transaction attach/detach is distinct from forbidden **group-to-Event** attach/detach |
| Ledger/obligations | `GET /group-budgets/{id}/summary`, `/members/summary`, `/debts`; `GET /debts/mine`. Reuse actual response fields; nullable Event ID must not fail decoding |
| Payment/history | `GET/PUT /debts/{id}/receiving-wallet`, POST/GET `/debts/{id}/payments`, GET `/wallet-transfers/{id}` and `/by-request-key/{key}`; retain existing PaymentRequest/version/fingerprint contract. Own-wallet `/wallets/transfer` is a separate API and still has no by-key receipt lookup |
| Statistics | IMPLEMENT proposed `/finance/statistics`; document unit, range, timezone, snapshot timing, null/coverage semantics and sanitized example before frontend binding. Keep old analytics backward compatible |
| Errors/access | Preserve 400 invalid scope/money, 401 session failure, role-based 403, existing missing-resource responses, 409 disabled finance/archive/financial-scope/version/conflict semantics. Do not normalize every error through a broad rewrite. Off-mode/archived read limits remain explicit |

Update canonical [FE/BE](FRONTEND-BACKEND-CONTRACT.md) and [financial action](FRONTEND-FINANCIAL-ACTION-CONTRACT.md) contracts with actual implemented examples during A; do not overwrite copied backend snapshots. All mutation examples must preserve existing exact-number and unknown-outcome rules.

## 6. Owner decisions and final completion gate

| Decision | Recommendation / dependency |
|---|---|
| **D1 — Personal Budget utilization** | **RESOLVED 2026-12-02: D1-A approved — gross recorded expense retained.** (Original recommendation: retain current gross recorded expense for this extension unless owner explicitly approves allocated expense. Separate allocated statistics can ship either way. If changed, approve legacy-unallocated treatment and apply across total/category utilization, alerts/forecast input and participant refresh together; no frontend-only change.) |
| **D2 — Cash-flow history/coverage** | **RESOLVED 2026-12-02: D2-A approved — Wallet Movement History deferred entirely to Future Development; not designed, not implemented.** (Original text, superseded: Approve the bounded prospective movement record with explicit cutover for complete future flows; mark earlier totals unavailable while showing proven repayment history separately. Alternative: explicitly accept a limited MVP showing only proven payment movements and no complete cash totals. Do not present current expense records as actual historical wallet flow. No schema work until this is selected.) |

Archive browsing, generic import and new funds are not hidden decisions: they are excluded. Any observed category rename collision is handled locally with exact IDs, not an open-ended redesign. Runtime assignment and public release authorization are operational actions, not new accounting rules.

Final MVP extension acceptance requires both packages' essential journeys, exact money and scope invariants, resolved D1/D2 or their expressly accepted containment, fresh backend/frontend source identities and bounded live evidence, Unicode/category and simulated parsing corrections, and honest UI/performance/provider limitations. Release readiness additionally needs the actual HTTPS/security/provider/deployment prerequisites; local simulated integration is not release approval. Do not rerun accepted milestones, mandate repeated reviews or expand the two packages into a new program of work.

## 7. Future Development (not part of the MVP; recorded 2026-12-02)

Approved by the Human Owner as deferred; not to be investigated, designed or implemented in the current MVP:

- **Wallet Movement History (D2-A)** — append-only wallet movement table/recorder, historical cash inflow/outflow statistics, cash-history migration/backfill, historical balance reconstruction, client-side movement ledger. The MVP uses existing authoritative information only; recorded expenses are never presented as complete wallet cash flow.
- Shared GroupFund, group wallets, member contributions, fund allocation across Events, fund transfers.
- Attach/detach of existing groups to Events; advanced Event and standalone forecasting; monthly standalone budgets.
- Allocated-share Personal Budget accounting (D1 alternative; only with a new owner decision applied across budgets, alerts and participant refresh).
- Previously deferred optional features (offset UI extensions, persistent receipt-image storage, synchronized savings, income-entry subsystem).
