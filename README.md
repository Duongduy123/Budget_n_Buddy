# Budget&Buddy

Budget&Buddy combines personal expense tracking with shared Event and standalone GroupBudget finance. This monorepo contains a real API-backed Flutter application and a Spring Boot/PostgreSQL backend.

## Implemented features

- Exact whole-VND expenses, categories, multiple wallets, transfers and monthly/category budgets.
- Events with exactly one independent GroupBudget; standalone groups, roles, membership import, equal/manual splits, debts and idempotent partial/full repayments with receipts.
- Archive and historical financial access; Personal Finance gross expenses, outstanding obligations and confirmed repayments. Repayments are neither ordinary income nor expenses (D1-A).
- Persisted notifications and lease-fenced workers, simulated provider modes, reviewed AI proposals, first-load skeletons and avatar upload through server-side Cloudinary configuration.
- Cookie/CSRF Web sessions without persisted tokens; native secure token storage; deterministic canonical OpenAPI exports.

## Architecture and stack

Flutter Web/mobile clients call the REST API. Spring Boot applies authentication, financial transactions and worker lease fencing to PostgreSQL, with Flyway V1?V20 as schema authority. Production templates serve Web assets and proxy /api under one HTTPS origin; PostgreSQL and backend remain private. Cloudinary, FCM and Gemini are optional configured providers, not ordinary test prerequisites.

Java 17, Spring Boot 3.3.5, Maven wrapper 3.9.6, PostgreSQL 16, Flutter 3.47.6 / Dart 3.13.5, Nginx, Docker Compose and GitHub Actions. Native secure storage uses flutter_secure_storage; real device behavior remains unverified.

| Location | Purpose |
|---|---|
| [backend](backend/) | Application, migrations, maintained Java tests and Maven wrapper |
| [frontend](frontend/) | Only active Flutter application, platform configuration and tests |
| [docs](docs/CONTEXT_INDEX.md) | Canonical contracts, current context, reports and guides |
| [scripts](scripts/) | Owned disposable runtimes, test runners, demo setup and release guards |
| [deploy](deploy/) | Safe deployment templates; no real secrets |
| [.github/workflows](.github/workflows/) | CI and manually authorized image delivery |

## Quick start with Docker

Prerequisites: Git, Docker Engine/Desktop and Compose supporting !reset/!override, Python 3, and Bash (Git Bash on Windows). Choose a **new** unique demo ID and an unused frontend port; do not reuse any runtime named in historical reports.

```sh
BBIT_STANDALONE_FINANCE=true BBIT_ALLOWED_ORIGINS=http://127.0.0.1:5561 bash scripts/compose-smoke/runtime.sh up demo-my-unique-run
python scripts/demo/seed_demo.py --environment demo --run-id demo-my-unique-run
python scripts/demo/frontend_runtime.py up demo-my-unique-run --frontend-port 5561
```

Open http://127.0.0.1:5561. The frontend uses its same-origin /api proxy. The seeder requires an empty, explicitly owned disposable database and creates eight fictional accounts through real APIs. See [demo accounts](docs/demo/DEMO_ACCOUNTS.md) for credentials, expected data and walkthroughs. These loopback endpoints are local assignments, not permanent hosted services.

For local application development, install Java 17 and the pinned Flutter SDK; configure a dedicated PostgreSQL database and safe environment values using [backend instructions](backend/README.md) and backend/.env.example. Run Maven from backend/ and Flutter from frontend/. Never point destructive tests at a developer/production database. To connect Flutter to a newly printed backend URL:

```sh
cd frontend
flutter pub get --enforce-lockfile
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:<assigned-port>/api
```

Keep browser/API hostname consistent. Provider modes must be explicit; use simulation for offline development. Do not use development Compose credentials or demo data for production.

## Tests and API documentation

```sh
python scripts/release/backend_tests.py --suite all
# From frontend/:
flutter analyze
flutter test --no-pub
# From repository root:
npm ci --prefix scripts/browser
python docs/api/check_openapi.py docs/api/openapi.json
```

The backend runner owns fresh disposable PostgreSQL resources and retains reports. Full commands, browser cases and evidence boundaries: [test execution](docs/testing/TEST_EXECUTION_GUIDE.md) and [case catalog](docs/testing/TEST_CASE_CATALOG.md).

On an assigned development backend origin, OpenAPI is /v3/api-docs (JSON), /v3/api-docs.yaml and /swagger-ui.html; use Bearer authorization for Swagger operations. Release disables backend documentation endpoints. Canonical artifacts and checker are in [docs/api](docs/api/). Raw YAML key ordering can vary; canonical JSON and structural exports are stable.

## Validation, CI/CD and mobile status

The validated integrated candidate is 4cc20c13496bbb01f5f48e5dd3e7bfd8303a6e9e. Backend: 493 passed / five opt-in skips; Flutter: 786 passed / four skips; API/security/notification checks: 63/53/61 all pass. Focused avatar, migration, browser and local verified-TLS checks passed. These are retained local results, not GitHub Actions results. See [candidate report](docs/RELEASE_CANDIDATE_REPORT.md) and [closure report](docs/PROJECT_CLOSURE_REPORT.md).

CI runs maintained backend/frontend tests, isolated API and browser checks and compiled-Web subsets. Image delivery is manual and environment-protected; source publication does not authorize registry publishing or server deployment. See [CI/CD guide](docs/deployment/CI_CD_GUIDE.md).

Android validation is blocked locally by the missing SDK; iOS requires macOS/Xcode. Real Keystore/Keychain/device checks, real Cloudinary/FCM/AI and public production deployment are not verified. Distributable Android builds require an explicit public HTTPS API and private release signing through scripts/release/android_release.py; CI debug APKs are non-distributable. The full Chrome financial suite remains unverified after a bounded DDC-loading timeout, distinct from the 17 numeric diagnostic and verified 24/17 compiled-Web subsets.

## Documentation and report preparation

Start with [project context](docs/PROJECT_CONTEXT.md), [current status](docs/PROJECT_STATUS.md), [context index](docs/CONTEXT_INDEX.md), and [19 report-reference chapters](docs/report-reference/README.md). Canonical API and domain contracts are linked there. The report chapters cover requirements/scope, architecture, backend/frontend state, V20 ERD/relationships, business rules, API/security, finance, workers/providers, UI/performance, mobile, testing and deployment in reading order.

[Deployment guide](docs/deployment/DEPLOYMENT_GUIDE.md) covers DNS/TLS, private networking, secrets, backups, representative migration rehearsal and rollback. Older diagrams, frontend/backend-reference snapshots and milestone reports retain historical identities; they are not competing current contracts. frontend-v2/ and the old UI ZIP are retired artifacts.

## Configuration, security and Future Development

Never commit .env files, service accounts, provider keys, cookies/tokens or signing material. Safe templates contain placeholders only. Cloudinary variables stay server-side; real FCM credentials fail closed when missing/invalid. Ordinary CI/demo uses simulated external providers. Preserve exact integer money/IDs, idempotency, authorization and worker lease fencing.

Wallet Movement History and historical cash-flow analysis are deferred (D2-A), along with shared GroupFund, group wallets/contributions, fund allocation/transfers across Events, advanced forecasting, allocated-share Personal Budget accounting and the remaining [approved Future Development](docs/report-reference/19-future-development.md). They are not implemented or redesigned by this closure.
