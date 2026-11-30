# Testing and validation

Accepted through GB-05S.1 (independent PASS, 2026-12-01); GB-05B, GB-05C, GB-06 and Layer 3 are pending. Sections 1–4 describe what exists and was executed; section 5 records the three-layer policy and the implementation status of each layer.

## 1. Current test architecture (layer 1)

- **Unit tests:** constructors, policies, parsers, forecast math (for example `RequiredSafetyDependenciesTest`, `ThresholdAlertEvaluationPolicyTest`).
- **Isolated PostgreSQL integration tests** are the acceptance basis for financial behavior: Spring Boot tests (`@SpringBootTest`, `@ActiveProfiles("postgres")`) run against a disposable database whose URL comes from `BB_TEST_DB_URL` (credentials `bb_test`); migration tests build throw-away Flyway schemas at V17 and upgrade to V18; real security filters via MockMvc for HTTP matrices; concurrency tests use PostgreSQL lock waits (`pg_stat_activity`, `pg_blocking_pids`) rather than sleeps alone.
- **Legacy hand-wired Hibernate harnesses** (`GroupBudgetAlertIntegrationTest`, personal alert suites) use a fixed local database `budgetbuddy_testdb`; they are run only against a disposable container (a safety guard asserts the database name).
- Mocks are not accepted as evidence for financial invariants ([TD §9](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md)).
- AI and push run in `simulated` mode; schedulers disabled unless the test drives a worker explicitly.

## 2. Execution environment used for acceptance

Docker image `bb-gb01-maven-cache-v2` (Java 17, Maven 3.9.6, offline), source copied from a read-only bind mount, disposable PostgreSQL 16 container with no published ports, containers sharing only that database's network namespace. Host Maven is not required. Development and production databases are never used.

## 3. Evidence by milestone

| Milestone | Totals | Location |
|---|---|---|
| GB-03/03.1 | 77/77 | [evidence/GB-03](../group-budget/evidence/GB-03/README.md) |
| GB-04 | 86/86 (+ legacy group alert 17/17) | [evidence/GB-04](../group-budget/evidence/GB-04/README.md) |
| GB-05A | 151/151, 273-file manifest, zero mismatches | [evidence/GB-05A-review](../group-budget/evidence/GB-05A-review/verification.json) |

Compact evidence holds a source manifest, compacted surefire XML and metadata; raw logs/tested copies are under `backend/target/` (local, ignored). Each acceptance compares the tested source byte-for-byte with the committed/working source.

## 4. Known limits of current validation

- No exhaustive concurrency proof; schedules tested are specific ones.
- No measured query or lock cost on production-sized data (GB-05C).
- No restored-production-data migration rehearsal (GB-05B); the V17 history fixture is an explicit faithful fixture, not an old-binary run.
- No browser or push-delivery verification. Security/CSRF tests and the Compose smoke are accepted (GB-05S.1); the original smoke process exit status and the deleted image binary could not be independently re-checked.
- Constructor-test caveat (D7) was corrected in GB-05S by renaming and re-describing the test (it proves only the six-argument `TransactionService` overload and `BudgetService`); a production-wiring missing-bean test is still not written and no production fail-fast claim is made for the eight-argument constructor.
- The hardcoded Flyway expectation (18) must be updated with each migration.

## 5. Three-layer testing policy and status

| Layer | Scope | Status |
|---|---|---|
| 1 | Existing unit and isolated PostgreSQL integration tests (above) | Implemented |
| 2 | **Application-level Docker Compose integration tests:** the real image built from [backend/Dockerfile](../../backend/Dockerfile) with a real PostgreSQL 16 service, isolated by [docker-compose.integration.yml](../../docker-compose.integration.yml); smoke driver [scripts/compose-smoke/](../../scripts/compose-smoke/run.sh) (build, Flyway V1–V18, CSRF matrix, wallets, personal and Event expenses, settlement, authorization, running-worker alert, restart persistence, standalone OFF, release profile) | **Implemented and independently accepted (GB-05S/05S.1): fresh run main 31, restart 6, release 7, fail-closed and cleanup PASS; runner failure-injection 88/88** — [report §4–5](../group-budget/GB-05S-IMPLEMENTATION-REPORT.md) |
| 3 | **Frontend/backend end-to-end tests** through the Flutter client against the Compose stack | **Pending (not executed)** |

Rules for layers 2–3: use the real Dockerfile and Compose definitions (not a parallel test-only image); **disposable databases, networks and volumes** with no host binding to development or production data; no real credentials or external services (simulated AI/push). Because the base compose file publishes a fixed database port, uses a fixed `postgres_data` volume and loads `./backend/.env`, the integration override gives every run a unique project, container names, image tag, volume and network, publishes no database port and resets `env_file`; `run.sh` takes an exclusive host-side lock, refuses pre-existing resources of its project without deleting anything, asserts the isolation from the merged configuration, cleans only what it started, and attests restart/recreate (container id, start time, profile). A project name alone is not treated as isolation. Runner behavior is tested with a fake docker (`scripts/compose-smoke/testing/test-runner.sh`) plus one disposable real collision probe. Layer 2 does not replace layer 1 for destructive migration tests, deterministic concurrency schedules or focused regressions. Not covered by layer 2: browser CORS/cookie behavior, TLS/proxy, the Flutter client (layer 3).

## 6. Pending milestones that affect validation

GB-05S (candidate implemented, awaiting review; see its report), GB-05B (migration/restore rehearsal, mirror consistency query, `pg_depend` inspection), GB-05C (EXPLAIN and lock-cost measurement), GB-06 (frontend integration).

## 7. GB-05S evidence (historical; independent verdict PARTIAL, superseded by section 8)

| Item | Result | Location |
|---|---|---|
| Layer-1 security/regression run | 111/111, 276-file manifest, zero mismatches | [evidence/GB-05S](../group-budget/evidence/GB-05S/README.md) |
| Layer-2 Compose smoke | main 31/31, restart 6/6, release 7/7, fail-closed PASS | [compose-smoke-results.txt](../group-budget/evidence/GB-05S/compose-smoke-results.txt) |
| CSRF negative control | 3/3 security tests fail when CSRF is bypassed | `backend/target/gb05s-negative-control.log` (local) |

## 8. GB-05S.1 evidence (accepted)

| Item | Result | Location |
|---|---|---|
| Layer-1 affected security/configuration run | 28/28 (guard 4, real-startup 3, release profile 2, release security 3, M1 5, HTTP session 4, Milestone 7), 279-file manifest | [evidence/GB-05S1](../group-budget/evidence/GB-05S1/README.md) |
| Runner failure injection | 88/88 (competing lock, pre-existing active/stopped stack, config/build/port failure, restart/recreate failure and non-attestation, cleanup failure, inspection failure, psql failure) | `runner-failure-injection.txt` |
| Real collision probe | pre-existing stopped project with sentinel volume: refused (exit 5), sentinel intact | `collision-probe.txt` |
| Fresh Compose smoke | main 31/31, restart 6/6, release 7/7, fail-closed PASS, cleanup verified | `compose-smoke-results.txt`, `lifecycle.txt` |
