# 07 — Entity and relationship descriptions

Narrative companion to the ERD in [06](06-database-schema-and-erd.md). Entities are the Java JPA classes (`*Entity`) plus JDBC-only tables (payments, offsets, wallet transfers, bearer tokens, plan requests). Rule IDs (`BR-*`, `SD-*`) refer to [BUSINESS_RULES_REGISTER.md](BUSINESS_RULES_REGISTER.md) and [SYSTEM_DESIGN_DECISIONS.md](SYSTEM_DESIGN_DECISIONS.md).

## 1. Identity and personal finance

| Entity | Meaning | Key relationships and rules |
|---|---|---|
| **User** (`users`) | account; email unique case-insensitively; soft-closed via `deleted_at`; avatar delivery URL `avatar_url` plus server-generated Cloudinary asset id `avatar_public_id` (V20, nullable, unique, always in the `budgetbuddy/avatars/user-<id>-<random>` namespace) | owns wallets, categories, budgets, transactions, notifications, tokens. A closed user cannot act (BR-31); closure is blocked by outstanding obligations |
| **Wallet** | a money container (cash, bank, e-wallet, credit card) with a whole-VND balance | belongs to one user; one default; archived instead of deleted; balance changes only through expense, transfer or payment writers |
| **Category** | label for expenses; `user_id` NULL = system, otherwise user-owned | unique per user by name; system names repaired by V19 |
| **Budget** | personal monthly limit (`month` = first day) | one per user and month; has per-category limits; evaluated by the personal alert worker |
| **Transaction** | a recorded expense (`amount` > 0, `date`, `input_source` MANUAL or AI) | recorded by `user_id`, paid by `paid_by_user_id` (recorder = payer today); optional wallet debit; soft-deleted; `group_budget_id` is the canonical shared scope, `trip_id` the Event compatibility mirror |
| **WalletTransfer** | own-wallet transfer receipt keyed by `(user, request_key)` | idempotency record; touches wallets without foreign keys |

## 2. Shared finance

| Entity | Meaning | Key relationships and rules |
|---|---|---|
| **GroupBudget** | the canonical shared financial scope: name, tag, owner, optional lifetime limit, archive state | zero or one Event; many members, category limits, expenses; NULL limit = tracking-only (BR-25) |
| **Trip / Event** | a time-bounded activity wrapper around exactly one GroupBudget | `group_budget_id` NOT NULL UNIQUE; created atomically with its group and OWNER; the UI shows the Event name, the group keeps its own independent name (BR-01..04) |
| **GroupBudgetMember** | membership with role OWNER/MEMBER and `left_at` | one OWNER; departed members keep access to their own debts and receipts (BR-05, BR-06) |
| **GroupBudgetCategoryLimit** | per-category lifetime limit of a group | positive; independent of the total (BR-26) |
| **EventExpenseSplit** (allocation / debt row) | the share of one expense that a participant owes | debtor = `user_id`, creditor = payer; superseded rows are retired, not deleted (BR-10); versions `settlement_version` and `receiving_route_version` guard concurrent edits |
| **MemberPayment** | immutable receipt of a money transfer between users | `DEBT_PAYMENT` (installment 1..3 against a split) or `DIRECT_TRANSFER`; idempotency by `(sender, request_key)` plus fingerprint (BR-12..14) |
| **DebtOffsetProposal / Allocation** | bilateral netting of reciprocal debts requiring counterparty consent | statuses PENDING/APPLIED/REJECTED/CANCELLED/STALE; applied offsets are non-cash (BR-15) |

Derived `group_debt_balances` is the single authoritative source of "who owes whom how much now" (BR-18).

## 3. Alerts, notifications and devices

| Entity | Meaning | Key relationships and rules |
|---|---|---|
| **BudgetAlertState** | per-user alert state for a scope (BUDGET, CATEGORY, GROUP) with breach episode counter | one row per `(user, scope_key, alert_type)`; recovery is silent |
| **Notification** | durable inbox message and the delivery work item | alert notifications unique per `(alert_state, episode)`; payment/offset notifications unique per `(user, financial_event_key)`; `status` PENDING/SENT/FAILED reflects *push delivery*, not inbox presence |
| **AlertEvaluationJob / GroupAlertEvaluationJob** | coalescing queue rows (requested vs processed version) | enqueued in the writer's transaction; claimed with a lease (`locked_until`) and committed only if the lease is still owned |
| **PushSubscription** | an FCM device token with type WEB/ANDROID/IOS | unique token; pruned only on an unregistered-token result |
| **AuthBearerToken** | SHA-256 hash of a Bearer token with expiry | raw token returned once at login |

## 4. AI and catalogue

| Entity | Meaning |
|---|---|
| **DailyPlan / DailyPlanItem / DailyPlanRequest** | an AI-assisted day plan (items may link to a created transaction); requests give create/append/replace idempotency |
| **ActivityTemplate** | quick-entry templates; `user_id` NULL = system defaults |
| **ActivityCatalog** | static reference data used by the activity recommender (no user ownership) |

## 5. Relationship summary

```mermaid
flowchart LR
  U[User] -->|owns| W[Wallet]
  U -->|records| T[Transaction]
  T -->|scoped by| G[GroupBudget]
  E[Event/Trip] ---|1:1| G
  G -->|has| M[Members]
  T -->|allocated into| S[Split = debt row]
  S -->|settled by| P[MemberPayment receipt]
  S -->|reduced by| O[Applied offset]
  G -->|queues| J[Alert job]
  J -->|produces| N[Notification]
  N -->|delivered to| D[PushSubscription]
```

## 6. Status

Entities and constraints **implemented & verified** through V19 (live runtime and milestone evidence). Avatar metadata on `User` (V20) is **implemented**; real Cloudinary upload is **not verified** until credentials are supplied; migration/behaviour test results are tracked in [14](14-cloudinary-avatar-storage.md) and [17](17-integration-and-testing-evidence.md).
