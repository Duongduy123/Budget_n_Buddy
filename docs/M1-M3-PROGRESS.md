# M1–M3 implementation and acceptance

Updated 2026-11-27. Implementation is in the existing feature branch and preserves the pre-existing dirty checkout. No commit or production database operation has been performed.

## Delivered changes

- M1 adds verified request identity, resource ownership, session CSRF, configured CORS, hashed expiring bearer sessions and logout revocation. Normal startup uses database reference categories and explicit demo profiles isolate personal fixtures. Flutter clears account state and discards obsolete asynchronous responses.
- M2 uses numeric budget year/month, validated category-limit replacement and clear semantics, transaction identity on edit, transaction and wallet row locks, VND compatibility and durable transfer retry keys. Personal category management and budget-limit editing use database IDs. Reports use half-open periods. Internal wallets expose no simulated synchronization success.
- M3 persists explicit equal/manual expense splits with deterministic integer remainders. Owner-confirmed settlements are idempotent and preserve paid/share totals, historical members and legacy unallocated amounts. Ownership transfer is atomic. Flutter reads event-wide transactions and authoritative member summaries.

## Forward migrations

- V8 adds persistent bearer credentials and system-category reference data.
- V9 adds internal transfer receipts and the `financial_data_review` view. The view flags uncertain historical months, expenses without wallets, unallocated event expenses and unverified provider links without rewriting those records.
- V1–V7 are preserved. Financial corrections use new migrations and service transactions.

## Verification environment

Acceptance uses a dedicated PostgreSQL 16 container named `bb-m123-acceptance`, bound to localhost port 55432 with synthetic test accounts. It does not use the development database. Full Spring contexts verify filters, JDBC sessions, Flyway and PostgreSQL locking. `MilestoneHttpAcceptanceTest` additionally uses real HTTP sockets.

The test database connection is configurable with `BB_TEST_DB_URL`, `BB_TEST_DB_USER` and `BB_TEST_DB_PASSWORD` where the acceptance classes declare those overrides. Existing legacy database tests hardcode a separate database on port 5432 and must be evaluated separately before running them against any database containing user data.

## Verification results

Final combined verification passed on the current implementation.

| Verification | Result | Evidence |
|---|---|---|
| Backend regression and acceptance | 94 discovered, 89 passed, 5 explicitly skipped, zero failures/errors | `backend/target/m123-final-verification.log` and Surefire XML |
| PostgreSQL / real HTTP subset | 20 passed across authentication, financial consistency, groups, HTTP, push lease rollback and server restart | The six `*Postgres*` / `*Acceptance*` Surefire reports |
| Flutter complete suite | 141 passed | `frontend/build/m123-final-tests.log` |
| Dart analyzer | No issues | `dart --suppress-analytics analyze lib test` |
| Flutter Web release build | Passed | `frontend/build/m123-final-web-build.log` |
| Executable backend JAR | Clean package passed; packaged server returned HTTP 200 from `/api/health` against PostgreSQL | `backend/target/m123-final-verification.log`, `backend/target/m123-jar-smoke.log` |

`RestartPersistencePostgresTest` starts a real server, commits a November 2026 budget with empty category limits and a wallet, closes the server, then starts a new server and verifies the same bearer, budget and balance over HTTP. `PushLeasePostgresTest` verifies subscription mutation rollback when an independent PostgreSQL transaction supersedes the delivery lease.

The five skipped checks require `BB_LIVE_FIREBASE_VERIFICATION=true` and actual configured Firebase credentials. They were previously unconditional environment checks. Offline Firebase configuration and error-mapping tests continue to execute. Actual Firebase delivery and manual browser/emulator interaction have not been verified in this acceptance run. Legacy integration suites hardcoding port 5432 were not run. Their scope is distinct from the dedicated PostgreSQL acceptance suites above.

Observed failures were preserved in earlier logs. They exposed stale pre-refactor class output, outdated CSRF mock contracts, cookie-session test assumptions, anonymous socket responses returning 403, and inherited DEBUG payload logging. Those findings were corrected and their corresponding checks rerun. During the resumed review, the earlier test container was absent. It was recreated with an empty database and migrations plus acceptance were rerun successfully. Earlier logs preceding the clean build were archived in the OS temporary directory `bb-m123-prior-verification`.

An executable-JAR smoke check exposed MockServer arriving through the Firebase Admin dependency and bundling an incompatible SLF4J implementation. The application now explicitly excludes that dependency. The complete backend regression/acceptance selection was rerun with `clean package`, then the packaged application was started against the dedicated database, checked over HTTP and stopped. The JAR is `backend/target/budgetbuddy-backend-1.0.0.jar`.

## Behavioral decisions

- New financial writes use whole VND. Existing foreign-currency records remain readable and are excluded from VND aggregates.
- Users record their own paid expenses. Selected participants must be valid members. Settlement records payment outside the application and does not transfer between personal wallets.
- Expenses with settled obligations cannot be edited or deleted. Legacy expenses without splits remain explicitly unallocated.
- Category deletion can be rejected when existing records reference it. Personal categories can be deactivated and reactivated while historical labels remain available.
- Account deletion returns a conflict while the account owns an event or participates in shared financial history that deletion would destroy. Unrelated accounts without those dependencies can be deleted. This protects settled group records and does not silently delete other participants' history.
- Flutter Web build artifacts were regenerated in the repository's existing `frontend/build/web` output. The dedicated test container is retained for further verification.
- The implementation retains the existing modular Spring/Flutter architecture. AI/RAG redesign, voice entry, external wallet providers and cloud infrastructure remain outside M1–M3.
