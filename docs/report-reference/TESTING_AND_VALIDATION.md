# Testing and validation

Accepted through GB-05A. Sections 1–4 describe what exists and was executed; section 5 is the **approved future policy, not implemented**.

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
- No browser/push-delivery or HTTP end-to-end alert test; security/CSRF not accepted (GB-05S).
- Constructor-test caveat (D7): the revised `AlertEvaluationJobEnqueueIntegrationTest` assertion proves the six-argument `TransactionService` overload rejects a null enqueue service; Spring's eight-argument `@Autowired` constructor does not apply that check. Follow-up: rename the test to its real contract and add a production-wiring (missing bean) test if production fail-fast is claimed.
- The hardcoded Flyway expectation (18) must be updated with each migration.

## 5. Approved future testing policy (not implemented)

| Layer | Scope | Status |
|---|---|---|
| 1 | Existing unit and isolated PostgreSQL integration tests (above) | Implemented |
| 2 | **Application-level Docker Compose integration tests:** run the real application image built from [backend/Dockerfile](../../backend/Dockerfile) and a Compose configuration derived from [docker-compose.yml](../../docker-compose.yml) against PostgreSQL, exercising Flyway startup, real HTTP, workers and configuration | Planned |
| 3 | **Frontend/backend end-to-end tests** through the Flutter client against the Compose stack | Planned |

Rules for layers 2–3: use the real Dockerfile and Compose definitions for runtime integration (not a parallel test-only image); use **disposable databases, networks and volumes** with distinct project names and no host port bindings to development or production data; no real credentials or external services (simulated AI/push); the existing compose file publishes fixed host ports and a named `postgres_data` volume, so a separate test override is required rather than reusing it as is. Pending work belongs to a separately authorized task; nothing in this checkpoint implements it.

## 6. Pending milestones that affect validation

GB-05S (release-security tests: CSRF negative tests via real filters, cookie/CORS/docs/schema effective configuration), GB-05B (migration/restore rehearsal, mirror consistency query, `pg_depend` inspection), GB-05C (EXPLAIN and lock-cost measurement), GB-06 (frontend integration).
