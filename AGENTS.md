# Budget&Buddy Branch B — Engineering & Architectural Guardrails

## Completed release-candidate assignment (2026-12-02)

Sol integrates the committed Product and Release checkpoints only in BudgetBuddy_Release (feat/release-engineering), owns maintained tests/infrastructure and current candidate documentation, and performs the authorized local candidate checkpoint. Sonnet remains owner of production application source/contracts. Preserve the original/Product worktrees, protected runtimes and both clean demos. Current schema is V20; see [candidate status](docs/PROJECT_STATUS.md). Public deployment and registry publication remain unauthorized; final closure separately authorizes normal source/tag publication.


## Monorepo entry point (2026-12-02)

- `backend/` is the Spring Boot backend; `frontend/` is the **only active Flutter frontend**. `frontend-v2/` and the root UI ZIP are retired local artifacts; do not edit, import, delete or build them as active source.
- Start with [project context](docs/PROJECT_CONTEXT.md) and [status](docs/PROJECT_STATUS.md), then use [the context index](docs/CONTEXT_INDEX.md) to load only the contracts and source needed for the task. Read the scoped `backend/AGENTS.md` or `frontend/AGENTS.md` before editing that area.
- Canonical domain/API contracts live in `docs/`. Frontend design and original frontend evidence live in `frontend/docs/`. `frontend/docs/backend-reference/` contains historical snapshots, not a second contract authority.
- Ownership (current, from MVP-FINAL-DELIVERY on 2026-12-02): **Sonnet** is the single unified full-stack implementation agent (backend, frontend, API contracts, migrations, focused tests, isolated live integration, final delivery); **Astra** owns architecture and cross-stack planning; **Sol** performs optional, explicitly bounded independent verification; the **Human Owner** makes business decisions and gives final acceptance. The former Sonnet A (frontend) / Sonnet B (backend) split is retired; those names remain only in historical reports. The backend and frontend work packages of the plan are internal phases of one assignment, not separate agent handoffs. This ownership map does not by itself authorize commit, push, deployment or public activation.
- The current final extension is recorded in [the domain contract](docs/group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md) and [the delivery plan](docs/MVP_FINAL_EXTENSION_PLAN.md). The MVP-FINAL-DELIVERY assignment (2026-12-02) authorizes unified full-stack implementation of that extension, an isolated owned integration runtime, and one consolidated validation campaign (see [final delivery report](docs/MVP_FINAL_DELIVERY_REPORT.md) once written). It does not authorize deletion of original repositories, push, deployment, public activation or an automatic commit. Wallet Movement History is Future Development and out of scope.
- Preserve dirty files and historical reports, source identities, evidence and recorded paths. Date current status separately; do not rewrite old PASS/NOT RUN results as current verification. No automatic commit, public activation or later-stage execution.
- Run Maven from `backend/`, Flutter from `frontend/`, and the repository-owned integration scripts from the monorepo root when their execution is authorized. Local `.agentsroom/`, `.claude/` and `.vscode/` state is not canonical product context.

The engineering guardrails below remain in force.

## 1. Concurrency & Background Worker Fencing
- **Atomic Lease Ownership:** Background workers (alert evaluation, push delivery) must never commit side effects (e.g. notifications, alert states) if their processing lease expired or was superseded.
- **Lease Coordination:** Fencing must be enforced atomically at the database level using optimistic lease checks (`WHERE processing_lease_until = :claimedLeaseUntil AND processing_lease_until >= clock_timestamp()`).

## 2. Push Notification Error Semantics
- **Decoupled Decision Model:** Delivery retryability for a notification must never automatically imply deleting a device subscription.
  - `UNREGISTERED` (HTTP 410): Prune dead subscription from `push_subscriptions`.
  - `INVALID_ARGUMENT` (HTTP 400), `SENDER_ID_MISMATCH` (HTTP 403), `THIRD_PARTY_AUTH_ERROR` (HTTP 401): Mark notification delivery FAILED (non-retryable), but **PRESERVE** the device subscription.
  - `UNAVAILABLE` (HTTP 503), `INTERNAL` (HTTP 500), `QUOTA_EXCEEDED` (HTTP 429): Retry with bounded exponential backoff; **PRESERVE** the device subscription.

## 3. Third-Party Credentials & Fail-Closed Policy
- **Credential Resolution:** Real transport modes (e.g. FCM) resolve credentials in order:
  1. Configured file path (`budgetbuddy.push.fcm-credentials-path`)
  2. Configured JSON / Base64 (`budgetbuddy.push.fcm-credentials-json`)
  3. Google Application Default Credentials (`GOOGLE_APPLICATION_CREDENTIALS`)
- **Fail-Closed:** In `transport-mode=real`, if credentials are missing or invalid, fail closed immediately with `IllegalStateException`. Never silently fall back to simulation.
- **Simulation Mode:** `transport-mode=simulated` must operate offline without requiring credentials or external network access.

## 4. Environment Configuration (.env) & Secrets Management
- **Single Canonical Hook:** Spring Boot loads `.env` via `DotenvEnvironmentPostProcessor` (registered in `org.springframework.boot.env.EnvironmentPostProcessor.imports` at order `ConfigDataEnvironmentPostProcessor.ORDER + 1`).
- **Property Precedence:**
  1. Command-line arguments
  2. JVM System Properties
  3. OS Environment Variables (`systemEnvironment`)
  4. Local `.env` properties (`dotenvProperties`)
  5. `application.properties` defaults
- **Git & Log Safety:**
  - `.env`, `.env.*`, and `*service-account*.json` must be excluded in `.gitignore`.
  - Always provide `.env.example` templates with safe placeholders.
  - Never log raw registration tokens, keys, or service account credentials. Use database IDs (`sub.getId()`) in log messages and `[REDACTED]` in entity `toString()`.

## 5. Database & Flyway Migrations
- **V1 Immutability:** `V1__initial_schema.sql` is the frozen schema baseline. Never modify V1.
- **V2+ In-Place Migrations:** Schema evolutions must use new Flyway migrations (`V2__...sql`) with clean in-place alterations, preserving sequences, foreign keys, and audit triggers.

## Final project closure authorization

The Human Owner authorizes documentation consolidation, a local documentation checkpoint, normal non-destructive GitHub source/tag publication and CI inspection for the accepted candidate. Preserve application/build/test inputs and other worktrees. No public deployment, paid provisioning, registry publication or real provider activation is authorized. Publication stops on actual credential/history hazards; no force push or branch-protection bypass.
