# GB-05S — Release security and application Compose integration

> **Superseded in part (GB-05S.1):** the independent review found R1 (unsafe fixed-project cleanup), R2 (release guard too permissive), R3 (unchecked lifecycle commands) and F1 (CSRF rotation overstated). This report is kept as the historical record; §4 commands, the §8 "stale token returns 403 / new session" wording and the concurrent-run statement are corrected in [GB-05S-REMEDIATION-REPORT.md](GB-05S-REMEDIATION-REPORT.md) and the FE/BE contract.

Prepared 2026-12-01, Asia/Saigon. **Candidate verdict: PASS** for the scoped GB-05S work (CSRF restored, release profile, Layer-2 Compose smoke). This is **not** a production-release approval: browser behavior, real TLS/proxy deployment, GB-05B/C and GB-06 remain open. Not committed or pushed; public standalone finance OFF.

## 1. Baseline and changed scope

- Branch `feat/ai-interface`, HEAD `3d7915e` (parent `a68a63b`); V1–V18 unchanged; standalone capability default OFF (confirmed at runtime: 409 `GROUP_FINANCE_NOT_ENABLED`).
- **Tested vs accepted SecurityConfig.** The accepted checkpoint contains the CSRF-enabled `SecurityConfig` (token repository + matcher exempting only requests marked bearer-authenticated by `RequestAuthenticationFilter`). The earlier GB-04/GB-05A evidence ran against a working tree whose `SecurityConfig` had `csrf.disable()` (SHA256 `9d8d49ed…b177`); that edit was never committed. It is preserved as a recoverable patch: `docs/group-budget/evidence/GB-05S/securityconfig-working-tree-csrf-disabled.patch` (SHA256 `5d8b66cb…ca0b`, copy also in `backend/target/`). The working file was then replaced with the committed version (`git show HEAD:…`) and hardened below. The old matcher `request -> false` was not reused.

| File | Change |
|---|---|
| `config/SecurityConfig.java` | Committed CSRF behavior kept. New: `X-Frame-Options: DENY` (`frameOptions.deny()` instead of disable); `/h2-console/**` permit entry removed (console already disabled); API docs/Swagger permit entries only when `budgetbuddy.security.docs-public` is true (default true, so development unchanged); `requireReleaseSafeConfiguration()` fails startup under profile `release` if cookie not Secure, docs public, origins empty/`*`/localhost, `ddl-auto` not `none` or Flyway disabled. |
| `resources/application-release.properties` (new) | `ddl-auto=none`, Flyway on, H2 console off, Secure cookie, docs private and springdoc/Swagger disabled, try-it-out off, `allowed-origins=${BUDGETBUDDY_ALLOWED_ORIGINS}` (no default: startup fails if unset). |
| `docker-compose.integration.yml`, `scripts/compose-smoke/{run.sh,smoke.py}`, `backend/.dockerignore` | Layer-2 integration (section 4). `.dockerignore` keeps `backend/.env` and `target/` out of the build context (previously sent to the daemon, although the Dockerfile never copied them). |
| Tests | New `ReleaseSecurityPostgresTest` (3), `ReleaseProfileSecurityPostgresTest` (3); `AlertEvaluationJobEnqueueIntegrationTest` test 18 renamed and re-described (section 6). |

No migration, frontend, financial-service or `trip_id` change.

## 2. Security behavior and rationale

CSRF remains the accepted double mechanism: cookie-authenticated unsafe requests need `X-XSRF-TOKEN` from `/api/auth/csrf`; a request authenticated by a **validated** bearer token is exempt (`BEARER_AUTHENTICATED` is set only after `AuthService.getUserIdByToken` succeeds). Rationale: bearer tokens are not sent automatically by browsers, so CSRF does not apply; invalid or non-bearer `Authorization` headers authenticate nobody and never set the exemption flag.

Verified through the real filter chain (MockMvc, PostgreSQL) and again over HTTP against the container:

| Case | Expected | Result |
|---|---|---|
| Cookie POST without token / wrong token | 403, no expense, wallet unchanged | PASS (tests + smoke 3d/3e/3g) |
| Cookie POST with valid token | 201, wallet debited | PASS |
| Valid bearer, no cookie/token | 201 | PASS (smoke 5a) |
| Cookie + `Bearer garbage`, `Basic …`, empty bearer, wrong-case scheme | 401/403, no effect | PASS |
| Arbitrary bearer on public `POST /login` | 403 | PASS |
| Register/login without token | 403 | PASS; with token OK |
| Register → login → logout, `/api/auth/csrf` | usable | PASS |
| Negative control: matcher forced to "never require CSRF" | tests must fail | **3/3 fail** (`gb05s-negative-control.log`) |

Release configuration (HTTP-level, container run with `postgres,release`): session cookie has `Secure; HttpOnly; SameSite=Lax`; `X-Frame-Options: DENY`; `/swagger-ui.html`, `/v3/api-docs`, `/h2-console` return 401/404; CORS allows only the explicit origin with credentials (localhost and arbitrary origins get 403); `ddl-auto=none`, Flyway the only schema authority (18 migrations); startup with a localhost origin **fails closed** with "Release profile is not release-safe" (observed in the container log).

## 3. Effective runtime configuration (secrets redacted)

Merged Compose configuration was inspected before startup (`docker compose … config`): project `bb-integration`; services `bbit-postgres` (postgres:16-alpine) and `bbit-backend` (image built from `backend/Dockerfile`); network `bb-integration_default`; volume `bb-integration_bbit_pgdata`; **no postgres published port**; backend published only on `127.0.0.1:18081`; base `env_file: ./backend/.env` removed via `!reset`; development volume `postgres_data` not referenced; DB `bbit`/`bbit` with a disposable test-only password (`[redacted]` in logs); `BUDGETBUDDY_AI_MODE=simulated`, push simulated; Spring profile `postgres` (and `postgres,release` for the release phase); Flyway enabled, `ddl-auto=none`. `run.sh` re-checks isolation (isolated volume present, no development volume, no `env_file`, no postgres `published`) before starting. A different project name alone was **not** relied on: container names, volume, network, port and credentials are also overridden.

## 4. Layer-2 Compose integration

Image identity: `bb-integration-backend:latest` = `sha256:5e50a91aadf78972ebe158dd8039a596e73b336c373074c1cf3b23921525cba0`, built by the real `backend/Dockerfile` (multi-stage Maven 3.9.6/Temurin 17 build, JRE 17 alpine runtime) from this working tree (276 source files, manifest SHA256 `ef045461…fd72`).

Commands (repository root):

```bash
bash scripts/compose-smoke/run.sh                 # build, start, smoke, restart, release phase, teardown (down -v)
# equivalent manual start:
docker compose -f docker-compose.yml -f docker-compose.integration.yml -p bb-integration up -d --build
python scripts/compose-smoke/smoke.py http://127.0.0.1:18081 main      # then: restart | release
docker compose -f docker-compose.yml -f docker-compose.integration.yml -p bb-integration down -v
```

Prerequisites: Docker Compose v2.24+ (`!reset`/`!override`), Python 3, free loopback port 18081 (`BBIT_BACKEND_PORT`). The existing development stack was not stopped or touched (its volume `budget_n_buddy_postgres_data` is unchanged; no dev containers were running).

## 5. Smoke results (real HTTP; DB effects read with `psql` in the container)

Actual run: exit 0. Full PASS/FAIL list: `docs/group-budget/evidence/GB-05S/compose-smoke-results.txt`.

| Phase | Result | Covered |
|---|---|---|
| main | **31/31** | health; Flyway 18/18 on startup; CSRF matrix (3a–3g); categories; wallets create/read; personal expense and DB balance 470000; Event with linked GroupBudget and member add (DB: 2 active members, one OWNER); Event equal-split expense; debtor sees 10000; payment accepted; same key replays same receipt; DB balances 490000/460000 and one receipt; outsider denied (403/404), group summary 403/404/200 matrix; Event alert produced by the **running worker** (API + DB: one `GROUP_OVERRUN` per active member); standalone group metadata creatable while a standalone expense returns 409 `GROUP_FINANCE_NOT_ENABLED` with no DB row |
| restart (backend restarted, database volume kept) | **6/6** | health, Flyway unchanged, wallets/transactions/notifications/receipts unchanged, login, group summary readable, old bearer token valid or cleanly 401 |
| release (backend recreated, same database) | **7/7** | profile starts healthy; cookie attributes; frame protection; docs/H2 not public; trusted-origin CORS; untrusted origin rejected; Flyway sole authority |
| release fail-closed | PASS | startup refused with local origin |

Layer-1 source-matched regression (isolated PostgreSQL containers, one run): **111 tests, 0 failures, 0 errors, 0 skips** — new security tests 6, `M1AuthenticationAcceptanceTest` 5 (existing CSRF/bearer coverage), `HttpSessionSecurityIntegrationTest` 4, `MilestoneHttpAcceptanceTest` 7, `GroupBudgetRemediation/Management/SummaryRemediation` 19, `GroupAlertLifecycle` 9, `RequiredSafetyDependencies` 2, `AlertEvaluationJobEnqueue` 19, legacy `GroupBudgetAlert` 17, `AlertAndNotificationPersistence` 20, Flyway 3. Evidence: `backend/target/gb05s-final.log`, `gb05s-final-reports/`, `gb05s-tested-src/`, `gb05s-source-hashes.json` (276 files, zero mismatches with the tested copy; delta vs the GB-05A manifest = `SecurityConfig`, `application-release.properties`, test 18 file and the two new tests). Compact copy: `docs/group-budget/evidence/GB-05S/`. The M1/Milestone suites needed a second disposable PostgreSQL instance on their hard-coded port 55432 (same container network namespace).

## 6. Review follow-up: constructor test

The test is renamed `testSixArgumentTransactionServiceOverloadAndBudgetServiceRejectNullEnqueueService` with a corrected display name and comment: it proves only that the six-argument `TransactionService` overload and the `BudgetService` constructor reject a null enqueue service. It no longer claims production-constructor coverage (the eight-argument `@Autowired` constructor does not apply that check; Spring requires the bean at startup). Compatibility constructor semantics were not changed; no optional-enqueue hardening was added (no release blocker identified).

## 7. Differences from a real deployment

- No TLS terminator or reverse proxy: Secure cookies were verified from `Set-Cookie` attributes only; the smoke client passes cookies manually. Forwarded-header/`server.forward-headers-strategy` behavior behind a proxy is untested.
- **No browser verification**: CORS and cookie behavior are HTTP-level assertions (preflight and header checks), not Flutter Web in a browser; SameSite=Lax cross-site behavior untested in a browser.
- Disposable credentials, simulated AI/push, loopback port, small data set, single instance; production secret management, FCM and external AI unexercised.
- Release phase reused the same database after the main phase (it asserts configuration, not a fresh release deployment).
- Swagger is disabled by springdoc and unauthenticated in release; whether production wants it internal-only is a policy decision.

## 8. Frontend (Flutter) integration requirements (documented, not implemented)

1. Send `X-XSRF-TOKEN` (from `GET /api/auth/csrf`, with the matching `SESSION` cookie) on every cookie-authenticated unsafe request, including `POST /api/auth/login` and `/register`.
2. After register/login the server binds a new authenticated session: fetch a fresh CSRF token for the new `SESSION` cookie before the next unsafe cookie request (a stale token yields 403).
3. Bearer-authenticated clients (mobile/CLI) may omit the CSRF token but must send a valid bearer; an invalid bearer plus cookie is rejected (401), not downgraded to cookie auth.
4. Web release builds must be served from an origin listed in `BUDGETBUDDY_ALLOWED_ORIGINS` (https, explicit); localhost origins are refused in the release profile.

## 9. Remaining limitations and open work

- Not production-ready: browser/TLS/proxy verification, secret management, rate limiting/brute-force controls, cookie `SameSite` policy review for cross-site clients (kept `Lax`) and CSP are not addressed.
- Release profile fail-closed check is a startup guard on a fixed rule set, not a general configuration audit; frame protection (`DENY`) may need review if any page must be embedded.
- Layer 3 (Flutter end-to-end) not executed. GB-05B (migration/restore rehearsal, mirror consistency, `pg_depend`), GB-05C (query/lock cost) and GB-06 untouched. Optional fail-closed enqueue in `TripService`/`TransactionService` still deferred.
- `docker compose` fixed project/port names mean two simultaneous runs conflict (by design: refuses rather than sharing state).

## 10. Gate

PASS candidate. Stop for independent review. Working tree: the changed files above plus this report and evidence; nothing committed or pushed.
