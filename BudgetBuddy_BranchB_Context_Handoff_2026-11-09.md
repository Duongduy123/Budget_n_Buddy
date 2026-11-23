# Budget&Buddy — Independent-branch context handoff

**Reference date:** 2026-11-09  
**Audience:** a new coding model working on **Branch B**: an independent code branch/workspace derived from the original Budget&Buddy codebase, with `report&diagrams/` available.  
**Document status:** consolidated *requirements and approved decisions*, NOT a claim of existing Branch B implementation, and NOT blanket permission to edit/run anything.

## 0. Non-negotiable context boundary

There are TWO independent development branches:

- **Branch A (Codex–Gemini):** a separate staged backend initiative with its own milestone identifiers, migrations, entity mappings, test evidence and progress documents.
- **Branch B (your workspace):** independently created from the original codebase. You have the original report/diagrams and whatever source actually exists in your own checkout. **Do not assume** Branch A files, schema migrations, Java entities, repositories, implementation stages, tests, evidence, or plans exist here. **Do not ask to open Branch A paths or silently merge/copy from it.**

The portable information below is the **approved target behavior**, conceptual data model, design conflict resolutions and explicitly unresolved decisions, irrespective of how Branch B is implemented.

To determine implementation status, inspect **only Branch B** (`git status`, source tree, migrations, tests, API handlers) under its authorized scope. For every feature, report separately:

- **APPROVED REQUIREMENT / DECISION** — business contract to preserve;
- **TARGET SCHEMA** — model to implement/validate if not present;
- **OBSERVED IN BRANCH B** — concrete file/symbol and verified evidence, or `NOT VERIFIED`;
- **OPEN DECISION / PROPOSAL** — NOT a license to invent behavior;
- **IMPLEMENTED / TESTED** — only if independently evidenced in Branch B.

### Source precedence

1. Latest explicit user instruction specific to Branch B.
2. Approved cross-branch business/architecture decisions in **this handoff** (dated through 2026-11-09).
3. Actual Branch B source/config/runtime evidence **for what is implemented**, not as automatic authority to change requirements.
4. Revised target model `data-schema.txt` (supplied below even if absent in Branch B).
5. `report&diagrams/report.pdf`, SD/AD/activity/ER/relational diagrams: legacy assignment references that may contain superseded options.

When (4) or (5) conflict with a later explicit decision, keep the later approved decision and **log the discrepancy**. A design model is not executable SQL. No automatic production migrations, credentials, network calls, writes, or deployment from this briefing alone.

## 1. Corrections to the model's previous read of `report&diagrams/`

| Previous statement | Correct cross-branch interpretation |
| --- | --- |
| Trip creation atomically inserts `group_budgets` + `trips` + initial `group_budget_members(OWNER)` | **Approved.** TripService should own all three repositories and one transaction; rollback on any failure. Does not imply this already exists in Branch B. |
| These are the *only* tables related to trips | **Incomplete.** `group_budget_category_limits` is also in target schema (its write APIs are out of MVP), and `transactions.trip_id` is an optional tag. |
| `total_limit = NULL` is tracking-only | **Approved.** Positive limit or NULL; never treat NULL as zero or generate overrun alerts for a tracking-only group. |
| Nightly scheduler *creates* evaluation jobs at 23:59, and transaction writes never touch alert work | **Outdated/incomplete.** Business mutations **atomically upsert durable evaluation jobs** immediately, but do **not** perform forecasts or push delivery. At **23:59 Asia/Ho_Chi_Minh**, nightly activation makes evaluation eligible; scheduler must also evaluate active scopes on days with no changes. Exact activation strategy remains open. |
| Alert system only needs `budget_alert_states` and `notifications` | **Incomplete.** Target also has `alert_evaluation_jobs` and `push_subscriptions` (four alert/delivery tables in total). |
| >=3 days; `spent/elapsed days × period length`; >=100% triggers a new episode | High-level forecast direction is from the report. Exact meaning of sufficient history, local cutoff, timezone boundaries, integer rounding, sparse-data recovery and cross-month trips remain **OPEN**. Never implement guesses as approved facts. |
| Retry failed push 5 times | Binding rule is **at most five total delivery attempts**, not five retries in addition to the first send. Exact retry schedule, crash handling and multi-device result policy remain open. |
| `notifications.status` requires `PROCESSING` | **Not approved.** Target schema uses `PENDING/SENT/FAILED`; use lease fields without silently adding a `PROCESSING` status. Job status `PENDING` is canonical for queued work, but a complete job-status enum is **not yet approved**. |
| Trip/notification backend is absent | This may be true in Branch B, but **must be checked against Branch B**. Progress from Branch A is irrelevant to that observation. |
| Sprint 2 should directly implement Trip and Notification APIs together | **Not automatically authorized.** Inspect local prerequisites; durable job foundation must precede transaction/budget write services if those writers promise job upserts. Backend tasks require Branch B's own agreed scopes and execution authorization. |

## 2. Approved stack/data invariants (target, not proof of local implementation)

- Target backend: Java 21, Spring Boot based on **the version actually in Branch B's `pom.xml`**. The Branch A Spring Boot 4.1.2 baseline must **not** be presumed present here. Verify versions before proposing changes.
- Approved persistent engine target: **PostgreSQL 16**, with **Flyway SQL migrations** and isolated PostgreSQL 16 tests where the environment is authorized. Do not run against an existing shared/production DB.
- All money is **integer whole VND**: PostgreSQL `BIGINT`, no monetary floating point. Every approved limit/expense must satisfy positivity; nullable group limit means tracking-only. Guard Java/API overflow and exact arithmetic; numeric API/wire range and forecast rounding are not yet fully approved.
- Surrogate PKs: database-generated **INTEGER** identity IDs (prefer `GENERATED ALWAYS AS IDENTITY` in actual SQL). Three association tables keep composite primary keys. Client UUID/string IDs are not the authoritative DB ID format.
- `created_at` and `updated_at` **required on every table**, including join tables. On insert equal timestamp; `created_at` immutable; on any SQL UPDATE, DB-authoritative audit logic refreshes `updated_at`. **Database triggers**, not JPA-only callbacks, are the approved enforcement mechanism.
- Timestamp storage: **UTC-normalized `timestamp(6) without time zone`**, microsecond precision. Convert explicitly; public temporal representation ISO 8601 with offset/Z where appropriate. Business month and trip calendar boundaries use **Asia/Ho_Chi_Minh**. Do not silently substitute `timestamptz`, JVM default locale or UTC calendar dates for local business dates. `DATE` remains for budget month/trip start/end.
- Accounts: trim email, enforce **case-insensitive uniqueness at database level**, with matching application normalization. Exact DB DDL is implementation detail to validate in Branch B.
- Categories: `user_id IS NULL` = system default; non-NULL = user-owned. One name per owner, including exactly one global default with a given name: PostgreSQL 15+ `UNIQUE NULLS NOT DISTINCT (user_id, name)`. An ordinary `UNIQUE(user_id,name)` is **insufficient** for NULL owners. Do not assume category names are case-insensitive unless separately approved.
- Backend authorization uses authenticated principal identity. Never trust arbitrary request-provided `user_id`, `owner_id`, or `created_by` without authorization. Check category default-or-owned visibility and user/group/trip membership with the responsible service; FK existence alone is insufficient.
- Deleting a trip must leave its transactions intact with `transactions.trip_id = NULL` (`ON DELETE SET NULL`). Full user-account deletion is intended to hard-delete all their owned/dependent data, including budgets/categories/trips and related resources, **without deleting unrelated users' financial records or system-default categories**. Specific FK actions for later alert/notification history still need explicit reconciliation; do not add speculative cascades.
- Never clamp a genuine utilization calculation to 100%. If spent/limit = 125%, the domain/API must report 125%. A visual progress bar *alone* may clamp for rendering. Existing Flutter mock-model DTO/visual choices are not automatically API contracts.

## 3. Complete revised target schema — 13 tables

**These are conceptual/DBML-derived table definitions to reconcile against Branch B. They are not claims that SQL migrations already exist in Branch B.** Every table additionally has non-null `created_at timestamp(6)` and `updated_at timestamp(6)` audit columns, subject to the DB-authoritative rules above.

### Nine core business tables

**1) `users`**
- `id INTEGER` PK identity; `name VARCHAR NOT NULL`; `email VARCHAR NOT NULL` unique under trim + case-insensitive policy; `password_hash VARCHAR NOT NULL`.

**2) `categories`**
- `id INTEGER` PK identity; `user_id INTEGER NULL` FK → users; `name VARCHAR NOT NULL`; `is_active BOOLEAN NOT NULL DEFAULT TRUE`.
- Unique `NULLS NOT DISTINCT (user_id, name)`; system defaults visible to all, user categories visible to owner; only authorized categories may be referenced. Category seed and CRUD/inactive-category policies **remain to be approved**.

**3) `budgets`**
- `id INTEGER` PK identity; `user_id INTEGER NOT NULL` FK → users; `month DATE NOT NULL` (first day of month only); `total_limit BIGINT NOT NULL > 0`.
- Unique `(user_id, month)`: at most one personal budget per user/month. A budget not present must be represented as unavailable/absent, not zero.

**4) `budget_category_limits`** (association with composite PK)
- `budget_id INTEGER NOT NULL` FK → budgets; `category_id INTEGER NOT NULL` FK → categories; `limit BIGINT NOT NULL > 0`; PK `(budget_id, category_id)`.
- Service checks category is default or belongs to budget's owner. Do **not** invent a rule that the sum of category limits must be <= total limit.

**5) `transactions`**
- `id INTEGER` PK identity; `user_id INTEGER NOT NULL` FK → users; `category_id INTEGER NOT NULL` FK → categories; `amount BIGINT NOT NULL > 0`; `date TIMESTAMP(6) NOT NULL` is occurrence timestamp, **not** creation time; `note TEXT NULL`; `input_source VARCHAR NOT NULL DEFAULT 'MANUAL'` with approved values `MANUAL`/`AI`; `trip_id INTEGER NULL` FK → trips with `ON DELETE SET NULL`.
- Index `(user_id, date)`, index `trip_id`. Owner must be authorized to reference category and optional trip tag. A transaction remains the user's own financial record even when tagged to a group trip.

**6) `trips`**
- `id INTEGER` PK identity; `name VARCHAR NOT NULL`; `created_by INTEGER NOT NULL` FK → users; `start_date DATE NOT NULL`; `end_date DATE NOT NULL`; `group_budget_id INTEGER NOT NULL UNIQUE` FK → group_budgets.
- `end_date >= start_date`; index `(created_by, start_date, end_date)`.

**7) `group_budgets`**
- `id INTEGER` PK identity; `owner_id INTEGER NOT NULL` FK → users; `total_limit BIGINT NULL`, with `total_limit IS NULL OR total_limit > 0`.
- NULL means tracking-only; no overrun forecast/alert. Ownership must align with trip's `created_by` and initial OWNER membership (using approved SQL safeguards/service validation, not a bare FK claim).

**8) `group_budget_members`** (composite PK)
- `group_budget_id INTEGER NOT NULL` FK → group_budgets; `user_id INTEGER NOT NULL` FK → users; `role VARCHAR NOT NULL` in `OWNER/MEMBER`; `joined_at TIMESTAMP(6) NOT NULL`; `left_at TIMESTAMP(6) NULL`; PK `(group_budget_id, user_id)`.
- Initial creation always inserts creator as OWNER. Membership administration is **outside MVP**. Composite PK cannot preserve multiple independent leave/rejoin history records; keep this limitation instead of redesigning without permission.

**9) `group_budget_category_limits`** (composite PK)
- `group_budget_id INTEGER NOT NULL` FK → group_budgets; `category_id INTEGER NOT NULL` FK → categories; `limit BIGINT NOT NULL > 0`; PK `(group_budget_id, category_id)`.
- Exists in target data model, but separate per-category group-limit write/controller behavior is **not included in the current MVP**.

### Four background alert/delivery tables

**10) `budget_alert_states`**
- `id INTEGER` PK identity; `user_id INTEGER NOT NULL` FK → users; `scope_type VARCHAR NOT NULL` in `BUDGET/CATEGORY/GROUP`; `scope_key VARCHAR NOT NULL` (examples `budget:12`, `budget:12:cat:3`, `group:93`); `budget_id INTEGER NULL` FK → budgets; `group_budget_id INTEGER NULL` FK → group_budgets; `category_id INTEGER NULL` FK → categories; `alert_type VARCHAR NOT NULL DEFAULT 'FORECAST_OVERRUN'`; `is_breached BOOLEAN NOT NULL DEFAULT FALSE`; `breach_episode INTEGER NOT NULL DEFAULT 0 CHECK >=0`; `breached_since TIMESTAMP(6) NULL`; `recovered_at TIMESTAMP(6) NULL`; `last_evaluated_at TIMESTAMP(6) NULL`.
- CHECK shape: `BUDGET`: budget_id only; `CATEGORY`: budget_id + category_id only; `GROUP`: group_budget_id only. Unique `(user_id, scope_key, alert_type)`; index `(user_id, is_breached)`.
- Authorization, scope-key consistency and eligible group notification recipients need service-level verification/finalized policy.

**11) `notifications`**
- `id INTEGER` PK identity; `user_id INTEGER NOT NULL` FK → users; `alert_state_id INTEGER NOT NULL` FK → states; `breach_episode INTEGER NOT NULL >=0`; `notification_type VARCHAR NOT NULL`; `title VARCHAR NOT NULL`; `message TEXT NOT NULL`; `channel VARCHAR NOT NULL DEFAULT 'PUSH'`; `status VARCHAR NOT NULL DEFAULT 'PENDING'` in `PENDING/SENT/FAILED`; `attempt_count INTEGER NOT NULL DEFAULT 0 >=0`; `max_attempts INTEGER NOT NULL DEFAULT 5 >0`; `next_attempt_at TIMESTAMP(6) NULL`; `processing_lease_until TIMESTAMP(6) NULL`.
- Optional context: `budget_id`, `group_budget_id`, `category_id`, `source_transaction_id` (all nullable integer FKs), `observed_amount BIGINT`, `threshold_amount BIGINT`, `forecast_amount BIGINT`, `provider_message_id VARCHAR`, `last_error TEXT`, `sent_at TIMESTAMP(6)`, `read_at TIMESTAMP(6)`.
- Unique `(alert_state_id, breach_episode)` ensures one **persistent notification record** per episode; index `(status, next_attempt_at)` and `(user_id, created_at)`. CHECK `attempt_count <= max_attempts` (but current DBML **does not itself cap max_attempts at 5**, so enforce the product rule). `read_at` is distinct from delivery `status`.

**12) `alert_evaluation_jobs`**
- `id INTEGER` PK identity; `user_id INTEGER NOT NULL` FK → users; `budget_month DATE NOT NULL` (first day of business month); `requested_version INTEGER NOT NULL DEFAULT 1 >=1`; `processed_version INTEGER NOT NULL DEFAULT 0`, constrained `0 <= processed_version <= requested_version`; `status VARCHAR NOT NULL DEFAULT 'PENDING'`; `attempt_count INTEGER NOT NULL DEFAULT 0 >=0`; `available_at TIMESTAMP(6) NULL`; `locked_until TIMESTAMP(6) NULL`; `last_error TEXT NULL`.
- Unique `(user_id, budget_month)`; index `(status, available_at)`. Do not infer allowed status enums, additional columns, retry/lease durations or immediate polling from the activity diagrams. Exactly `PENDING` is currently approved as the canonical queued status.

**13) `push_subscriptions`**
- `id INTEGER` PK identity; `user_id INTEGER NOT NULL` FK → users; `endpoint TEXT NOT NULL UNIQUE`; `p256dh TEXT NOT NULL`; `auth_key TEXT NOT NULL`; `user_agent VARCHAR NULL`; `last_success_at TIMESTAMP(6) NULL`.
- Subscription `endpoint`, `p256dh`, `auth_key` are sensitive; never expose/log casually. Subscription-registration API and actual Web Push provider integration require separate approval. Not enough to have this table to claim working push.

### Relationship / deletion reference

- users → categories, budgets, transactions, trip ownership, group-budget ownership, group membership, alert states/jobs, notifications and subscriptions.
- budgets → budget_category_limits, budget_alert_states; categories → personal/group category limits and transactions; group_budgets → trips, group_budget_members, group_budget_category_limits and group alert states; trips → nullable transactions tags.
- budget_alert_states → notifications; notifications may additionally reference budget, group budget, category and source transaction.
- Approved specifically: trip deletion **SETS transactions.trip_id NULL**; user deletion removes the owned/dependent graph without deleting unrelated users' transactions or global default categories. Any remaining notification FK-retention edge must be reconciled before actual DDL.
- Total **13 domain tables**: **9 core + 4 alert/delivery**. Of the 13, **10** have identity PKs and **3** association tables have composite PKs. All 13 have mandatory audit timestamps.

## 4. Trip creation and tagging business contract

1. Authenticate user from verified server principal. Do not use untrusted client `created_by` or `owner_id` as authority.
2. Validate nonblank/contractual trip name, `start_date`/`end_date`, `end_date >= start_date`, and optional `total_limit`: either NULL (tracking-only) or strictly positive whole VND.
3. In **ONE** database transaction owned by TripService, using its own repositories: (a) create `group_budgets(owner_id=current_user,total_limit)`, (b) create `trips(created_by=current_user,group_budget_id=new_id,dates...)`, (c) create `group_budget_members(group_budget_id,new_user_id,OWNER,joined_at=now)`.
4. All-or-nothing on any FK, ownership, uniqueness or persistence failure; never leave orphan group budget/trip/member.
5. After creation, MVP does **not** provide member add/remove APIs or standalone group-category-limit editing just because the schema has supporting tables.
6. Expense tagging: `transactions.trip_id` is nullable. User **chooses** trip tag; a date falling within a trip does **not** tag automatically. Require eligible current membership and transaction's **Asia/Ho_Chi_Minh business date** within `[start_date, end_date]`, inclusive. Validate again on transaction edit (date/user/category/trip changes as applicable).
7. Tagged expense counts once toward that user's normal monthly/category spending and also toward aggregate trip spending; do not double-count the single transaction within the personal total. Group total comes from actual authorized tagged transactions, not invented trip-expense rows.
8. If trip is deleted, transaction rows survive and are merely untagged. Group owner/member/category-limit dependent data require the approved retention/deletion policy.
9. Trip limits `NULL`: show actual spending, no divide-by-zero and **no group overspending alert**. Membership/rejoin history remains deferred.
10. API endpoint naming/DTO for Trip is **not inferred as implemented** by Branch B; verify/approve route and response shape locally.

## 5. Personal budget/category/report rules

- One `budgets` record per `(user_id, month)`, `month` normalized to first day; positive total budget. Upserts must be concurrency-safe.
- Default categories are shared; user-owned categories are private. All category IDs used by `transactions` and `budget_category_limits` must be validated as allowed for that user (ownership + active-category policy when approved). Ordinary FK existence does not suffice.
- `budget_category_limits.limit > 0`. Do not assume `SUM(category limits) <= total_limit`; this business rule was **not approved**.
- Monthly report has accurate totals, category distribution, daily trend, local business-month boundaries. If budget is absent, utilization is **unavailable**, not an invented 0%/100%.
- Utilization for an existing positive limit is `actual_spending / limit`; values may exceed 100%. Example: spent 125,000 / limit 100,000 = **125%**, not 100%.

## 6. Durable alert jobs: approved design, pending lifecycle details

### WRITE SIDE (not forecast execution)

- On successful **transaction create/update/delete** and approved **personal budget or category-limit mutation**, the owning business service must persist the mutation **and upsert affected evaluation-job row(s) in the same database transaction**.
- Unique logical job key: `(user_id, budget_month)`; never create duplicates. A new request coalesces with prior pending/in-processing/completed work and advances `requested_version` without allowing lost updates. `processed_version` records completed work, never overwrites a newer pending version.
- Cross-month transaction edit: enqueue **both old and new business months**. Batch confirmation: all transaction rows and their mandatory affected-month job upserts commit together or all roll back.
- If mandatory job upsert fails, **business write rolls back**. Do not return a successful write with missing durable job work.
- During transaction/budget HTTP request: **NO** forecast calculation, episode transition, push request, or blocking on a delivery worker.
- A write response term `QUEUED` (if used) means only that durable evaluation has been recorded, **not** that forecast/notification has already happened.

### NIGHTLY ACTIVATION AND EVALUATION

- Activate evaluation at **23:59 Asia/Ho_Chi_Minh**. A separate worker evaluates eligible scopes for a user: overall budget, its applicable category limits and eligible group trip budget scopes.
- Nightly evaluation must still occur when **no transaction changed that day**, and duplicate activation of the same night must be idempotent.
- The job processor must handle concurrent claims, crashed workers, lease expiry, retry/backoff, and stale completion. Claim of version `v` may only mark `v` processed; if the writer requested version `v+1`, that request **remains outstanding**.
- `available_at` and `locked_until` must be explicitly defined; `PENDING` is the canonical queued label. **Do not create new status enums, columns, an immediate poller, or ad-hoc mutation-triggered forecast execution without approval.**
- Worker updates relevant `budget_alert_states` and inserts `notifications(PENDING)` **atomically** for newly entered breach episodes; separate worker distributes push later.

### EVALUATION AND FORECAST (high-level report behavior)

For an **eligible scope with a positive limit**:

`spent = sum(eligible recorded transaction amounts within scope + evaluated period)`

`burn_rate = spent / elapsed_calendar_days_in_period`

`projected_final_spending = burn_rate * calendar_days_in_whole_period`

- Report's high-level minimum history: **three days of sufficient spending history** before forecasting. Critical OPEN issue: whether that means three *distinct spending dates*, three elapsed calendar days, or a different exact rule. Do not silently equate three transactions with three days.
- Forecast unavailable if insufficient qualifying history; **do not infer** that this resets an existing active breach episode. Recovery semantics for insufficient data remain open.
- Inclusive overrun threshold is `projected_final_spending >= limit` (100% or higher). Compare with exact/rational arithmetic before premature rounding; rounding and cutoff are open.
- `projected < limit`: scope evaluated safe. Transition `is_breached:true → false` records recovery, subject to finalized sparse-data rules.
- `projected >= limit` and previously safe: **new episode**. Increase `breach_episode`; set `is_breached=true`, `breached_since`; persist exactly **one** notification for that scope and episode as PENDING in the same DB transaction.
- `projected >= limit` and already breached: retain episode; **no duplicate notification every night**.
- Recovery followed by a later fresh crossing may start a new episode with a new notification.
- Tracking-only group budget (`total_limit=NULL`) has no threshold and cannot produce group-budget overrun forecasts.
- Cross-month trip forecasting, group recipient/member scope, insufficient-history handling, terminal/cancelled scopes, numeric rounding and forecast recalculation semantics **require further sign-off before worker implementation**.

### Example (illustrative only, not a finalized sufficiency rule)

If an eligible 30-day period has 100,000 VND spent by elapsed day 10: `burn_rate = 10,000 VND/day`, `projected = 300,000 VND`. A 250,000 VND limit is predicted to be exceeded, so **only after the approved sufficient-history/cutoff rules are met** can this scope enter a breach episode. There is **no immediate push** on saving the latest transaction.

## 7. Notifications and Web Push: separation of durable event vs delivery

- A new breach episode creates **one persisted notification row** by UNIQUE `(alert_state_id,breach_episode)`. That is not the same as guaranteeing exactly-once network delivery: provider acceptance/crashes may produce ambiguous effects.
- Notification state schema `PENDING`, `SENT`, `FAILED` only. For concurrent delivery use `processing_lease_until`/claim fencing rather than silently adding `PROCESSING` to notification statuses.
- Separate delivery worker fetches eligible PENDING notifications after the evaluation transaction commits, uses Web Push adapter (mock-first), records `attempt_count`, `next_attempt_at`, `sent_at`, provider metadata or safe `last_error`; at most **five total attempts**.
- Do not make network/provider calls inside a locked SQL transaction. Race-safe concurrent claims and crash recovery need tests.
- After successful provider delivery, delivery status becomes SENT; on exhausted attempts FAILED. **`read_at` is separate** and indicates the user's read state, not provider delivery.
- What counts as success if user has multiple subscriptions, endpoint invalidation, partial success, missing subscriptions, crash after provider acceptance, exponential-backoff timing, and exactly how `FAILED` relates to history visibility are **not finally approved**.
- If API is built, notification list/read operations must be authorized for the current user only. Legacy report example routes are `GET /api/v1/notifications` and `PATCH /api/v1/notifications/{id}/read`; verify/approve exact Branch B contract before claiming them implemented.
- `push_subscriptions.endpoint/p256dh/auth_key` are sensitive. Real registration, VAPID/provider keys, actual network push and any subscription API are a **separate integration approval**; do not invent secrets or assume live push from schema alone.

## 8. Transaction/AI/API conflict resolutions

- Agreed separation of operations:
  - `POST /api/v1/transactions` — **single confirmed expense**;
  - `POST /api/v1/transactions/batch` — **atomic confirmed batch**;
  - `POST /api/v1/transactions/parse` — **parse natural-language input into drafts only**, without saving transactions.
- Single and batch endpoints share the same TransactionService validation, authorization, category and trip-tag rules. No implementation of batch by looping HTTP calls to single endpoint.
- A single AI-confirmed draft may use single create; multiple AI-confirmed drafts use atomic batch. `input_source` records `MANUAL` versus `AI` in actual persisted transactions.
- Batch also atomically upserts affected evaluation jobs; a later invalid item or job failure rolls back **all items**. Exact batch request/response, empty batch, per-item errors, date-only parse resolution and wire numeric representation are still **OPEN**.
- Original Flutter model may use string/UUID IDs, a required `title`, optional `note`/`paymentMethod`, or client category visuals. Revised target DB has integer IDs and `note` but no dedicated transaction `title`/`payment_method` columns. Do not silently discard, concatenate or invent mapping; document the DTO/UI compatibility decision before implementation.
- No assumption that local Flutter in-memory mocks provide persistent offline sync. Backend database durability, Flutter local persistence and offline synchronization are independent features.
- Controller → responsible business Service → owned repositories → database. Service owns business validation/authorization/transactions; DTOs must not leak JPA entities; no ad-hoc service-to-service orchestration just to reuse a repository. Provider adapters behind explicit interfaces.

## 9. Conflicts already resolved (do not reopen based only on diagrams)

1. **Category NULL-owner uniqueness:** `UNIQUE NULLS NOT DISTINCT`, not naive composite UNIQUE.
2. **Currency and identity:** whole VND `BIGINT`; generated `INTEGER` PKs and composite join keys, not floats/UUID DB IDs.
3. **Time and audit:** UTC-normalized timestamp(6) with DB-authoritative audit triggers; Asia/Ho_Chi_Minh business calendar, not app-only updated_at/JVM-local dates.
4. **Transactions in trips:** optional explicit tagging; deletion unlinks, never deletes financial transactions through Trip.
5. **Tracking-only groups:** `NULL` group limit, not 0; no overrun alerts.
6. **Atomic trip:** Group Budget → Trip → OWNER in one transaction.
7. **Alert orchestration:** mutations atomically record durable jobs, evaluation activates nightly at 23:59, separate notification delivery; **no immediate forecast/push during writes**.
8. **One notification per breach episode:** DB uniqueness and state transition guard, not nightly spam.
9. **Separate parse/single/batch API:** parse returns drafts; batch all-or-none, including job upserts.
10. **Real utilization may exceed 100%**; UI-only progress clamping.
11. **User account deletion:** delete owner graph completely but preserve unrelated user records and global categories. Review all FKs before execution.
12. **No implicit expanded MVP:** member management, category group editing, S3 storage, reset password, live LLM/Web Push, offline sync require separate scope.

## 10. Open decisions; NEVER label these as approved or implemented

| Area | What still needs explicit design/contract approval |
| --- | --- |
| Jobs | Complete status set, atomic upsert SQL and races, `available_at`, `locked_until`, nightly-cycle identity, no-change activation, stale-worker fencing, claim/lease duration, retry cap, exhausted-job action, crash recovery. |
| Forecast | Minimum-history definition (distinct dates vs elapsed), exact cutoff, integer rounding/overflow, zero-day handling, sparse-history recovery, group-trip spanning months, group recipients. |
| Delivery | Claim/lease semantics, retry intervals/exponential backoff values, at most 5 total attempts, multiple subscription partial success, missing/expired subscriptions, crash-after-acceptance handling. |
| SQL alerts | Validity checks/job status enum, FK retention for notification references under account/transaction/category/trip deletion; alert scope/notification ownership consistency. |
| API & DTO | Transaction `title`/`note`/`paymentMethod` mapping; integer-to-client ID; VND wire bounds; date-only parse and timezone; batch DTO/errors/empty batch; Trip/Notification endpoint contracts. |
| Categories | Seed policy, allowed custom CRUD, inactive category use, default category changes, same-name case rules (NULLS NOT DISTINCT is approved but does not define every UI behavior). |
| External providers | Authentication/token policy as locally relevant; VAPID/subscription registration/security; live LLM/Web Push adapters; actual network access. |
| Client scope | Correct over-100% Flutter display logic and separately specified offline persistence/sync. |

Treat **proposed job states** such as `PROCESSING/DONE/FAILED`, row claim SQL, or a particular exponential backoff schedule as candidate designs, **not** finalized approved requirements. Preserve the user's already approved semantics without inventing missing details.

## 11. Suggested implementation ordering in Branch B (NOT Branch A milestones)

This is a dependency **recommendation**, not permission to implement:

1. Inspect Branch B source, `pom.xml`, schema/migrations, tests, mocks and report diagrams. Produce an evidence table: requirement vs actual local implementation vs missing vs conflict.
2. Agree on a Branch B-native backend plan: migrations, authentication/ownership, user/category/budget/transaction/trip and job table requirements. Do not assume any historical migration file or entity exists here.
3. Define target 13-table DDL in appropriate, verified migrations. For APIs that write transactions/budgets, **durable evaluation-job persistence/upsert must be ready before those write paths are considered complete**.
4. Implement single transaction and budget logic, including job-upsert rollback and old/new-month handling, under agreed contracts.
5. Implement atomic Trip creation and optional authorized transaction tagging, with explicit endpoint/DTO approval.
6. Implement notification-related persistence, then scheduler/forecast/episode logic only after job-lifecycle and sufficiency decisions are approved; mock delivery and authorized list/read API before live provider.
7. Add isolated SQL/JPA/service/API tests and status/evidence; independently verify behavior *in Branch B*. Never claim tests that were performed only on Branch A.

### Acceptance tests to plan

- Duplicate global default category with `user_id=NULL` rejected; different user-specific categories work; cross-user category references denied.
- Whole-VND BIGINT constraints, no floats, integer identities, three composite PKs, first-of-month budgets, timestamp(6) and DB-authoritative `created_at`/`updated_at` behavior.
- Trip invalid date/negative limit/insert failure rolls back all three rows; initial owner invariant; tracking-only trip; allowed/forbidden tagging and inclusive local dates; trip delete retains transaction with null tag.
- Transaction/budget/job-upsert atomic failure; duplicate `(user,month)` job coalescing; old/new month edit; concurrent versions/stale completion; no mutation-time notification.
- Nightly 23:59 activation including no-change day and same-night duplicate; 2/3-day history once formally defined; 99%/100%/125% thresholds; repeated breach/recovery/new episode; sparse-history behavior.
- Notification uniqueness, concurrent claims, ≤5 **total** attempts, failure transitions, `read_at` vs delivery, multi-subscription/crash behavior once approved; no provider call under DB lock.
- Account deletion removes user's owned graph and preserves unrelated users/default categories; no accidental deletion of financial transactions when deleting Trip.
- Verify backend output is not falsely clamped to 100% utilization.

## 12. What you should return before coding

1. Short corrected description of Trip, Category, Alert Job, Forecast and Notification architectures based on this briefing.
2. **Branch B-only** source inventory with real relative paths and observed code; say `NOT VERIFIED` if no source was inspected. Never import Branch A progress.
3. Table of target schema coverage by table (all 13), missing migrations, constraints, service logic and tests.
4. Precise list of reconciled historical conflicts vs remaining OPEN decisions; identify what truly blocks your proposed scope.
5. Scoped, small implementation proposal and explicit file/command authorization request for Branch B. Do not start writing/migrating/making provider calls merely because this briefing exists.

**Key principle:** *same business specification, independent implementations; shared decisions do not imply shared files, shared progress or shared verification.*

## Source/provenance notes

This handoff reconciles user decisions and historical project documents from 2026-11-06 through 2026-11-09: original `report&diagrams/report.pdf` and its SD5/SD6/AD2/AD3, revised 276-line `data-schema.txt`, `KNOWN-ISSUES.md` decision IDs BBD-001…029, user-approved Final Phase 1 Decision Update, and later approved PostgreSQL16/UTC/audit/email/deletion safeguards. These may exist **only in the Codex–Gemini record**, not Branch B's filesystem. This file supplies the portable facts so Branch B is not required to access those records. If a claim in this handoff conflicts with a newer explicit user instruction, ask to reconcile rather than treating this handoff as immutable.
