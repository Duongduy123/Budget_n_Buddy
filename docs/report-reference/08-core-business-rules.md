# 08 — Core business rules

Summary for report writers. Authoritative text: [GROUP_BUDGET_DOMAIN_CONTRACT.md](../group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md) (GB-01..GB-18 plus the 2026-12-02 decisions), [BUSINESS_RULES_REGISTER.md](BUSINESS_RULES_REGISTER.md) (`BR-*` with evidence), alert rules in [GROUP_BUDGET_ALERT_RULES.md](../business-rules/GROUP_BUDGET_ALERT_RULES.md) and [FORECAST_ALERT_RULES.md](../business-rules/FORECAST_ALERT_RULES.md). Where a register entry predates the MVP-final delivery, the domain contract wins.

## 1. Approved owner decisions (2026-12-02)

| Decision | Rule | Status |
|---|---|---|
| **D1-A** gross recorded expense | A pays 500,000 (allocation A 100,000 / B 250,000 / C 150,000): A's recorded expense and Personal Budget spending = 500,000; A's receivable = 400,000 (B 250,000, C 150,000); B and C have payables. Confirmed repayments reduce only the matching obligations; they are **not** income, **not** expenses and never reduce recorded spending or budget utilization. Group spending stays based on recorded group expenses | Implemented & verified live |
| **D2-A** Wallet Movement History deferred | no movement table/recorder/cash-flow numbers; wallet-less expenses are not proven wallet debits; recorded expenses are never presented as complete wallet cash flow | Future Development ([19](19-future-development.md)) |
| Final MVP scope | standalone GroupBudget finance active; each Event has exactly one independent group; no attach/detach; member import copies identities only | Implemented & verified |

## 2. Money

- Whole VND only, JSON integers, stored as `BIGINT`; fractions, exponents, overflow and values above 2^53−1 are rejected with 400 (BR-17, SD-04). The Flutter client validates the same way (`VndAmount`).
- Equal splits distribute the remainder deterministically; manual splits must sum exactly to the expense (BR-09).
- Debt identity: `original = paid + offset + legacy-settled + remaining`, all non-negative (BR-18).
- Expenses debit the payer's wallet when a wallet is supplied; wallet-less expenses debit nothing; limits never move money (BR-19, BR-20).

## 3. Groups and Events

| Rule | Summary |
|---|---|
| Canonical scope | `group_budget_id` classifies an expense; `trip_id` is only the Event mirror and must agree (BR-03) |
| Event ⇔ group | creating an Event creates its group and OWNER atomically; a group has at most one Event; names are independent after creation (BR-02, BR-04) |
| Standalone groups | no Event, no synthetic Trip; writes require the capability flag, else 409 `GROUP_FINANCE_NOT_ENABLED` (BR-08) |
| Membership | exactly one OWNER; owner transfer and leave rules; former members keep access to their own debts and receipts; only OWNER manages limits/members/archive (BR-05, BR-32) |
| Member import | selecting members from several accessible groups adds users one request at a time as plain MEMBERs: no roles, expenses, limits, allocations or debts are copied; no synchronization; partial success is reported per member |
| Visibility | active, non-archived membership is needed for group reads; outsiders get 403, missing/archived 404 (BR-06) |
| Archive | soft, preserves history; **blocked while any obligation remains, even reciprocal pairs that net to zero**; pending offsets become STALE; archived groups raise no new alerts (BR-21..23, BR-29). Archiving an Event archives its group |

## 4. Allocation, debts and settlement

- Allocation participants are active unique members; reallocation retires old splits, paid/offset/settled allocations cannot be rewritten silently (BR-09, BR-10).
- A debt is paid in at most **three** installments; the third must clear the balance; overpayment is rejected (BR-12).
- A payment atomically moves two wallets, writes the receipt, bumps the obligation version and creates two durable notifications (BR-13).
- Idempotency: same sender + request key + same payload returns the original receipt; same key with a different payload is 409 (BR-14, SD-07). Expense creation has no general idempotency key.
- Destination wallet and obligation are separately versioned; a changed route invalidates stale payment attempts (BR-16).
- Offsets are exact, bilateral and need counterparty consent; they are non-cash and do not change spending (BR-15).
- Direct member transfers do not change any debt.

## 5. Budgets and alerts

| Rule | Summary |
|---|---|
| Personal budget | monthly total + per-category limits, positive integers; utilization = gross recorded expenses of the month (D1-A) |
| Personal alerts | threshold overrun when `observedSpent >= limit`; forecast alert by linear run-rate evaluated on exact unrounded arithmetic (FORECAST_ALERT_RULES BR-F01) |
| Group alerts | lifetime spend (all dates, live expenses) against total or category limits; tracking-only groups may still raise category alerts (BR-25, BR-26) |
| Episodes | one notification per breach episode per active member; recovery is silent; departed members and archived groups get nothing new (BR-27, BR-29) |
| Evaluation | expense/limit/member changes enqueue jobs in the writer's transaction; jobs coalesce; workers commit only while they still own the lease (BR-28, SD-13, SD-14) |
| Statistics | `GET /api/finance/statistics`: gross expenses for the Asia/Ho_Chi_Minh month; receivables and payables are a *current snapshot*; repayments received/sent are summed from all confirmed `DEBT_PAYMENT` receipts |

## 6. Security-related rules (summary; see [10](10-authentication-authorization-csrf.md))

Cookie-session unsafe requests require a CSRF token; a validated Bearer token is exempt; closed accounts are rejected; the actor is always derived from authentication (BR-31, BR-33). Release readiness additionally needs HTTPS, Secure cookies, explicit origins and documentation endpoints off.

## 7. Status

All rules above are **implemented & verified** at the level recorded in the register (milestone evidence) and the MVP-final live journeys (63/63 API checks) except: scale/lock cost (GB-05C) and restored-data rehearsal (GB-05B) are **known limitations**; release/TLS behaviour is **not verified**.
