# 11 — Expense, wallet, group and debt workflows

Sequence views of the core financial flows, derived from `TransactionService`, `EventExpenseAllocationService`, `MemberPaymentService`, `GroupFinancialLifecycle`, `GroupBudgetService` and the Flutter controllers. Rules: [08](08-core-business-rules.md). Status for every flow: **implemented & verified live** (MVP-final: 63/63 API journeys on an isolated runtime, standalone finance ON) unless stated; the Flutter UI for import/payment/archive was verified by widget tests and API journeys, **not by browser clicks**.

## 1. Expense with allocation (personal, Event or standalone group)

```mermaid
sequenceDiagram
  participant UI as Flutter form / AI review
  participant C as TransactionController (API)
  participant S as TransactionService
  participant N as TransactionScopeNormalizer
  participant A as EventExpenseAllocationService
  participant DB as PostgreSQL
  UI->>C: POST /transactions {amount, categoryId, walletId?, groupBudgetId xor tripId, splitMode, participants, splitAmounts}
  C->>S: whole-VND validated entity, actor from authentication
  S->>N: derive group_budget_id and Trip mirror, check capability flag
  alt standalone group and capability OFF
    N-->>C: 409 GROUP_FINANCE_NOT_ENABLED (no rows, no balance change)
  else
    S->>DB: lock scope (users, group, trip, transactions, splits, wallets in fixed order)
    S->>DB: insert transaction
    S->>A: replaceSplits (equal with deterministic remainder, or exact manual amounts)
    A->>DB: insert split rows (debt rows for non-payer participants)
    S->>DB: debit payer wallet by amount (only if walletId given)
    S->>DB: enqueue personal + group alert jobs (same transaction)
    S-->>C: 201 transaction (groupBudgetId, tripId mirror)
  end
  UI->>C: authoritative GET refresh (summary, wallets, budgets, notifications)
```

Notes: the client sends `groupBudgetId` for standalone groups and `tripId` for Events, never `{tripId:null, groupBudgetId:G}`. A failed or unknown write is never replayed automatically; there is no idempotency key for expense creation. Personal expenses (no group) skip allocation. Editing re-runs the same path and adjusts wallet balances by the difference; settled allocations cannot be rewritten silently.

## 2. Own-wallet transfer

`POST /wallets/transfer` with a client request key creates one `wallet_transfers` receipt and moves the balance atomically; a replay with the same key returns the original result. (No lookup-by-key endpoint exists for own-wallet transfers; member payments have one.) Status: implemented; earlier live evidence.

## 3. Debt payment with idempotency (and lost-response recovery)

```mermaid
sequenceDiagram
  participant D as Debtor app (PaymentController)
  participant API as POST /debts/{id}/payments
  participant S as MemberPaymentService
  participant G as FinancialMutationGuard
  participant DB as PostgreSQL
  D->>D: persist pending operation locally (request key, amount, versions)
  D->>API: {amount, fromWalletId, toWalletId, idempotencyKey, expectedDebtVersion, expectedRoutingVersion}
  API->>S: pay(actor, debtId, request)
  S->>DB: replay check by (sender, request_key) + fingerprint
  alt same key and same fingerprint
    S-->>D: original receipt (no second wallet change)
  else same key, different payload
    S-->>D: 409 request key reuse
  else new request
    S->>G: lock scope in fixed order, require active accounts
    S->>S: verify debtor, receiving route version, debt version, installment rules (max 3; third clears)
    S->>DB: insert member_payments, debit and credit wallets, bump settlement_version, settle if remaining = 0
    S->>DB: insert PAYMENT_SENT and PAYMENT_RECEIVED notifications (unique financial_event_key)
    S-->>D: 200 receipt
  end
  Note over D,API: response lost? D reads GET /wallet-transfers/by-request-key/{key} and never sends a new key
  D->>D: after a confirmed receipt: refresh debts, wallets, statistics (GET only)
```

Verified live: partial payment (100,000 of 250,000), same-key replay returns the same receipt with exactly one receipt row and one wallet mutation, recovery by request key, stale debt version → 409, final installment clears the debt; settled debts leave the outstanding list but their receipts remain in history.

## 4. Archive a group or Event

```mermaid
sequenceDiagram
  participant O as Owner
  participant S as GroupBudgetService / GroupFinancialLifecycle
  participant DB as PostgreSQL
  O->>S: DELETE /group-budgets/{id}  (an Event-linked group is archived through DELETE /trips/{eventId})
  S->>DB: lock group and participants (fixed order)
  S->>DB: any group_debt_balances row with remaining > 0?
  alt obligations remain (even reciprocal pairs netting to zero)
    S-->>O: 409 GROUP_HAS_OUTSTANDING_DEBT (nothing changes)
  else
    S->>DB: set archived_at on group (and its Event); pending offset proposals -> STALE with notifications
    S-->>O: 204
  end
  Note over S,DB: history, receipts and notifications are retained; new expenses -> 409 GROUP_ARCHIVED; queued alert jobs become no-ops
```

## 5. Member import into an Event

```mermaid
sequenceDiagram
  participant UI as Import selector
  participant G as Group APIs
  UI->>G: GET /group-budgets?kind=ALL
  UI->>G: GET /group-budgets/{source}/members (selected sources only)
  UI->>UI: dedupe by userId, exclude actor, existing members, target
  UI->>G: POST /trips/{eventId}/members {userId} one request per user (after the Event exists)
  G-->>UI: 201 added / 409 already member / 403, 404 rejected / unknown outcome
  UI->>G: unresolved users: re-read target members first, then retry only those still absent
```

No atomic bulk import, no rollback or recreation of the Event, no roles or finances copied, no later synchronization.

## 6. Settlement visibility

Receivables and payables come only from `group_debt_balances` (never from paid-minus-share). `GET /api/finance/statistics` aggregates them per counterparty across groups; the debts screens (`/debts/mine`, group debts) provide detail. Receipts carry no group id; the group is resolved through the debt.

## 7. Status summary

| Flow | Status |
|---|---|
| Expense with equal/manual allocation, group scope, wallet debit, alert enqueue | Implemented & verified (live) |
| Debt payment, replay, recovery, stale version, installments | Implemented & verified (live, API) |
| Archive protection and history | Implemented & verified (live, API) |
| Member import | API verified live; UI by widget tests only |
| Offsets (consent flow) | Implemented; milestone evidence (GB-03); not re-run in MVP-final |
