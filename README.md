# Budget&Buddy

Monorepo for the Spring Boot/PostgreSQL backend and API-backed Flutter application.

| Directory | Purpose |
|---|---|
| [backend/](backend/) | Java 17 / Spring Boot 3.3.5 backend, Flyway migrations and tests |
| [frontend/](frontend/) | Only active Flutter frontend |
| [docs/](docs/CONTEXT_INDEX.md) | Canonical domain/API contracts, context and status |
| [frontend/docs/](frontend/docs/) | Frontend design, original reports and integration evidence |

Start with [project context](docs/PROJECT_CONTEXT.md), [current status](docs/PROJECT_STATUS.md), and [agent guidance](AGENTS.md). The [final extension plan](docs/MVP_FINAL_EXTENSION_PLAN.md) contains the two remaining implementation packages. [Migration verification](docs/MONOREPO_MIGRATION_REPORT.md) records source identities and preserved local files.

Run Maven from `backend/`; run Flutter from `frontend/`. Follow the respective README and use explicit environment configuration. Integration runtime lifecycle belongs to the backend owner; dated ports in reports are historical, not an active assignment.

`frontend-v2/` and `budget_buddy_flutter_ui.zip` are retired local artifacts. Earlier prototype instructions and original review reports remain available in Git history and the context index. Do not build a legacy frontend or infer current readiness from old test totals.
