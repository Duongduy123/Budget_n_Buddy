# Business rules register

Accepted through GB-05A. This register **indexes** rules; wording stays in the authoritative source. Status: **A** accepted and implemented with test evidence; **A-off** accepted, reachable only with the test-only capability (public standalone finance is OFF); **P** planned/pending. Domain rule IDs `GB-01..GB-18` come from the [Domain Contract §3](../group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md#3-approved-business-rules); `BR-*` below are this register's stable IDs. Implementation details are in [SYSTEM_DESIGN_DECISIONS.md](SYSTEM_DESIGN_DECISIONS.md) (`SD-*`).

## 1. GroupBudget and Event relationship

| ID | Rule (summary) | Authoritative source | Status | Evidence |
|---|---|---|---|---|
| BR-01 | GroupBudget is the canonical shared financial scope; Event (Trip) is a representation, not a second ledger. A group may exist standalone; an Event has exactly one group; a group has at most one Event | Domain GB-01..GB-05; [TD §1](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md) | A | GB-01..03 reviews; `trips.group_budget_id NOT NULL UNIQUE` (V1) |
| BR-02 | Creating an Event atomically creates its own group; attaching an existing standalone group to an Event, or detaching, is out of scope (confirmed again at GB-04) | GB-05..07; [GB-03R decision](../group-budget/GB-03R-ARCHITECTURE-REVIEW.md) | A | `TripService.createTrip` is the only Trip creation site |
| BR-03 | A transaction belongs to at most one group; Event-linked transactions keep a consistent Trip mirror | GB-11; [TD §4.1](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md) | A | V17 constraints/trigger; GB-02/03 reviews |
| BR-04 | Group has a required name and a tag from a fixed set (incl. OTHER); Event creation copies name, later names are independent; Event UI shows Trip name | GB-12, 13, 16..18 | A | GB-01 review; V16 |

## 2. Scope and membership

| ID | Rule | Source | Status | Evidence |
|---|---|---|---|---|
| BR-05 | Exactly one OWNER per group; owner flag is derived from role; members have active/left state; former members keep access only to their own financial history | [TD §6.1](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md); [FE/BE contract §4, GB-01](../FRONTEND-BACKEND-CONTRACT.md) | A | `GroupBudgetManagementPostgresTest` (9), `GroupBudgetRemediationPostgresTest` (6) |
| BR-06 | Broad group reads require active membership: missing/archived group → 404 `GROUP_NOT_FOUND`; active non-member → 403 `GROUP_ACCESS_DENIED`; own debts/receipts remain readable after leaving | FE/BE contract GB-03.1 clarification | A | `GroupSummaryRemediationPostgresTest` |
| BR-07 | Member summaries include historical payers and active allocation participants even without a membership row (shown inactive, no access granted) | FE/BE contract GB-03.1; [GB-03 review §16](../group-budget/GB-03-REVIEW-REPORT.md) | A | R1 closure |
| BR-08 | Standalone financial mutations are disabled unless the capability `budgetbuddy.groups.standalone-financial-enabled` is true (409 `GROUP_FINANCE_NOT_ENABLED`); Event finance is unaffected; debt/payment recovery works while disabled | [TD §5.1](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md) | A-off | `GroupFinancialCapability`; disable-after-use probe (GB-03 review §9) |

## 3. Expense allocation

| ID | Rule | Source | Status | Evidence |
|---|---|---|---|---|
| BR-09 | Payer is the recorder; participants are active, unique members; equal split distributes the remainder deterministically (100001 over 4 → 25001+25000+25000+25000); manual amounts must sum exactly | [TD §5](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md); [FINANCIAL-ACTION contract](../FRONTEND-FINANCIAL-ACTION-CONTRACT.md) | A | `GroupExpensePostgresAcceptanceTest` |
| BR-10 | Reallocation retires old splits (kept as history); paid/offset/settled allocations cannot be silently rewritten; moving an expense between groups keeps old splits' provenance | TD §4.1; GB-03 review §3 | A | `GroupScopeRemediationPostgresTest`, `GroupTransactionScopePostgresTest` |
| BR-11 | Same-scope attach is a no-op after authorization (including paid expenses); omitted vs explicit-null scope inputs are distinct; a nonnull ID derives its mirror; conflicting IDs → 400 `INVALID_SCOPE` | FE/BE contract GB-02 | A | same suites |

## 4. Payments, installments, offsets, replay

| ID | Rule | Source | Status | Evidence |
|---|---|---|---|---|
| BR-12 | A debt can be paid in at most three successful installments; the third clears the remaining balance; overpayment rejected | [TD §4.2, §7.3](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md) | A | `MemberPaymentPostgresTest` (28) |
| BR-13 | Each payment moves money atomically (two wallets, receipt, obligation version, two durable notifications) | TD §6.2 | A | notification-failure rollback test |
| BR-14 | Retries use a client idempotency key per sender; same key + same payload returns the original receipt, same key + different payload → 409; replay is attempted before current eligibility checks | [FINANCIAL-ACTION contract](../FRONTEND-FINANCIAL-ACTION-CONTRACT.md) "Idempotency" | A | GB-02/03 migration replay test |
| BR-15 | Offsets are exact bilateral and require counterparty consent to the stored plan; applying an offset changes obligations, never wallets; stale plans need a new proposal | FINANCIAL-ACTION contract "Bù trừ"; TD §7.3 | A | `GroupSettlementPostgresTest`, `DebtReadModelPostgresTest` |
| BR-16 | Destination wallet routing and obligation state are separately versioned; a changed route invalidates old payments but not offset consent | TD §4.1 | A | `routingChangesInvalidateOldPayments…` test |

## 5. Wallet and monetary invariants

| ID | Rule | Source | Status | Evidence |
|---|---|---|---|---|
| BR-17 | Money is whole VND, stored as integer (`BIGINT`) amounts; fractional input is rejected with 400 at the HTTP boundary | FE/BE contract "Exact VND inputs" | A | `WholeVndDeserializer`; standalone fractional test |
| BR-18 | Debt equation `original = paid + offset + legacy-settled + remaining` with non-negative parts is checked on read; inconsistent balances fail closed | [TD §4.2](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md) | A | `DebtBalance`; `DebtReadModelPostgresTest` |
| BR-19 | Expenses debit the payer's wallet; association-only scope changes never move wallet balances; archive moves no money | TD §6.3 | A | `GroupTransactionScopePostgresTest` |
| BR-20 | Limits never alter wallets or debts; payments and offsets are not expenses and never change group spending | TD §8 | A | GB-04 `paymentsAndOffsetsDoNotChangeGroupSpending…` |

## 6. Historical data and archive

| ID | Rule | Source | Status | Evidence |
|---|---|---|---|---|
| BR-21 | Archive (Event → group together, or standalone) is soft: financial history, receipts, proposals and notifications are retained | GB-08, GB-10; TD §6.3 | A | archive tests, GB-03/04 |
| BR-22 | Archive is blocked while any nonzero obligation remains, including reciprocal net-zero pairs; negative/inconsistent balances are integrity errors | GB-09; TD §6.3 items 2 | A | `reciprocalNetZeroBlocksArchive…` |
| BR-23 | Pending offset proposals become STALE on archive with per-party notifications; consent is never applied automatically | TD §6.3 item 3 | A | GB-03 archive tests |
| BR-24 | Retired splits keep their original Trip/group provenance even after the expense moves; immutable provenance is enforced by triggers | TD §4.1; [V18](../../backend/src/main/resources/db/migration/V18__canonical_group_settlement_scope.sql) | A | migration/rollback tests |

## 7. Budget evaluation and alert lifecycle

| ID | Rule | Source | Status | Evidence |
|---|---|---|---|---|
| BR-25 | Group spending = lifetime sum of live (non-deleted) expenses of the group, all dates; null total limit = tracking-only (no total alert); positive limit alerts at spent ≥ limit; no zero limit, monthly reset or standalone forecast | Domain GB-14, 15; [TD §8](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md); [BR-G01](../business-rules/GROUP_BUDGET_ALERT_RULES.md) | A (standalone A-off) | `GroupAlertLifecyclePostgresTest` |
| BR-26 | Category limits are positive and independent; tracking-only groups may still raise category alerts; removed limits recover silently | BR-G01; TD §8 | A | same |
| BR-27 | One notification per active member per breach episode; recovery is silent; departed members get no new alerts; scope keys `group:{id}`, `group:{id}:cat:{id}` | BR-G02..G06 | A | legacy `GroupBudgetAlertIntegrationTest` (17) |
| BR-28 | Expense, limit and member changes enqueue evaluation in the same transaction (both groups on a move); jobs coalesce | BR-G09; TD §8 | A | GB-04 enqueue test |
| BR-29 | Archived groups produce no new alerts; queued jobs become acknowledged no-ops; earlier notifications stay readable | TD §6.3 items 5–6 | A | GB-04 archive/race tests |
| BR-30 | Event notification title uses Trip name; standalone uses group name. Existing Event and personal alert/forecast behavior is preserved (D-01); Event date-based evaluation and forecasts are deferred | TD D-01; Domain §3 budget interpretation | A | Event compat test; personal suites |

## 8. Authorization and capability boundaries

| ID | Rule | Source | Status | Evidence |
|---|---|---|---|---|
| BR-31 | Group mutations need an active account; closed accounts cannot act; account closure is blocked by outstanding debts | TD §6.1, §6.3 | A | closure tests (GB-02/03) |
| BR-32 | Group-level management (limits, categories, archive, ownership) requires OWNER; any active member may read | TD §6.1 | A | management tests |
| BR-33 | Release readiness requires CSRF on cookie-authenticated unsafe requests (validated bearer exempt), Secure/HttpOnly/SameSite=Lax cookies, explicit trusted origins, private docs, frame denial and Flyway as sole schema authority. Implemented as the `release` profile with startup fail-closed checks on the effective configuration (structural HTTPS-origin policy, H2/docs/OpenAPI/Swagger off; GB-05S.1); **accepted (GB-05S.1) for the stated scope; no browser/TLS/proxy verification; not a production-release approval** | [GB-05S report](../group-budget/GB-05S-IMPLEMENTATION-REPORT.md) | A | `ReleaseSecurityPostgresTest`, `ReleaseProfileSecurityPostgresTest`, Compose smoke |

Planned, not implemented: public standalone activation and frontend workspace (GB-06), migration/restore rehearsal and measured performance (GB-05B/05C), mirror consistency check and PostgreSQL dependency inspection.
