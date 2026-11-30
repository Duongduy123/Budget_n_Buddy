# Backend architecture overview

Accepted state through GB-05A. Source of truth is the code under [backend/src/main/java/com/budgetbuddy](../../backend/src/main/java/com/budgetbuddy); this overview was derived from package inspection plus accepted documents and is not an exhaustive audit. Areas not re-verified here (AI, push, templates, categories, authentication internals) are described only at package level with pointers.

## 1. Technology and runtime

| Item | Fact | Source |
|---|---|---|
| Language / framework | Java 17, Spring Boot 3.3.5, Spring Security, Spring Data JPA + `JdbcTemplate`, Maven | [pom.xml](../../backend/pom.xml) |
| Database | PostgreSQL 16, schema owned by Flyway (V1–V18); active profile `postgres` sets `ddl-auto=none` | [application-postgres.properties](../../backend/src/main/resources/application-postgres.properties), [migrations](../../backend/src/main/resources/db/migration) |
| Sessions | JDBC sessions (V4) for browsers, bearer tokens for mobile/CLI | `config/SecurityConfig` (committed behavior; see §7) |
| Packaging | Multi-stage [Dockerfile](../../backend/Dockerfile) (Maven build, JRE 17 runtime, non-root); [docker-compose.yml](../../docker-compose.yml) with `postgres:16-alpine` and backend on port 8081; isolated per-run integration override [docker-compose.integration.yml](../../docker-compose.integration.yml) used by `scripts/compose-smoke/run.sh` (accepted, GB-05S.1); `backend/.dockerignore` keeps `.env` and `target/` out of the build context | files |
| Config | `.env` loaded by `DotenvEnvironmentPostProcessor`; push/AI modes `simulated` by default | [AGENTS.md §3–4](../../AGENTS.md) |

## 2. Package map

| Package | Responsibility |
|---|---|
| `auth`, `common/security` | Registration, login, sessions, bearer tokens, request authentication filter, closed-account rejection |
| `budget`, `alert` | Personal monthly budgets and category limits; personal alert evaluation/forecast; **group** alert evaluation, durable jobs, leases, workers |
| `transaction` | Expenses (`TransactionService` is the single writer), scope normalization (`TransactionScopeNormalizer`), NL expense parser |
| `event` | Events (Trip), GroupBudget management and lifecycle, canonical group financial API/read service, expense allocation (`EventExpenseAllocationService`) |
| `payment` | Debt read model (`DebtQueryService`, `DebtBalance`), payments (`MemberPaymentService`), offsets (`DebtOffsetService`), `FinancialMutationGuard`, `WholeVndDeserializer` |
| `wallet` | Wallets, transfers, receiving-route versions |
| `notification`, `push` | Durable notifications; push delivery workers and FCM/simulated senders (retry/prune semantics in [AGENTS.md §2](../../AGENTS.md)) |
| `ai` | AI Buddy, tool executor, daily plans, financial RAG; uses existing writers, no separate money path |
| `category`, `template` | Categories (system/user), templates |
| `config` | Security, Firebase, OpenAPI, dotenv, worker config, strict integer binding |

## 3. Data model essentials

- **Personal:** `users`, `wallets`, `transactions` (null group = personal), `budgets`, `budget_category_limits`, `categories`.
- **Shared:** `group_budgets` (name, tag, owner, nullable `total_limit`, `archived_at`), `group_budget_members` (PK group+user, one OWNER via partial unique index, `left_at`), `group_budget_category_limits`, `trips` (1:1 with a group via `UNIQUE` FK).
- **Financial scope:** `transactions.group_budget_id` + retained `trip_id` mirror (V17); `event_expense_splits` (allocation, versions, retirement) and `debt_offset_proposals` / `debt_offset_allocations` with required group scope (V18); `member_payments` receipts with unique `(sender, request_key)` and fingerprint.
- **Derived:** `group_debt_balances` view and `event_debt_balances` projection; `financial_data_review` view.
- **Alerts/notifications:** `group_alert_evaluation_jobs`, `alert_evaluation_jobs`, `budget_alert_states`, `notifications`.
- ERDs: [Technical Design §3](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md).

## 4. Financial write path (cross-cutting)

1. Controller → service (`TransactionService`, `MemberPaymentService`, `DebtOffsetService`, `GroupBudgetService`, `TripService`) inside one transaction.
2. `FinancialMutationGuard` discovers and locks the participant scope in the single order of [SD-05](SYSTEM_DESIGN_DECISIONS.md#sd-05-one-financial-lock-order) and rejects closed accounts.
3. Scope normalization derives group/Trip pair and enforces the capability flag ([SD-11](SYSTEM_DESIGN_DECISIONS.md#sd-11-capability-flag)).
4. Writers change wallets, expenses, splits, receipts, versions and enqueue alert jobs ([SD-13](SYSTEM_DESIGN_DECISIONS.md#sd-13-durable-alert-jobs-with-transactional-enqueue)) in the same transaction; durable notifications are written in-transaction, delivery is asynchronous.
5. Database constraints and triggers (V17/V18) are the last line of defense for scope consistency and provenance immutability.

## 5. Read path

Debt and summary reads use canonical SQL (`DebtQueryService`, `GroupFinancialReadService`). Authorization and data selection share one statement or a `REPEATABLE_READ` snapshot; former members only see their own history ([TD §6.2](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md)).

## 6. Background processing

| Worker | Queue | Safety |
|---|---|---|
| Personal alert worker | `alert_evaluation_jobs` | lease-fenced ([ADR](../../ALERT_WORKER_LEASE_OWNERSHIP_DECISION.md)) |
| Group alert worker | `group_alert_evaluation_jobs` | lease-fenced; evaluation serialized with archive ([SD-14](SYSTEM_DESIGN_DECISIONS.md#sd-14-lease-fenced-workers), [SD-15](SYSTEM_DESIGN_DECISIONS.md#sd-15-evaluation-serialized-with-archive-and-writers)) |
| Push delivery worker | `notifications` | decoupled retry vs subscription pruning ([AGENTS.md §2](../../AGENTS.md)); not re-verified in this consolidation |

## 7. Security posture (accepted vs open)

Accepted: authenticated filter chain for all non-public routes; CSRF protection for cookie-authenticated unsafe requests with an exemption only for validated bearer tokens; closed-account rejection; group authorization rules (BR-05..BR-08, BR-31, BR-32). **Accepted (GB-05S/05S.1):** `X-Frame-Options: DENY` and an optional `release` profile (`ReleaseConfigurationGuard`) that fails startup unless cookies are Secure, origins are explicit HTTPS non-local origins, docs/OpenAPI/Swagger/H2 are disabled and Flyway is the sole schema authority ([SD-18](SYSTEM_DESIGN_DECISIONS.md#sd-18-csrf-and-release-profile-security-gb-05s-candidate), [GB-05S report](../group-budget/GB-05S-IMPLEMENTATION-REPORT.md)). The earlier uncommitted CSRF-disabling edit was never accepted. Browser, TLS and proxy verification remain open.

## 8. Pending (not implemented)

GB-05B migration/restore rehearsal and mirror/dependency checks; GB-05C measured query and lock costs; GB-06 standalone frontend workspace and public activation; the frontend end-to-end test layer ([TESTING_AND_VALIDATION.md](TESTING_AND_VALIDATION.md); the Compose layer exists as a GB-05S candidate).
