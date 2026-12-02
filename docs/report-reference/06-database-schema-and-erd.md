# 06 — Database schema and current ERD

Derived from Flyway migrations **V1..V20** (`backend/src/main/resources/db/migration`), the schema authority (`ddl-auto=none`, V1 frozen). 2026-12-02. All money columns are `BIGINT` whole VND; surrogate keys are `INTEGER GENERATED ALWAYS AS IDENTITY`; most tables have `created_at`/`updated_at` maintained by the `set_audit_timestamps()` trigger (timestamps are UTC `TIMESTAMP(6)` without offset).

> **V20 (hardening, Phase 4)** adds `users.avatar_public_id VARCHAR(255) NULL` for Cloudinary avatars ([14](14-cloudinary-avatar-storage.md)): `CHECK (avatar_public_id IS NULL OR avatar_public_id LIKE 'budgetbuddy/avatars/user-%')` and a partial unique index (one asset belongs to at most one user). Legacy rows keep it NULL; their `avatar_url` is never used to delete a remote asset. Status: **applied and verified on a fresh database** (V1..V20 on the isolated runtime, 2026-12-02; evidence `docs/evidence/MVP-HARDENING/avatar/results_http_unconfigured_runtime_7of7.txt`); the upgrade path from a populated V19 database was not separately rehearsed.

## 1. Entity-relationship diagram (tables after V20; V20 changes only `users`)

```mermaid
erDiagram
  users ||--o{ wallets : owns
  users ||--o{ categories : "owns (NULL = system)"
  users ||--o{ budgets : sets
  budgets ||--o{ budget_category_limits : has
  categories ||--o{ budget_category_limits : limits
  users ||--o{ transactions : records
  categories ||--o{ transactions : classifies
  wallets o|--o{ transactions : "debited by"
  group_budgets ||--o| trips : "1 Event max"
  group_budgets o|--o{ transactions : "canonical scope"
  trips o|--o{ transactions : "Event mirror"
  group_budgets ||--o{ group_budget_members : has
  users ||--o{ group_budget_members : joins
  group_budgets ||--o{ group_budget_category_limits : has
  categories ||--o{ group_budget_category_limits : limits
  transactions ||--o{ event_expense_splits : allocates
  users ||--o{ event_expense_splits : "owes share"
  group_budgets ||--o{ event_expense_splits : scopes
  event_expense_splits ||--o{ member_payments : "paid by"
  users ||--o{ member_payments : "sends / receives"
  wallets ||--o{ member_payments : "from / to"
  group_budgets ||--o{ debt_offset_proposals : scopes
  debt_offset_proposals ||--o{ debt_offset_allocations : applies
  event_expense_splits ||--o{ debt_offset_allocations : reduces
  users ||--o{ wallet_transfers : requests
  users ||--o{ budget_alert_states : tracked
  budget_alert_states ||--o{ notifications : "episodes"
  member_payments o|--o{ notifications : "payment notice"
  debt_offset_proposals o|--o{ notifications : "offset notice"
  users ||--o{ notifications : receives
  users ||--o{ alert_evaluation_jobs : queues
  group_budgets ||--o| group_alert_evaluation_jobs : queues
  users ||--o{ push_subscriptions : registers
  users ||--o{ auth_bearer_tokens : holds
  users ||--o{ daily_plans : plans
  daily_plans ||--o{ daily_plan_items : contains
  daily_plans ||--o{ daily_plan_requests : "idempotency"
  users o|--o{ activity_templates : "custom (NULL = system)"
  categories ||--o{ activity_templates : defaults

  users {
    int id PK
    string name
    string email "unique on lower(trim(email))"
    string password_hash
    string currency "default VND"
    text avatar_url "nullable HTTPS delivery URL"
    string avatar_public_id "V20; nullable; unique; budgetbuddy/avatars/user-id-random"
    bool notifications_enabled
    bool budget_alerts_enabled
    bigint receiving_route_version
    timestamp deleted_at "soft close"
  }
  wallets {
    int id PK
    int user_id FK
    string name
    string wallet_type "CASH BANK E_WALLET CREDIT_CARD"
    bigint balance
    string currency
    bool is_default
    timestamp archived_at
  }
  categories {
    int id PK
    int user_id FK "NULL system category"
    string name "unique (user_id, name) nulls not distinct"
    bool is_active
  }
  budgets {
    int id PK
    int user_id FK
    date month "first day; unique (user_id, month)"
    bigint total_limit "> 0"
  }
  budget_category_limits {
    int budget_id PK
    int category_id PK
    bigint limit "> 0"
  }
  group_budgets {
    int id PK
    int owner_id FK
    string name "non-empty, trimmed"
    string tag "FAMILY FRIENDS WORK TRAVEL CELEBRATION OTHER"
    bigint total_limit "NULL = tracking-only, else > 0"
    timestamp archived_at
  }
  trips {
    int id PK
    string name
    int created_by FK
    date start_date
    date end_date
    int group_budget_id FK "NOT NULL UNIQUE; unique (id, group_budget_id)"
    timestamp archived_at
  }
  group_budget_members {
    int group_budget_id PK
    int user_id PK
    string role "OWNER MEMBER; one OWNER per group"
    timestamp joined_at
    timestamp left_at
  }
  group_budget_category_limits {
    int group_budget_id PK
    int category_id PK
    bigint limit "> 0"
  }
  transactions {
    int id PK
    int user_id FK "recorder"
    int category_id FK
    bigint amount "> 0"
    timestamp date
    string input_source "MANUAL AI"
    int group_budget_id FK "canonical scope (V17)"
    int trip_id FK "Event mirror; (trip_id, group_budget_id) FK"
    int wallet_id FK
    int paid_by_user_id FK
    timestamp deleted_at "soft delete"
  }
  event_expense_splits {
    int id PK
    int transaction_id FK
    int group_budget_id FK "NOT NULL (V18)"
    int trip_id FK "nullable (V18)"
    int user_id FK "debtor"
    bigint share_amount
    bool legacy_settled
    int receiving_wallet_id FK
    bigint settlement_version
    bigint receiving_route_version
    timestamp retired_at "superseded allocation kept as history"
  }
  member_payments {
    int id PK
    int sender_user_id FK
    int recipient_user_id FK
    int from_wallet_id FK
    int to_wallet_id FK
    bigint amount "> 0"
    string payment_type "DIRECT_TRANSFER DEBT_PAYMENT"
    int debt_split_id FK
    int installment_number "1..3; unique per debt"
    string request_key "unique (sender, request_key)"
    string request_fingerprint "SHA-256"
  }
  debt_offset_proposals {
    int id PK
    int group_budget_id FK
    int trip_id FK "nullable"
    int proposer_user_id FK
    int counterparty_user_id FK
    bigint amount
    string status "PENDING APPLIED REJECTED CANCELLED STALE"
  }
  debt_offset_allocations {
    int proposal_id PK
    int debt_split_id PK
    bigint amount
    bigint expected_version
  }
  wallet_transfers {
    int id PK
    int user_id FK
    string request_key "unique (user_id, request_key)"
    int from_wallet_id "no FK"
    int to_wallet_id "no FK"
    bigint amount "> 0"
  }
  budget_alert_states {
    int id PK
    int user_id FK
    string scope_type "BUDGET CATEGORY GROUP"
    string scope_key
    int breach_episode
    bool is_breached
  }
  notifications {
    int id PK
    int user_id FK
    int alert_state_id FK "nullable since V10"
    int breach_episode
    string notification_type
    string status "PENDING SENT FAILED"
    int attempt_count
    timestamp processing_lease_until
    int payment_id FK
    int offset_proposal_id FK
    string financial_event_key "unique (user_id, key)"
    timestamp read_at
  }
  alert_evaluation_jobs {
    int id PK
    int user_id FK
    date budget_month "unique (user_id, month)"
    int requested_version
    int processed_version
    timestamp locked_until
  }
  group_alert_evaluation_jobs {
    int id PK
    int group_budget_id FK "unique"
    int requested_version
    int processed_version
    timestamp locked_until
  }
  push_subscriptions {
    int id PK
    int user_id FK
    string fcm_token "unique"
    string device_type "WEB ANDROID IOS"
  }
  auth_bearer_tokens {
    char token_hash PK "SHA-256, raw token never stored"
    int user_id FK
    timestamptz expires_at
  }
  daily_plans {
    int id PK
    int user_id FK
    date plan_date "unique (user_id, plan_date)"
    bigint version
    string status "ACTIVE COMPLETED CANCELLED"
  }
  daily_plan_items {
    int id PK
    int plan_id FK
    int category_id FK
    bigint estimated_amount
    int transaction_id FK
  }
  daily_plan_requests {
    int user_id PK
    string request_key PK
    int plan_id FK
    string mode "CREATE APPEND REPLACE"
  }
  activity_templates {
    int id PK
    int user_id FK "NULL system template"
    int category_id FK
    string name
  }
```

Not drawn: `activity_catalog` (standalone reference data for the AI recommender: title, setting INDOOR/OUTDOOR/HYBRID, group size, estimated cost, tags) and the Spring Session tables `SPRING_SESSION` / `SPRING_SESSION_ATTRIBUTES` (V4, framework schema). Wallet-to-wallet transfers touch `wallets` by id without a foreign key (V9: `from_wallet_id`, `to_wallet_id` are plain integers).

## 2. Views (read models)

| View | Definition summary | Used by |
|---|---|---|
| `group_debt_balances` (V18, canonical) | one row per live, non-retired split with `user_id <> payer`; `remaining = share − paid − applied-offset − legacy-settled`; creditor = `coalesce(paid_by_user_id, user_id)` | `DebtQueryService`, statistics, archive guard, summaries |
| `event_debt_balances` (V11/V12/V18) | Event projection of `group_debt_balances` (adds `trip_id`) | legacy Event endpoints |
| `financial_data_review` (V9/V14/V18) | uncertain historical data (e.g. legacy expenses without wallet) for review; never rewrites records | data review, no runtime path |

## 3. Key database-level invariants

| Invariant | Mechanism |
|---|---|
| One OWNER per group | partial unique index `uq_gbm_single_owner` |
| Avatar asset belongs to one user, only inside the avatar namespace | `chk_users_avatar_public_id_namespace`, partial unique index `idx_users_avatar_public_id` (V20) |
| One group per Event, at most one Event per group | `trips.group_budget_id NOT NULL UNIQUE` |
| Transaction Event mirror consistent with its group | composite FK `(trip_id, group_budget_id)` → `trips(id, group_budget_id)` + `check_transaction_event_mirror` trigger (V17) |
| Group tags fixed, names trimmed | `ck_group_tag`, `ck_group_name` (V16) |
| Budgets positive; tracking-only group limit is NULL (never 0) | `CHECK (total_limit > 0)`; `group_budgets.total_limit IS NULL OR > 0` |
| Idempotent money requests | `uq_member_payment_request (sender, request_key)`, `uq_wallet_transfer_request`, `uq_offset_request`, `daily_plan_requests` PK |
| Installments 1..3 per debt | `uq_member_payment_installment`, `chk_member_payment_debt` |
| One live allocation per (expense, user) | `uq_event_splits_active_tx_user` partial unique index (V12) |
| Immutable financial provenance | `immutable_financial_provenance()` triggers on splits and proposals (V18) |
| One notification per alert episode; one per financial event key | `uq_notifications_state_episode`, `uq_notification_financial_event` |
| One alert job per user-month / per group (coalescing) | `uq_alert_jobs_user_month`, `uq_group_alert_jobs_group` |
| System categories repaired, IDs unchanged | V19 (renames exact corrupted names where `user_id IS NULL`; collisions reported, never merged) |

## 4. Migration history (one line each)

| V | Change |
|---|---|
| 1 | baseline: users, categories, budgets (+limits), group_budgets, trips, transactions, members, group limits, alert states, notifications, alert jobs, push subscriptions |
| 2 | FCM subscriptions (fcm_token, device_type) |
| 3 | group alert jobs; GROUP scope in alert states |
| 4 | Spring Session JDBC tables |
| 5 | AI daily plans and items |
| 6 | activity templates |
| 7 | wallets, event expense splits, activity catalog; user profile columns (currency, avatar_url, notification flags); expense wallet/payer/title columns |
| 8 | system categories (encoding defect later repaired by V19) and Bearer token hashes |
| 9 | wallet transfer receipts, financial data review view |
| 10 | member payments, offset proposals/allocations, soft deletion/archive columns, financial notification keys |
| 11–14 | unified debt balance view, retained superseded allocations, receiving-route versions, inactive-resource review exclusions |
| 15 | daily-plan operations (version, idempotency requests) |
| 16 | group metadata (name, tag) with ownership preflight |
| 17 | canonical `transactions.group_budget_id` + Trip mirror constraints |
| 18 | canonical group scope for splits/proposals, `group_debt_balances`, provenance triggers |
| 19 | repair of corrupted system category names |
| 20 | `users.avatar_public_id` (namespace check, partial unique index) for Cloudinary avatars |

## 5. Discrepancies and status

| Item | Note |
|---|---|
| `data-schema.txt` (root, 2026-11-06 DBML) | an early *design model*: lacks wallets, splits, payments, V16–V18 scope columns; use migrations and this document instead. `report&diagrams/task3_er_diagram.png` is likewise historical |
| `application.properties` default `ddl-auto=update` | overridden by `application-postgres.properties` (`none`), which is the default active profile; Flyway is the schema authority |
| Status | Schema through **V20 implemented & verified**: the fresh migration chain (20 migrations) was applied on the isolated runtimes, and the MVP regression journeys (63/63) ran on top of it. One older migration-upgrade test (`PaymentFoundationMigrationPostgresTest`, V16 fixture) fails identically at baseline, see [17](17-integration-and-testing-evidence.md). Known limitation: the `19` migration-count expectations in the test and smoke tooling are owned by the testing track and must be updated to 20 |
