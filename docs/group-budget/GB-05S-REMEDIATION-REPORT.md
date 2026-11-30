# GB-05S.1 — Targeted security and Compose remediation

Prepared 2026-12-01, Asia/Saigon. **Candidate verdict: PASS** for R1, R2, R3 and F1 as scoped. Not a production-release approval; not committed or pushed; public standalone finance OFF; no frontend, financial-engine, migration or GB-05B/C/06 change. Responds to [GB-05S-REVIEW-REPORT.md](GB-05S-REVIEW-REPORT.md) (verdict PARTIAL). The valid 111/111 GB-05S evidence and the CSRF behavior are unchanged and not re-run in full.

## 1. Closure matrix

| Finding | Closure | Evidence |
|---|---|---|
| **R1** cleanup could delete another run's stack and volume | Unique per-run identity plus atomic host-side lock; refusal of any pre-existing resource of the run's project; destructive cleanup registered only after ownership and only once the stack is started; cleanup is `down -v` for that unique project plus that run's image tag, no `--remove-orphans`, followed by a "nothing remains" check | Fake-docker 88/88; real collision probe; competing real invocation; fresh run with verified cleanup |
| **R2** release guard too permissive | New `ReleaseConfigurationGuard` validates the effective environment: structural HTTPS-origin parsing and the full approved policy | Guard unit 4/4; real context startup 3/3; security suites 28/28 |
| **R3** lifecycle/query failures not propagated | `run.sh` checks every lifecycle command and attests restart/recreate; `smoke.py` raises on any failed or empty database read; cleanup failures reported | Fake-docker cases; psql failure injection; fresh run lifecycle record |
| **F1** CSRF rotation overstated | FE/BE contract and report-reference corrected; no token-rotation behavior changed | Section 6 |

## 2. Changed files

- `backend/src/main/java/com/budgetbuddy/config/ReleaseConfigurationGuard.java` (new), `SecurityConfig.java` (guard call only; the old private substring check removed).
- Tests: `config/ReleaseConfigurationGuardTest` (new, 4), `ReleaseProfileStartupTest` (new, 3, real application context), `ReleaseProfileSecurityPostgresTest` (the field-assigning reflection test removed, replaced by the two new classes; 2 remain).
- `docker-compose.integration.yml` (per-run names, image tag and port are required variables; no fixed fallback), `scripts/compose-smoke/run.sh` (rewritten), `scripts/compose-smoke/smoke.py` (subprocess/state handling), new `scripts/compose-smoke/testing/{test-runner.sh,fake-docker.sh,fake-smoke.sh}`.
- Docs: FE/BE contract, report-reference documents, Implementation Plan, handoff; `evidence/GB-05S/evidence-metadata.json` (wrong log reference corrected); new evidence `evidence/GB-05S1/`.

## 3. R1 — ownership approach and rationale

**Selected: unique run identity combined with an exclusive atomic lock and refusal of pre-existing resources.** Rationale: a single fixed project can never be made safe by locking alone because a stopped stack from an earlier run still owns the name; unique names remove the shared target entirely and a lock only has to protect against reuse of one id. This was simpler and safer in this environment than a fixed-name lock, and all names are consistently derived from the id: project `bbit-<id>`, containers `bbit-<id>-postgres/-backend`, image `bbit-<id>-backend:latest`, volume `bbit-<id>_bbit_pgdata`, network `bbit-<id>_default`, state directory `backend/target/bbit-runs/<id>` (mode 700, deleted on exit; it holds a test bearer), random database password per run, free loopback port chosen per run.

Order of operations (`run.sh`): (1) atomic `mkdir` lock — exists → refused, exit 4, **no docker command**; (2) inspect containers/networks/volumes/image of this project before any validation — any found → refused, exit 5; inspection failure → refused, exit 3; (3) render and validate the merged configuration (volume, container names, no `env_file`, no development volume, no published database port); (4) only now mark the stack as started and run `up`; (5) on exit: `down -v` for this project, remove this image tag, verify none remain; failures are reported and force a nonzero final status (6 if the run otherwise passed, the primary failure code otherwise), and the lock is kept if resources may remain.

Platform verification: executed in the actual Windows Git Bash with Docker Desktop (the lock is `mkdir`, no `flock`/Linux-only tool). The fake-docker harness needs a `.cmd` shim for the psql case because Windows Python cannot execute shell scripts; this is a test-harness detail only.

## 4. Runner failure-injection and collision evidence

**Fake-docker transcripts (88 assertions, 0 failures)** — `evidence/GB-05S1/runner-failure-injection.txt`:

| Case | Expected | Verified |
|---|---|---|
| Success | exit 0; one `-p bbit-t1 down -v`; own image removed; three smoke phases; lock removed; only its own project addressed | yes |
| Competing invocation (lock exists) | exit 4; transcript empty; other owner's lock intact | yes |
| Pre-existing active stack / stopped volume / network / image | exit 5; no `down`, `rm`, `up`, `config`, `--remove-orphans`; injected sentinel untouched; own lock released | yes |
| Configuration validation failure | exit 2; nothing started, no destructive command | yes |
| Build/startup failure and port conflict | exit 3; partial stack cleaned with `down -v` for own project only; no smoke | yes |
| Restart command failure / restart not attested (start time unchanged) | exit 3; restart assertions skipped | yes |
| Recreate command failure / not attested (container id unchanged) | exit 3; release assertions skipped | yes |
| Smoke assertion failure | exit 1; later phases still run; cleanup done | yes |
| Cleanup failure (passing run) | exit 6; reported; lock kept; state file removed | yes |
| Build failure plus cleanup failure | primary exit 3 preserved; cleanup failure also reported | yes |
| Docker inspection failure | exit 3; no destructive command | yes |
| `psql` failure in `smoke.py` | exit nonzero; "aborted by DbError"; no passing persistence check | yes |

**Real collision probe** (`collision-probe.txt`): a disposable pre-existing stopped project `bbit-probe1` (stopped container plus a volume holding `SENTINEL-DATA`) → `REFUSED`, exit 5, nothing removed, sentinel read back intact afterwards; the probe's own sentinels were then removed by hand.

**Real competing invocation:** while run `final1` was building, a second invocation with the same id was refused immediately (exit 4, "no docker command issued") and run `final1` completed unaffected. The development volume `budget_n_buddy_postgres_data` remained present; no `bbit-*` container, volume, network or image, and no lock directory remained afterwards.

Not simulated: two runs with different ids executing simultaneously (they are isolated by construction but were not run together), and a daemon crash mid-run (the lock is kept only when cleanup is attempted and fails).

## 5. R2 — effective release policy

Evaluated against the effective `Environment` (property files, environment variables, command-line), no DNS lookups, error text names the key/entry but never echoes origin values:

| Check | Rule |
|---|---|
| Origins | each comma-separated entry parsed with `java.net.URI`: scheme `https` (case-insensitive), host present, no wildcard, no user info, no path (a trailing `/` is rejected), no query, no fragment, port 1–65535; hosts rejected if `localhost`, `*.localhost`, `*.local`, `*.localdomain`, trailing-dot variants, IPv4 `127/8`, `0/8`, `169.254/16`, IPv6 loopback/unspecified/link-local (including IPv4-mapped), non-canonical numeric hosts (decimal/hex); explicit ports and ordinary private addresses accepted; blank or missing list rejected |
| Cookie / docs | `budgetbuddy.security.secure-cookie=true`, `budgetbuddy.security.docs-public=false` required explicitly |
| OpenAPI / Swagger | `springdoc.api-docs.enabled=false` **and** `springdoc.swagger-ui.enabled=false` required explicitly — release now requires disabled documentation, not merely authenticated (the review's open policy question) |
| H2 | `spring.h2.console.enabled` must not be `true` |
| Schema | `spring.jpa.hibernate.ddl-auto=none`, `spring.flyway.enabled=true` |

Tests: unit table (valid forms incl. ports/case/multiple origins/IPv6; about 30 prohibited origin forms; blank/null lists; each property override; each missing property) and real `SpringApplicationBuilder` startups with profiles `postgres,release` and command-line overrides: valid HTTPS (and explicit port, multiple origins) **starts**; HTTP, malformed, localhost, uppercase localhost with port, loopback IPv4/IPv6, wildcard, blank, credentials, path, H2 on, insecure cookie, public docs, OpenAPI on, Swagger on, `ddl-auto=update`, Flyway off each **refuse startup** with the specific message. CSRF matcher, authentication filter and financial authorization were not touched; M1, HTTP-session and Milestone suites pass. These are startup-property assertions, not browser or deployment evidence. I did not run the new tests against the old guard; the review had already shown the old guard accepting HTTP origins and H2.

## 6. F1 — documentation corrections

[FRONTEND-BACKEND-CONTRACT.md](../FRONTEND-BACKEND-CONTRACT.md) paragraph replaced: login/register rotate the session ID; CSRF token rotation or invalidation is **not guaranteed** (do not rely on either); clients refetch and associate the current token with the current session after authentication changes; public login/register require CSRF even with an `Authorization` header; the validated-bearer exemption applies to protected routes; handle 401 and CSRF-403 separately and never replay financial requests with a new key. Report-reference SD-18/SD-19, TESTING, README (new discrepancy D10), BR-33, architecture overview and Implementation Plan/handoff updated; the historical GB-05S report is kept with a pointer note rather than rewritten. Frontend agent (Sonnet A) coordination: the contract text above is the source for FE-SEC-01; no frontend file was touched here.

## 7. Fresh Compose smoke (final candidate)

One complete run through the actual Dockerfile and isolated PostgreSQL 16 (`bash scripts/compose-smoke/run.sh`, run id `final1`, port chosen at runtime): main **31/31**, restart **6/6**, release **7/7**, fail-closed PASS, then verified cleanup. Lifecycle attestation: start `id=39002bbfec40`, profile `postgres`; restart kept the id and moved `startedAt` 18:21:31 → 18:21:44; recreate changed the id to `8ef02820154c` with profile `postgres,release`; the fail-closed probe produced a new container `5679c2652931` whose log contained the release-guard refusal. Restart snapshot now compares **both** wallet balances plus transaction, notification and receipt counts (the check text states it is not a full row-equality assertion). The release phase still reuses the main-phase database (disclosed; not an empty-database release rehearsal). The run's process exit status was not captured separately because it ran in the background; the log contains no `FAIL` and ends with "cleanup verified".

## 8. Source and build-input attestation

`evidence/GB-05S1/`: manifest of 279 `backend/src` files (SHA256 `38b55b27…1bd5`) equal to the copied tested source, `pom.xml` identical; `inputs.sha256` (runner/build inputs + all sources) written by the runner before the image build and re-verified afterwards with zero mismatches; redacted effective configuration; image `sha256:5cbb54d0a9481b48f3b46070f59959e9a328f532ebf7912204c95ba85b1cd646`; Layer-1 XML (28 tests, 0 failures/errors/skips, finished 2026-11-30T18:20:51Z); smoke results; ownership before/after; lifecycle. These are execution-time hashes of this snapshot, not retrospective provenance for the earlier GB-05S run. The older GB-05S evidence and the review evidence are preserved.

## 9. Remaining limitations

- No browser, TLS, reverse-proxy or forwarded-header verification; `SameSite=Lax` cross-site cookie behavior needs deployment-topology testing; no rate limiting/CSP.
- Runner: concurrency of differently-identified runs and daemon crashes are not simulated; a run id left behind by a failed cleanup needs manual inspection; run id uniqueness relies on timestamp+PID+random (an explicit id can be reused only after its lock and resources are gone).
- Compose v2.24+ (`!reset`/`!override`) and Python 3 required; Windows runner verified, Linux/macOS not run here.
- The fail-closed check and release smoke cover the configured rules only; Layer 3 (Flutter end-to-end), GB-05B, GB-05C, GB-06 and the frontend CSRF work (FE-SEC-01) remain pending. The build context still contains any credential file placed under `backend/` outside `.env*`/`target`.

## 10. Gate

PASS candidate. Stop for independent remediation review. Working tree contains the uncommitted GB-05S and GB-05S.1 changes; nothing committed or pushed.
