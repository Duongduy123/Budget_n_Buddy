# 04 — Backend module architecture

Complements [BACKEND_ARCHITECTURE_OVERVIEW.md](BACKEND_ARCHITECTURE_OVERVIEW.md) (accepted through GB-05A; its "V1–V18" and "pending GB-06" wording predates the MVP-final delivery: the schema now ends at **V19** and standalone groups are implemented, see [06](06-database-schema-and-erd.md)). Source: `backend/src/main/java/com/budgetbuddy`.

## 1. Layering

```mermaid
flowchart TB
  subgraph Web
    CTRL[Controllers + DTOs<br/>request validation, ExactNumbers/WholeVnd]
    ADV[Exception advice<br/>GlobalExceptionHandler, GroupBudgetExceptionHandler]
  end
  subgraph Domain
    SVC[Services<br/>TransactionService, GroupBudgetService, MemberPaymentService,<br/>DebtOffsetService, TripService, BudgetService, WalletService,<br/>FinanceStatisticsService, AiBuddyService]
    GUARD[FinancialMutationGuard<br/>fixed lock order]
    NORM[TransactionScopeNormalizer<br/>GroupFinancialCapability]
  end
  subgraph Data
    JPA[Spring Data repositories + entities]
    JDBC[JdbcTemplate<br/>canonical debt/summary SQL, views]
  end
  subgraph Async
    JOBS[(alert_evaluation_jobs<br/>group_alert_evaluation_jobs)]
    NOTIF[(notifications)]
    WRK[Alert workers, push worker]
  end
  CTRL --> SVC --> GUARD
  SVC --> NORM
  SVC --> JPA
  SVC --> JDBC
  SVC --> JOBS
  SVC --> NOTIF
  WRK --> JOBS
  WRK --> NOTIF
  CTRL --> ADV
```

## 2. Controllers and their roots (all under `/api`)

| Controller | Root | Notes |
|---|---|---|
| `AuthController` | `/auth` | csrf, login, register, logout, `me`, profile/password update, closure eligibility/closure |
| `TransactionController`, `ExpenseParserController` | `/transactions`, `/expenses` | single expense writer; summary and analytics; text/image parse |
| `BudgetController`, `CategoryController`, `TemplateController` | `/budgets`, `/categories`, `/templates` | personal monthly budgets with category limits; categories; activity templates |
| `WalletController`, `MemberPaymentController` | `/wallets`, `/wallet-transfers`, `/debts/{id}/payments`… | wallets, own-wallet transfer, member payments, receiving-wallet routing |
| `TripController` | `/trips`, `/events` (aliases) | Events: members, budget, category limits, settle, split reads, ledger |
| `GroupBudgetController`, `GroupFinancialController` | `/group-budgets`, `/group-budgets/{group}` | standalone and Event-linked groups: metadata, members, limits, summary, debts, offset proposals |
| `DebtController`, `DebtOffsetController` | `/debts/mine`, `/events/{id}/debts`, offsets | debt reads, offset proposals |
| `FinanceStatisticsController` | `/finance/statistics` | personal statistics (D1-A) |
| `NotificationController`, `PushSubscriptionController` | `/notifications`, `/push-subscriptions` | inbox, read state, device subscriptions |
| `AiBuddyController` | `/ai/buddy` | chat, recommend-activities, execute-action, daily plans |
| `HealthController` | `/health` | liveness |

The authoritative endpoint inventory is the generated OpenAPI document (99 paths, 144 operations; `docs/api/openapi.json`, see [09](09-api-design-and-openapi.md)). The avatar endpoints `POST`/`DELETE /api/auth/me/avatar` are served by `auth/avatar/AvatarController`.

## 3. Service responsibilities

| Module | Key classes | Rule enforced |
|---|---|---|
| Transactions | `TransactionService`, `TransactionScopeNormalizer` | the only writer of expenses; derives `group_budget_id` and the Trip mirror; debits the payer wallet; enqueues personal and group alert jobs in the same transaction |
| Groups | `GroupBudgetService`, `GroupFinancialLifecycle`, `GroupFinancialReadService` | one OWNER, membership lifecycle, limits, archive blocked by outstanding obligations, member-gated reads |
| Allocation | `EventExpenseAllocationService` | equal/manual splits, retire (not delete) superseded splits, immutable provenance |
| Settlement | `DebtQueryService`, `MemberPaymentService`, `DebtOffsetService`, `FinancialMutationGuard` | canonical debt view, at most three installments, idempotent payment with request-key fingerprint, offsets with consent |
| Statistics | `FinanceStatisticsService` | one REPEATABLE_READ read-only snapshot; reuses the personal expense query |
| Alerts | `AlertEvaluationService`, `GroupAlertEvaluationService`, `*JobEnqueueService`, `*LeaseService`, `*WorkerScheduler` | threshold/forecast evaluation; coalescing jobs; lease-fenced commits |
| Notifications / push | `NotificationService`, `PushDeliveryWorkerService`, `FcmPushSender`, `SimulatedPushSender` | durable inbox first, delivery asynchronous; retry vs prune decoupled |
| AI | `AiBuddyService`, `AgentToolExecutor`, `DailyPlanService`, `FinancialRagService` | tools read data or return a `proposedAction`; persistence only via confirmed `execute-action` ([13](13-ai-integration.md)) |

## 4. Cross-cutting mechanisms

- **Exact money:** `common/validation/ExactNumbers`, `payment/WholeVndDeserializer`, `config/StrictIntegerConfig` reject fractions/overflow with 400.
- **Authentication:** `common/security/RequestAuthenticationFilter` resolves session or Bearer before CSRF; `AuthenticatedUserResolver` supplies the actor ([10](10-authentication-authorization-csrf.md)).
- **Configuration:** `.env` through `DotenvEnvironmentPostProcessor`; `ReleaseConfigurationGuard` for the release profile; worker/push properties under `budgetbuddy.*`.
- **Schema authority:** Flyway only (`ddl-auto=none` in the `postgres` profile). V1 is frozen; V20 (`users.avatar_public_id`, Cloudinary avatars) is the latest at the time of writing, see [14](14-cloudinary-avatar-storage.md). Avatar code lives in `auth/avatar/` (`AvatarController`, `AvatarService`, `AvatarImageValidator`, `AvatarStorage` with `CloudinaryAvatarStorage` / `UnconfiguredAvatarStorage`).

## 5. Status

| Item | Status |
|---|---|
| Financial core, lock order, idempotency, lease-fenced workers | Implemented & verified (milestone evidence + MVP live journeys) |
| Statistics endpoint, V19 category repair, Vietnamese payment/offset text | Implemented & verified (automated + live) |
| Push real transport, Gemini real mode | Not verified with real credentials |
| Scale/lock cost (GB-05C), restored-data rehearsal (GB-05B) | Known limitation (not done) |

## 6. Doc-vs-source note

`BACKEND_ARCHITECTURE_OVERVIEW.md` lists the data-model essentials without wallets/avatar/V19/V20; use [06](06-database-schema-and-erd.md) for the current schema.
