# 02 — Project directory structure

Monorepo on branch `integration/monorepo` (base HEAD `92b9a44`; MVP-final and hardening changes are uncommitted at the time of writing). Paths are repository-relative.

```text
Budget_n_Buddy/
├─ AGENTS.md                      engineering guardrails (worker fencing, push semantics, secrets, Flyway)
├─ README.md  docker-compose*.yml  scripts/compose-smoke/   isolated runtime + smoke tooling
├─ backend/                       Spring Boot service
│  ├─ pom.xml  Dockerfile  .env.example
│  └─ src/
│     ├─ main/java/com/budgetbuddy/{ai,alert,auth,budget,category,common,config,event,finance,
│     │                              notification,payment,push,template,transaction,wallet}
│     ├─ main/resources/{application*.properties, db/migration/V1..V20}
│     └─ test/                    backend tests (testing track)
├─ frontend/                      the ONLY active Flutter app
│  ├─ lib/{main.dart, app.dart, core/, data/, domain/, features/}
│  ├─ test/  integration_test/    frontend tests (testing track)
│  ├─ android/  ios/  web/  windows/(generated)
│  └─ docs/                       frontend design, reports, evidence (historical)
├─ docs/                          canonical contracts, status, plans
│  ├─ FRONTEND-BACKEND-CONTRACT.md  FRONTEND-FINANCIAL-ACTION-CONTRACT.md
│  ├─ group-budget/               domain contract, technical design, milestone reports, evidence
│  ├─ business-rules/  checkpoints/  evidence/
│  ├─ PROJECT_CONTEXT.md  PROJECT_STATUS.md  CONTEXT_INDEX.md
│  ├─ MVP_FINAL_DELIVERY_REPORT.md  HARDENING_SHARED_INTERFACE.md
│  └─ report-reference/           this folder: report-preparation entry point
├─ report&diagrams/               earlier academic diagrams (PNG) and report.pdf (historical)
├─ data-schema.txt                2026-11-06 DBML design model (historical, see 06)
├─ frontend-v2/, budget_buddy_flutter_ui.zip   retired local artifacts, do not use
└─ review-evidence/ and root *-report.md       historical review material
```

## Backend packages (`backend/src/main/java/com/budgetbuddy`)

| Package | Purpose (details in [04](04-backend-module-architecture.md)) |
|---|---|
| `auth`, `common/security` | users, sessions, Bearer tokens, request authentication filter |
| `budget`, `alert` | personal budgets; personal and group alert evaluation, jobs, leases, workers |
| `transaction`, `wallet` | expenses (single writer), scope normalization, wallets and transfers |
| `event`, `payment`, `finance` | Events/GroupBudgets, allocation, debts, payments, offsets, personal statistics |
| `notification`, `push` | durable notifications, push delivery (FCM/simulated) |
| `ai`, `category`, `template` | AI Buddy, categories, activity templates |
| `config` | security, CORS, Firebase, OpenAPI, dotenv, worker config |

## Frontend layout (`frontend/lib`)

`core/` (API client, design tokens/theme, shared widgets, utils such as exact JSON/VND parsing) · `domain/` (entities, abstract repos, use cases) · `data/` (`Api*` repository implementations, local stores) · `features/<area>/presentation/{controllers,pages,widgets}` (auth, budgets, dashboard, finance, groups, notifications, payments, transactions, trips/Events, wallets, ai_buddy, templates). See [05](05-frontend-architecture-and-state.md).

## Where truth lives

Code in `backend/src` and `frontend/lib`; schema in `db/migration`; contracts in `docs/*.md`; historical reports in `docs/group-budget/` and `frontend/docs/` (never rewritten).
