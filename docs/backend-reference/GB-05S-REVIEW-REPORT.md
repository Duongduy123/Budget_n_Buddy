# GB-05S — Independent Security & Compose Integration Review

Reviewed 2026-12-01, Asia/Saigon. **Verdict: PARTIAL — do not accept GB-05S yet.** CSRF restoration and the normal release configuration have strong source-matched evidence. Two mandatory scoped findings remain: unsafe ownership/teardown of the fixed integration project, and incomplete validation of effective release overrides. Runner exit handling and a CSRF contract overstatement also require the bounded corrections below. No application or Compose implementation was changed during review.

## 1. Exact reviewed delta

Branch `feat/ai-interface`, HEAD `3d7915e4fcad1bc326eab5101c5a629732af2570` (accepted GB-05A); index empty. Compared actual tracked/untracked candidate contents with that checkpoint.

- Production Java: SecurityConfig only — restored accepted CSRF matcher, DENY framing, conditional docs permit rules, removed H2 permit rule, added release startup checks. RequestAuthenticationFilter and AuthController are unchanged but inspected for authentication/CSRF interactions.
- New release properties; integration Compose override; backend .dockerignore; smoke runner/client. Base Compose and Dockerfile unchanged but inspected as build/runtime inputs.
- Two new security test classes (six tests); legacy constructor-test name/comment corrected without changing assertions or constructor behavior.
- FE/BE authentication contract, report-reference documents and milestone records updated; new implementation report/evidence.
- V1–V18 unchanged; public standalone finance still defaults OFF. No finance-service change or new dependency.

The original uncommitted CSRF-disabled edit is recoverable from `evidence/GB-05S/securityconfig-working-tree-csrf-disabled.patch`, independently hashed `5d8b66cbabf27c84b105e03416f9c82f1e016b4d4b52e5cc547a6043566fca0b`. The current security matcher is the accepted functional implementation, not the old commented `request -> false` workaround. Earlier GB-04/05A tests used the disabled working copy; those totals are not CSRF acceptance evidence for this candidate.

## 2. Security acceptance matrix

| Requirement | Inspected implementation/assertions | Assessment |
|---|---|---|
| Cookie unsafe requests require token | SecurityConfig uses session token repository, X-XSRF-TOKEN and unsafe-method matcher; ReleaseSecurityPostgresTest rejects missing/wrong token and checks zero expenses/unchanged wallet | PASS |
| Valid token permits financial write | Same test asserts 201, exactly one expense and wallet 100,000 → 70,000 | PASS |
| Validated bearer only | Authentication filter runs before CsrfFilter; marker set only after token lookup succeeds; invalid Authorization never falls back to cookie | PASS |
| Garbage/empty/wrong scheme | Test exercises garbage Bearer, Basic, empty Bearer and lowercase scheme plus session; 401/403, unchanged count/balance | PASS |
| Public login/register | Public routes bypass custom credential filter, but not CsrfFilter; register/login still require session CSRF, including for a caller who sends a bearer header | PASS; document this exception clearly |
| Login/session/logout | Existing session-binding code rotates session ID; new test acquires token, registers, refreshes token, logs in and logs out via bearer, verifies revoked bearer gets 401 | PASS for asserted flow; cookie logout negative path not newly asserted |
| Negative control | Recovered negative source differs only in SecurityConfig; three ReleaseSecurity tests fail with CSRF matcher bypass | PASS, isolated execution |
| Secure/HttpOnly/Lax and DENY | ReleaseProfileSecurity tests and retained HTTP smoke assert headers | PASS at HTTP level |
| Trusted CORS/default release config | Explicit HTTPS origin succeeds with credentials; localhost and evil origin rejected; none/Flyway/H2 defaults asserted | PASS for tested settings |
| All unsafe effective overrides rejected | Incomplete allowlist check and missing H2 check; see R2 | FAIL |

No browser/TLS/proxy acceptance is inferred from MockMvc, manually supplied Cookie headers or Set-Cookie strings. Bearer tokens are not automatically resent by browsers; the validated-token exemption is sound for protected routes. Invalid Authorization on a protected route returns 401 before CSRF; on public login it reaches CSRF and returns 403. This is consistent with the inspected filter order.

## 3. Mandatory findings and minimal remediation

### R1 — P1: cleanup can delete another invocation's stack and volume

`scripts/compose-smoke/run.sh:14–15` installs unconditional `docker compose ... -p bb-integration down -v --remove-orphans` before configuration validation or resource acquisition. There is no project lock, existing-resource refusal, ownership token or per-run project/volume identity. Fixed container names also prevent safe concurrent execution.

Concrete schedule: run A is using `bb-integration_bbit_pgdata`; run B starts with the same fixed project. B can reuse/recreate A's containers, or fail validation/build/port binding, then its EXIT trap tears down A's project **and deletes the shared volume**. A pre-existing stopped integration stack is equally vulnerable. The report's claim that concurrent runs simply refuse without sharing state is not implemented.

Independent safe reproduction used the actual script with a fake Docker executable: `config` emitted invalid configuration; the script printed `FAIL isolated volume missing`, then still invoked `down -v --remove-orphans`. No real stack was deleted. Probe output: `backend/target/gb05s-review/runner-lf.log`. The probe used LF-normalized copies of shell inputs; initial CRLF helper attempts failed before exercising the branch and are not counted as successful reproductions.

**Minimal task:** obtain an exclusive host-side lock before validation, refuse any existing project containers/volume/network that this invocation does not own, and register destructive cleanup only for resources created by this invocation. Alternatively use unique run IDs consistently for project, names, network, volume, port and state journal. Avoid broad remove-orphans cleanup. Do not delete old resources to acquire ownership.

**Acceptance:** two competing invocations, pre-existing active stack, pre-existing stopped stack and config/build/port failure. Losing/refused invocation must issue no destructive command against existing resources; existing sentinel data must survive. Successful owner cleans only its resources. A fake-Docker command transcript is useful alongside one disposable real collision probe.

### R2 — P1: release startup accepts settings prohibited by its release contract

`SecurityConfig.requireReleaseSafeConfiguration():46–57` checks origin strings for `*`, lowercase localhost and 127.0.0.1, but does not parse/require an HTTPS origin. An override such as `http://app.release.example` passes despite the release properties and FE contract promising explicit HTTPS origins. `spring.h2.console.enabled=true` also passes: the release file defaults it off, but the effective-property guard never checks it. The comment that the console is never exposed is therefore stronger than the implementation.

A database-free JUnit probe in an isolated source copy set active profile release, secureCookie=true, docsPublic=false, ddl-auto=none, Flyway=true, **HTTP origin and H2=true**. Invocation of the real private guard returned successfully. One probe test passed because it explicitly expected the current acceptance of those unsafe overrides. This is not an exploit demonstration or evidence of anonymous H2 access; removing permitAll restricts access, but does not keep the console disabled.

**Minimal task:** parse each origin as an origin (HTTPS scheme, valid host, no credentials/path/query/fragment or wildcard), enforce the approved non-local policy without case-sensitive substring heuristics, and check effective H2 enablement is false. Preserve required secure-cookie/docs-public/none/Flyway checks. Decide explicitly whether release docs must be disabled or merely authenticated: currently overriding springdoc enabled flags can re-enable authenticated docs because docsPublic=false only changes authorization. That is a documented-policy mismatch if complete disablement is required, not proof of anonymous exposure.

**Acceptance:** effective startup tests for HTTP origin, malformed origin, case/local variants, wildcard, blank origin, H2=true, secure-cookie=false, docs-public=true, ddl-auto=update and Flyway=false; known-good explicit HTTPS settings start. Assert failures against real configuration startup where practical, not only manually assigned fields. No need to change financial logic.

### R3 — P2: runner can report a phase without successfully executing its lifecycle command

`run.sh:7,30,34,37` uses only `set -u`; restart and both recreate commands have unchecked exit statuses. A failed restart can leave the old healthy process running, after which every restart smoke assertion passes. Failed release recreation can also run checks against an earlier container. `smoke.py:psql` ignores subprocess return code/stderr; comparison of failed/empty snapshot reads can give misleading persistence evidence. Cleanup errors are discarded.

**Correction:** check each command status, stop the dependent phase on failure, and propagate errors from database queries. Verify expected container ID/start time/profile before attributing a smoke phase to restart/recreation. Cleanup failure should affect/report final result while preserving the primary failure. Test injected nonzero restart/recreate/psql statuses; final runner must fail and not claim that phase passed. Treat this as required evidence-runner correction alongside R1, not permission to rerun the whole suite now.

### F1 — P2: authentication contract overstates CSRF rotation semantics

The appended FE contract says a new session is bound after register/login and a stale token returns 403. `AuthController.bindHttpSession` uses `getSession(true)` and `changeSessionId()`, retaining existing session attributes; it does not explicitly invalidate the CSRF token. The source-matched `cookieUnsafeRequestsNeedAValidTokenAndRejectedRequestsHaveNoEffect` test actually succeeds using the **pre-register CSRF token** with the post-register cookie. Therefore mandatory token invalidation on login/register is not established and must not be documented as guaranteed.

**Correction:** retain the safe FE instruction to refetch and associate the current token with the current cookie, but remove the guaranteed stale-token rejection claim unless an independently authorized token-rotation change is intended. Add the public login/register exception to bearer guidance: those endpoints currently require CSRF even if Authorization is present. No new auth business rule should be invented in this review.

## 4. Compose and HTTP smoke assessment

Merged override source removes backend env_file and published database ports; substitutes bbit credentials/database/container names and dedicated bbit_pgdata; backend binds only 127.0.0.1:18081 by default. Base Dockerfile builds with Maven and runs the application JAR as a non-root JRE user. PostgreSQL readiness and backend health checks are appropriate. Worker and push/AI configuration use the simulated paths. No development volume/env_file reuse was found in the specified default integration invocation.

`.dockerignore` excludes root .env/.env.*, target and logs from the backend context. This corrects the reported local .env exposure to the daemon. It does not exclude every possible credential filename (e.g. a service-account JSON placed elsewhere in the context); no such file was found in the retained portable evidence. Keep real credentials outside the test build context. Retained compact evidence/patch/smoke output contains no observed live credential/token value; disposable DB credentials are visible by design. Local state file contains a test bearer until cleanup, so it must remain untracked and isolated per invocation.

Retained smoke results are main **31/31**, restart **6/6**, release **7/7**, plus local-origin fail-closed PASS. Assertions cover real HTTP and DB values: startup Flyway 18, missing/wrong CSRF no effects, validated bearer expense, wallet debit, Event/OWNER/member, equal split debt, debt payment and same receipt replay, exact two wallet balances/receipt count, outsider denial, running-worker notification per active member and standalone expense rejection/no row. The script does not assert the post-payment debt is zero; wallet/receipt checks plus unaffected accepted payment evidence support that invariant, not a new exhaustive settlement acceptance.

Restart snapshot compares one wallet balance and row counts, not every wallet or full row equality; the unused wallet_b snapshot must not be described as proof of both balances surviving. Old bearer being either 200 or 401 proves only a bounded response-status contract. Release reuses the main database, correctly disclosed; it is not an empty-database release rehearsal. Release R5 checks allowed origin but not the credentials header (the Layer-1 test does). Release R7 counts migration history; it does not alone prove ddl-auto=none—source/config assertions provide that evidence.

Normal smoke check failures return nonzero and unexpected Python exceptions also fail the process. Those useful properties do not resolve the unchecked lifecycle/query commands or cleanup ownership findings above.

## 5. Independently verified provenance

Recovered original `bb-gb05s-final:/work/src`, pom.xml, reports and Docker log to `backend/target/gb05s-review/`. Recovered negative-control source/XML/log independently from `bb-gb05s-neg`.

- Manifest SHA256 `ef045461b77a79d4ad9b81da003c665f71b85d1252199d6a5b805f6f7a45fd72`: **276 files**, all entries match current backend/src and original copied source. Original pom matches current.
- Original 14 XML reports: **111/111**, zero failure/error/skip; hashes match portable metadata. BUILD SUCCESS finished `2026-11-30T17:45:11Z` (2026-12-01 00:45:11 local). This is retained execution, not 111 new reviewer tests.
- Negative copy differs only in SecurityConfig; XML reports **3 tests/3 failures/0 errors/0 skips**. Intended CSRF bypass is isolated from final candidate. Original negative log/source retained.
- Image independently resolves to `sha256:5e50a91aadf78972ebe158dd8039a596e73b336c373074c1cf3b23921525cba0`. Created an **unstarted** review container and copied /app/app.jar. All **213 compiled application classes** match the original source-matched Maven test build byte-for-byte. All 23 current main resources match the image; two META-INF resources are at archive root rather than BOOT-INF/classes, as expected after repackaging.
- Layer-2 Compose containers were already removed, so their effective configurations/labels cannot be recovered. Retained full smoke log and compact results agree and identify that image, but there is no original hash manifest for Dockerfile/Compose/dockerignore/scripts. Recorded current hashes in `evidence/GB-05S-review/verification.json` explicitly as review-time hashes, not proof of historical Layer-2 inputs. Runtime class/resource equality strengthens image provenance; it does not retrospectively attest runner inputs.
- Portable metadata incorrectly references `gb04-final.log` for final build time. The actual GB-05S log above establishes the correct footer; fix metadata when repackaging remediation evidence.

Additional executions: **one database-free JUnit override probe**, plus the fake-Docker shell teardown reproduction described in R1. No full suite/Compose smoke rerun, no database reset or external AI/push call. Probe artifacts: `backend/target/gb05s-review/{override-probe.log,probe-reports,runner-lf.log}`. Review containers remain exited or never started; no unrelated container cleanup occurred.

## 6. Documentation, FE requirements and deferred work

The six-argument constructor test is now accurately named/described; production overload behavior is unchanged. Updated report-reference docs correctly distinguish Layer 1 backend tests, Layer 2 application Compose smoke and pending Layer 3 browser/FE E2E, and disclose older CSRF-disabled snapshots. Correct the fail-closed/runner/rotation overstatements with the remediation evidence.

Mandatory Sonnet A integration requirements: send credentials on CSRF fetch and cookie-authenticated calls; retain the matching token/cookie association; add X-XSRF-TOKEN to unsafe requests including login/register/logout; refetch after auth/session changes; handle 401 and CSRF 403 separately; do not blindly replay financial requests with a new idempotency key after auth recovery. Validated bearer works for protected operations, while login/register use the public-endpoint CSRF flow. Release browser hosting must use an explicitly allowed HTTPS origin. SameSite=Lax can prevent cross-site cookies even when CORS allows the origin; actual deployment topology requires browser verification or a separately approved cookie-policy change.

Deferred: real browser/Flutter integration, TLS/proxy/forwarded-header configuration, production secret management, rate limiting/CSP, GB-05B restored-data migration/dependency work and GB-05C scale/lock measurements. These are not newly expanded scoped blockers. Public standalone finance remains OFF.

**Final: PARTIAL. Require R1/R2 and bounded runner/contract corrections before recommending GB-05S acceptance.** Preserve valid 111-test evidence; rerun affected override/security tests and safe runner failure/collision probes, then one source/input-attested smoke if runner inputs change. Do not automatically repeat unrelated architecture or financial acceptance.

Review produced this document and compact verification metadata only (plus ignored temporary probes). No application-source, permanent-test, migration, frontend, SecurityConfig or Compose implementation edits; no commit/push/deployment/activation or GB-05B/C/06 execution. Stop at the human approval gate.

## 7. GB-05S.1 independent remediation closure — 2026-12-01

**Final closure verdict: PASS for GB-05S/GB-05S.1. Recommend human acceptance and a separately authorized local Git checkpoint.** This section supersedes the original PARTIAL verdict for the current remediation candidate; the original findings and evidence above remain historical. It is not a production deployment, public activation or completion of GB-05B/C/06.

### 7.1 Reviewed remediation snapshot

HEAD remains `3d7915e4fcad1bc326eab5101c5a629732af2570`; index empty. Reviewed the remediation against the recovered original GB-05S candidate, rather than repeating prior financial acceptance. Backend source delta is exactly SecurityConfig, new ReleaseConfigurationGuard, new ReleaseProfileStartupTest, new config/ReleaseConfigurationGuardTest and modified ReleaseProfileSecurityPostgresTest. The latter replaces the private-field reflection policy test with separate guard/startup coverage; its real-filter cookie/CORS assertions remain. AuthController, RequestAuthenticationFilter and the CSRF matcher are unaffected.

Additional delta: per-run Compose identities, rewritten runner, stricter smoke query/state handling, failure-injection harness and corrected client/documentation contracts. V1–V18 still have no diff; no frontend or finance-engine changes. Standalone capability default remains false. Reviewed actual untracked content as well as tracked diffs.

### 7.2 Closure matrix

| Finding | Verified implementation and assertion evidence | Closure |
|---|---|---|
| R1 exclusive ownership | Atomic mkdir of per-run directory; unsuccessful contender exits before any Docker command. Project/container/image/volume/network/state identities derive from the same validated run ID. | CLOSED |
| R1 pre-existing refusal | Queries include Compose project labels and name prefixes for stopped/running containers, networks and volumes, plus image-tag inspection. Existing resources or failed inventory cause refusal before configuration/start. Fake cases cover each resource type; retained real collision probe reads sentinel after refusal. | CLOSED |
| R1 cleanup/partial failure | EXIT handler cannot run Docker cleanup until STARTED=1, set immediately before first up. Failed up therefore cleans its partial project; config/refusal failures remove only this invocation's acquired lock. Down uses this project without remove-orphans; image removal is scoped to its tag; inventory verifies no remaining resources. Cleanup failures are reported, primary status retained and lock kept. | CLOSED |
| R2 effective origin policy | Environment-based structural URI validation requires HTTPS, host and valid port; rejects wildcard, user info, path/query/fragment and listed local/numeric forms. Unit tables plus actual release application-context startups exercise invalid overrides. | CLOSED |
| R2 H2/docs/schema/cookie | Effective H2=true rejected; Secure cookie required; docs-public=false, OpenAPI=false and Swagger=false required; none/Flyway=true required. Real-context startup tests reject each overridden setting with the guard/key-specific message. | CLOSED |
| R3 lifecycle failures | Restart/recreate exit statuses checked; dependent smoke skipped on failure. Restart attests same container ID, changed StartedAt and postgres profile; release recreation attests changed ID and postgres,release. Failure-injection cases cover command failure and no-op identity/time. | CLOSED |
| R3 query failures | psql uses ON_ERROR_STOP; nonzero exit or empty result raises DbError; phase catches/report failures and exits nonzero. Fake subprocess failure produces no passing persistence check. | CLOSED |
| R3 restart evidence | Fresh smoke compares both wallet balances and three row counts; log explicitly disclaims full-row equality. Lifecycle log records concrete restart/recreation identities/times. | CLOSED |
| F1 CSRF contract | Contract now describes session-ID rotation, no guaranteed CSRF-token rotation/invalidation, refetch/current cookie association, public login/register CSRF requirement even with Authorization, protected-route validated-bearer exemption and safe idempotent recovery. No authentication behavior changed. | CLOSED |

### 7.3 Ownership and failure-path assessment

The acquired host lock precedes Docker inspection. Refused lock contenders never register cleanup; pre-existing-resource refusal occurs with STARTED=0, so its EXIT handler does not down/remove Docker resources. Each accepted invocation targets a unique project and image tag, and the per-run state file lives inside the acquired directory. The retained real contender evidence and source support same-ID refusal; different generated IDs use disjoint identities. No fixed shared bbit volume/stack remains in the normal invocation.

Setting STARTED before up is intentional: it handles partially created resources when build/start fails. Down/image-removal failures make cleanup fail, keep the lock and return nonzero; state containing a test bearer is removed. If an early build fails before creating an image, removing a nonexistent tag may conservatively mark cleanup failed and require manual lock inspection. That is a usability limitation, not permission to remove another invocation's resources.

Ownership guarantees assume cooperating invocations share the same lock root/host and no external actor manually creates the exact project identity after the initial inventory. Deliberately overriding lock roots to avoid coordination, daemon crashes/SIGKILL and two simultaneous differently identified real stacks were not independently exercised. No exhaustive distributed ownership guarantee is claimed or required here. A failed-cleanup lock must be inspected manually, never automatically deleted to acquire ownership.

### 7.4 Effective release binding and startup evidence

SecurityConfig invokes the new guard against the injected effective Environment under profile release. The settings inspected are the same keys consumed by its cookie/docs/CORS configuration and the relevant framework configuration. Environment/command-line override paths are tested through SpringApplicationBuilder, not merely by assigning private fields.

`ReleaseProfileStartupTest` asserts two valid application startups and iterates invalid origins and security/schema overrides; failures must contain both the release-safety error and expected setting key. A generic connection/bootstrap failure would not satisfy these assertions. The three JUnit methods represent multiple context startups, not merely three individual property values. Four guard unit methods add missing-property and structural origin cases. No DNS-based trust validation is claimed; explicit private addresses are accepted by the stated policy. HTTPS origin syntax does not prove TLS or browser deployment correctness.

The new policy resolves the prior documentation decision explicitly: release OpenAPI and Swagger are disabled, not merely authenticated. Normal non-release behavior is unaffected by the guard. Required CSRF/session behavior remains backed by the reused original negative control and fresh security/HTTP regressions.

### 7.5 Independently verified fresh evidence

Recovered the original `bb-gb05s1-final:/work/src`, `/work/pom.xml`, `/work/target/surefire-reports` and Docker log into `backend/target/gb05s1-review/`. Container exit code is 0.

- **279 source files:** SHA256 manifest `38b55b27b97b879eae89c62a11651975bbbcb630732d68625246100b23581bd5`. Both complete current and recovered source inventories match; no extras, missing files or hash mismatches. Recovered pom matches current.
- **28/28 tests:** parsed original XML from seven suites: guard 4, startup 3, release-profile security 2, release CSRF 3, M1 authentication 5, session security 4, milestone HTTP 7; zero failures/errors/skips. Original and compact XML hashes all match the remediation metadata. BUILD SUCCESS finished `2026-11-30T18:20:51Z` (2026-12-01 01:20:51 local).
- **286 input entries:** independently recomputed all hashes in `evidence/GB-05S1/inputs.sha256` (279 sources plus pom, Dockerfile, dockerignore, both Compose files and runner/smoke). Zero mismatches. Source inspection confirms the runner writes these before up/build; this is execution-time input evidence, unlike the original review-time-only Layer-2 inventory.
- **Fresh HTTP smoke:** retained full log and compact output agree: main 31/31, restart 6/6, release 7/7, fail-closed PASS and cleanup verified. Main runs postgres, release reuses that database; no claim of an empty release deployment. Redacted effective config shows unique project bbit-final1, loopback port 59140, no published database port, dedicated volume/network, no backend env_file and simulated AI/push.
- **Lifecycle:** start ID `39002bbfec40`, StartedAt `18:21:31.821091443Z`, profile postgres; restart same ID, StartedAt `18:21:44.349496176Z`; release recreation ID `8ef02820154c`, profile postgres,release; fail-closed ID `5679c2652931`. Prior-instance logs cannot satisfy the final fail-closed check because recreation/ID change is checked first.
- **Image identity:** execution log, lifecycle.txt and image-id.txt agree on `sha256:5cbb54d0a9481b48f3b46070f59959e9a328f532ebf7912204c95ba85b1cd646`. Direct Docker inspection now returns No such image, consistent with deliberate per-run image deletion. Its binary/JAR is therefore unavailable for a second byte-level check. Identity is verified by matching retained execution records and input provenance, not represented as a newly inspected binary. The earlier image comparison remains historical evidence only.
- **Smoke process status:** the implementer did not capture the background runner's exit status. Source plus the complete clean log/no FAIL/verified cleanup support successful completion, but an observed OS exit code for that original run is not available. This bounded evidence limitation is retained; it does not erase the explicit smoke assertions or the newly verified failure propagation.

The original 111-test verification and CSRF negative control are reused only for unaffected behavior; the fresh 28 are not added to 111 as a new combined execution total. Portable original evidence is preserved apart from the disclosed correction of its stale log reference.

### 7.6 Actual additional reviewer execution

Executed the current fake-Docker failure-injection harness once through Windows Git Bash:

```powershell
& 'C:\Program Files\Git\bin\bash.exe' scripts/compose-smoke/testing/test-runner.sh *> backend/target/gb05s1-review/runner-independent.log
```

**Observed exit 0; 88 assertions passed, 0 failed.** This exercises current ownership/refusal/config/build/port/restart/recreate/cleanup/inspection failure paths and the real smoke Python query-error path using a fake executable. It issues no real Docker lifecycle operations. The harness inspects command transcripts, not just displayed PASS text. It is 88 assertions across scenarios, not 88 JUnit tests or real stack collisions.

No backend suite, actual collision probe or full Compose smoke was rerun: the relevant original source-matched evidence and source inspection resolved the scoped questions. Read-only Docker recovery/inspection was performed; no stack/volume reset or unrelated cleanup. No application/permanent-test/Compose implementation changes.

### 7.7 Remaining limitations and final gate

No mandatory R1/R2/R3/F1 blocker remains. Preserve the noted conservative failed-build cleanup behavior and unavailable smoke exit-code/image-binary evidence as limitations, not new verified runtime guarantees. Future evidence packaging should capture the runner exit status directly and retain image metadata/artifact hashes before removal.

Still deferred: browser/Flutter CSRF integration, cross-site SameSite=Lax behavior, TLS/proxy/forwarded headers, production secret handling, rate limiting/CSP, GB-05B migration/restore/dependency work and GB-05C scale measurements. No public standalone activation or release-readiness approval follows from this scoped PASS.

**Recommend acceptance of GB-05S and a clean local checkpoint of the accepted candidate, only when separately authorized.** No commit, push, deployment or GB-05B/C/06 executed. Stop at the human approval gate.
