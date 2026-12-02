# Project context

Updated 2026-12-02 (Asia/Saigon). Current integrated candidate: [report](RELEASE_CANDIDATE_REPORT.md), Release workspace feat/release-engineering, merge `596a53b37d35239fab6c2064cca1c3d09566d097`. Product and Release checkpoints are committed locally; the validated candidate is accepted for source/documentation closure; deployment remains a separate decision. Budget&Buddy is a Spring Boot/PostgreSQL backend with an API-backed Flutter frontend in one repository, publication workspace branch `feat/release-engineering`. The root README is the current portable project entry point.

| Canonical location | Purpose / owner |
|---|---|
| `backend/` | Java backend, migrations, backend tests; unified full-stack Sonnet |
| `frontend/` | Active Flutter application and tests; unified full-stack Sonnet |
| `docs/` | Domain/API authority and current project context; unified Sonnet maintains canonical contracts, Astra owns cross-stack planning, Human Owner accepts delivery |
| `frontend/docs/` | Frontend design, original implementation/review reports and evidence |
| `scripts/compose-smoke/` | Owned isolated runtime tooling; unified full-stack Sonnet |

Start at [status](PROJECT_STATUS.md); use [the index](CONTEXT_INDEX.md) for task-specific reading. [Root AGENTS](../AGENTS.md) and scoped AGENTS govern implementation. **Agent roles (from 2026-12-02, MVP-FINAL-DELIVERY):** Sonnet = unified full-stack implementation; Astra = architecture and cross-stack planning; Sol = authorized release integration and project closure; Human Owner = business decisions and final acceptance. Sonnet A / Sonnet B are retired names that remain only in historical reports. Ownership does not authorize commit, push or deployment.

## Product baseline and final scope

Personal expenses, wallets/transfers, budgets, Events, splits, debts, payment receipts and reviewed AI proposals already have implementations. The imported frontend's P3-INT-01 report records scoped local browser integration, with real AI/push, production deployment and several journeys unverified. It is historical evidence, not a new test result.

The [GroupBudget domain contract](group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md) records the approved final extension: standalone group finance; exactly one independent group per Event; selection of members from multiple accessible groups without synchronization or financial/role copying. `group_budget_id` is financial scope; `trip_id` remains the compatibility mirror. Shared funds, group wallets, contributions, fund transfers and cross-Event finance are deferred.

The [final extension plan](MVP_FINAL_EXTENSION_PLAN.md) has two work packages, now internal phases of one unified assignment: backend completion, then frontend completion/UI/performance/live integration. **Approved Human-Owner decisions (2026-12-02):** D1-A â€” Personal Budget keeps gross recorded expense accounting (a group expense paid by A counts fully for A; allocated-share accounting is not implemented; repayments are neither income nor expense); D2-A â€” Wallet Movement History is entirely deferred to Future Development (no `wallet_movements` table, recorder, cash-flow or balance reconstruction). Personal Finance shows gross recorded expenses, outstanding receivables/payables, counterparties and confirmed repayments received/sent only.

## Context and evidence precedence

Current user scope and approved product decisions govern. Canonical contracts describe intended behavior; current source describes implementation. Report any mismatch. Current status points to accepted milestones without overriding the scope of their original reviews. Historical source hashes, ports, branches and old paths stay in their original reports.

`frontend/docs/backend-reference/` is copied historical backend material. `frontend/plans/`, earlier root handoffs, `report&diagrams/` and earlier frontend handoffs are reference material. `frontend-v2/` and `budget_buddy_flutter_ui.zip` are retired local artifacts, not active source. `.agentsroom/`, `.claude/`, `.vscode/` are local tool state/settings; preserve them.

## Working directories

Maven: `backend/`. Flutter: `frontend/`. Compose descriptors and runtime scripts: repository root. Backend requires explicit database/environment configuration; release requires the effective `postgres,release` policy and a real HTTPS deployment. See [migration report](MONOREPO_MIGRATION_REPORT.md) for checked paths and [runtime guidance](group-budget/FRONTEND-INTEGRATION-RUNTIME.md) for ownership, not a claim that an old runtime is available.

The earlier monorepo consolidation was limited to documentation/relocation. The current FINAL-INTEGRATION-RELEASE-CANDIDATE assignment authorizes local integration, bounded owned runtime validation, permanent tests and candidate checkpoints. It authorizes no public deployment, push or paid provisioning. V20, native secure token storage and the final clean demo are current; earlier reports retain their source identities.
