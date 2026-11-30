# GB-05A — Independent Hardening Delta Review

2026-11-30, Asia/Saigon. **Verdict: PASS for scoped GB-05A hardening.** No mandatory implementation blocker remains. This does **not** establish release readiness: the pre-existing CSRF disablement must be resolved before deployment. One corrected legacy test still has an inaccurate production-constructor label; see §4.

## 1. Snapshot and actual delta

Branch `feat/ai-interface`; HEAD/accepted GB-04 `a68a63b051a06da3cbad937f7f1167063630f44d`; index empty. Reviewed all tracked differences and the untracked `RequiredSafetyDependenciesTest`, using AGENTS.md, the implementation report, GB-04 findings and Implementation Plan §8. No architecture re-audit.

GB-05A changes **two production files**:

- `GroupAlertEvaluationService`: final constructor-injected FinancialMutationGuard, non-null assertion, unconditional invocation; optional setter and null bypass removed.
- `GroupBudgetService`: final constructor-injected alert enqueue service, non-null guard/enqueue assertions, unconditional enqueue; optional field/null bypass removed.

Six existing test files changed: GroupBudgetAlertIntegrationTest, FlywayMigrationIntegrationTest, AlertAndNotificationPersistenceIntegrationTest, AlertEvaluationJobEnqueueIntegrationTest, DebtReadModelPostgresTest and EventMemberSummaryTest. One new test file: RequiredSafetyDependenciesTest. No other GB-05A production behavior changed.

SecurityConfig is a separate pre-existing working-tree modification. Its current and recovered tested SHA256 both equal `9d8d49ed46dcf33d92fb047c86e1ff30368f150f887478793ecfb297a7b0b177`. V1–V18 and all application resources have no diff against the accepted checkpoint. No new migrations/dependencies/frontend changes. GroupFinancialCapability still defaults `budgetbuddy.groups.standalone-financial-enabled` to false; enabled settings are confined to acceptance tests. No activation occurred.

## 2. Original execution provenance recovered

Recovered **the original** exited container `bb-gb05a-b`, not a reconstruction from today's checkout:

```powershell
docker inspect bb-gb05a-b --format '{{json .Config.Cmd}} {{json .Mounts}} {{.HostConfig.NetworkMode}} {{.State.ExitCode}}'
docker cp bb-gb05a-b:/work/src backend/target/gb05a-review/tested-src
docker cp bb-gb05a-b:/work/target/surefire-reports backend/target/gb05a-review/reports
docker cp bb-gb05a-b:/work/pom.xml backend/target/gb05a-review/tested-pom.xml
docker logs bb-gb05a-b > backend/target/gb05a-review/container.log
```

Container exit code 0; command copied `/src/pom.xml` and `/src/src` into `/work` then ran offline Maven. Read-only host bind was backend; network namespace was the isolated `bb-gb04-postgres` container, which has no published ports. Logs identify PostgreSQL 16.15 and only `gb05a_test` / legacy `budgetbuddy_testdb` test connections. Existing legacy URL guards remain intact. No development database used in the recovered run or this review.

Enumerated and SHA256-compared **both complete source inventories**: current backend/src and recovered /work/src each contain **273 files**, with no missing, extra or changed files. Recovered pom.xml also matches current pom.xml. Parsed original 14 XML files: **151 tests, 0 failures, 0 errors, 0 skips**. Docker log footer agrees: BUILD SUCCESS, 31.547 seconds, finished `2026-11-30T16:29:47Z` (23:29:47 local).

Compact verified evidence: `docs/group-budget/evidence/GB-05A-review/`:

- `tested-source-manifest.json`: hashes computed from the recovered container source; SHA256 `c5b792845b8db87990fe24c0b1a94b1a8bc315f79f377b98d56e7c8f53f4309a`.
- `verification.json`: baseline, source equality, original XML/log/pom hashes, suite/method inventory and totals.
- `reports/`: compact XML, excluding JVM properties and captured output; original and compact hashes recorded separately.

Full recovered artifacts remain under `backend/target/gb05a-review`. The manifest was produced during review, but attests recovered original execution inputs, not an assumed historical match. This is independently verified retained execution evidence. **Additional reviewer test executions: zero.** No need to rerun 151 tests or repeat unaffected financial acceptance. The repository's existing `*.json` ignore rule hides the two evidence JSON files from ordinary staging; they exist locally and need explicit inclusion in any later authorized evidence checkpoint. No ignore rule or index was changed here.

## 3. Dependency hardening and harness assessment

| Criterion | Source/assertion evidence | Assessment |
|---|---|---|
| Required evaluator guard | Sole @Autowired constructor rejects null `mutationGuard`; evaluate always invokes guard | PASS |
| Required management guard/enqueue | Sole constructor rejects null `guard` and `alertJobs`; enqueue helper always calls service | PASS |
| Fail-fast tests | RequiredSafetyDependenciesTest: two tests cover all three null dependencies, message identity and valid construction | PASS |
| Real application wiring | Unconditional service beans; full-context lifecycle/management/remediation/read-model suites start and pass | PASS |
| Archive ordering | Unchanged GroupAlertLifecyclePostgresTest runs both winner schedules, observes PostgreSQL lock wait and verifies notification outcome | PASS, bounded schedules |
| Enqueue rollback | Lifecycle test asserts no expense/job after rollback; legacy tests retain rollback/coalescing/move assertions | PASS |
| Lease fencing | Lifecycle tests assert stale worker failure, fresh worker success, exactly one state/notification, and zero effects for expired first attempt | PASS |

The legacy harness now supplies a real FinancialMutationGuard backed by a NamedParameterJdbcTemplate. Its DataSource obtains the current Hibernate EntityManager's physical connection; the proxy suppresses only Connection.close and forwards all other calls, unwrapping InvocationTargetException. Guard SQL therefore runs on the **same database transaction**, rather than opening a second connection that could deadlock against itself. JdbcTemplate still closes its statements/result sets; Hibernate owns connection lifetime.

`inTx` begins the real resource-local transaction before setting Spring's actual-transaction flag. Success commits; RuntimeException rolls back if still active; finally clears the flag. Nested calls reuse the active transaction. AssertionError is not caught for immediate rollback, but finally still clears the flag and existing teardown rolls back any active transaction and closes the EntityManager. This is adequate for the inspected harness call paths, not a substitute for Spring transaction management in production. A future harness cleanup could restore the previous flag and roll back Error as well; no production change is needed.

No guard SQL, ordering, lease check, worker runner or financial assertion was mocked/relaxed by this plumbing. The legacy test named concurrent evaluation actually tests concurrent **enqueue** with separate EntityManagers; it is not evidence of concurrent use of this shared evaluator/EntityManager. The separate full-context PostgreSQL race tests remain the evidence for evaluation serialization. These distinctions prevent overstating the 17/17 legacy result.

Unchanged fencing remains atomic with evaluation and DB-clock conditional acknowledgement, as required by [AGENTS.md §1](../../AGENTS.md). No new worker or financial side-effect path was introduced.

## 4. Legacy fixture and assertion review

| Change | Actual assertion review | Result |
|---|---|---|
| Flyway | Expected migrations and target moved from 4 to 18; clean, successful migrate, validate and database-safety assertions retained | PASS, 3/3 |
| Group metadata | Added valid name and OTHER tag only; no removed assertions | PASS, persistence suite 20/20 |
| Referential deletion | Test now reaches real FK checks: raw repository transaction deletion sets notification source FK null and preserves alert link; raw user deletion removes alerts/notifications/jobs/subscriptions | PASS for physical schema semantics, not public soft-delete behavior |
| Debt read model | Uses real payment, current destination/version token, exact offset preview/proposal and counterparty accept; pending remaining 60,000, applied remaining 40,000, paid 40,000, offset 20,000, count 1, summary payable/receivable 40,000 and expense total 240,000 retained | PASS, 6/6 |
| Cancellation | Supported delete retires allocations atomically; debt disappears and inconsistent DebtBalance still rejects | PASS |
| Historical manual settlement | Raw legacy_settled fixture is explicitly historical; old user settlement operation still rejects; no fabricated payment/count | PASS |
| Event summary | Replaces obsolete Mockito assembly with real SQL service; original Alice/Bob 300,000/100,000 paid/unallocated/net and zero shares retained; adds no fabricated debt assertion | PASS, 1/1 |
| Explicit URL | DebtReadModel removes localhost fallback; EventMemberSummary also requires BB_TEST_DB_URL. Missing configuration cannot silently select a default developer URL | PASS by source; missing-env negative startup not separately executed |

The historical summary fixtures intentionally omit allocations and wallets, representing supported migrated unallocated data rather than new expense writes. The debt test's new service calls produce valid financial state transitions; it does not independently reassert every wallet/notification effect, which remains covered by unaffected accepted settlement/payment evidence. No old financial business assertion was silently deleted.

**P2 — inaccurate production-constructor coverage claim.** At `AlertEvaluationJobEnqueueIntegrationTest.java:701–708`, the revised assertion targets TransactionService's six-argument overload. That overload really rejects null enqueue and the assertion passes. However Spring's **@Autowired production constructor has eight arguments** (`TransactionService.java`, constructor following the six-argument overload), and does not apply that explicit requireNonNull. Thus the test name/display name and any interpretation that this proves production-constructor null rejection are inaccurate. The current report is correct about which overload it calls, but its description must not be generalized to the Spring-selected constructor.

This is nonblocking for the two specifically hardened GB-05A services: TransactionService constructors are unchanged, Spring requires its personal enqueue parameter, and existing legacy read/write tests still pass. Those tests directly exercise the two-argument compatibility overload; behavior of four/five-argument delegation is source-inspected, not separately asserted. Minimal follow-up: rename the six-argument test to describe its actual contract; separately test missing required bean in a production wiring context if claiming production fail-fast behavior. Do not change compatibility overload semantics or add a production null policy silently just to make the title true.

## 5. Release-security inventory — separate from scoped acceptance

**Mandatory pre-existing release blocker:** current `SecurityConfig.java:69` disables CSRF globally while browser session-cookie authentication remains supported. Byte preservation proves GB-05A did not introduce it; it does not make it release-safe. SameSite=Lax and CORS are additional controls, not proof that the application no longer needs CSRF protection. No exploit or deployment behavior was tested here.

Accepted checkpoint SecurityConfig has an actual unsafe-method matcher and exempts only requests marked bearer-authenticated by RequestAuthenticationFilter. Its committed implementation is different from the commented-out temporary `request -> false` matcher in the working file. **Uncommenting that temporary block would still bypass CSRF validation.** Restore the accepted functional matcher or implement an explicitly approved equivalent; do not blindly uncomment the nearby block. No restoration or edits were performed during review.

| Observation | Classification / verified scope |
|---|---|
| `/h2-console/**` permitAll | Configuration-dependent risk; postgres profile explicitly disables H2 console. PermitAll alone does not prove a live console exists. Keep disabled in release. |
| Swagger/OpenAPI permitAll and try-it-out enabled | Pre-existing exposure/policy decision; try-it-out does not bypass endpoint authentication. Disable/restrict if required by release policy. |
| frameOptions disabled | Pre-existing missing header. Browser framing risk depends on rendered content and upstream CSP; no proxy/deployment inspection. |
| secure-cookie defaults false, localhost origin patterns | Configuration-dependent release risk. Require HTTPS/Secure session cookie and explicit trusted release origins; do not ship wildcard credentials-enabled origins. HttpOnly and SameSite=Lax remain set. |
| ddl-auto update in base config | Configuration-dependent schema risk. postgres profile overrides none; verify actual production profile/overrides and Flyway authority before release. |
| Other token/credential controls | No GB-05A changes; credential transport/security audit beyond this inventory deferred. No claim of complete security approval. |

### Minimal separately authorized security task

1. Preserve the current working edit as evidence, then restore the accepted CSRF behavior or implement an approved release-default-on policy. A debug exception, if wanted, must be explicitly local-only and never the release default.
2. Through real filters and isolated sessions, assert cookie-authenticated unsafe request without/with wrong token returns 403 with no mutation; valid token succeeds; validated bearer requests retain intended exemption; a fake Authorization header cannot grant exemption. Include login/register/token-fetch flow and representative financial mutation.
3. Assert release profile Secure/HttpOnly/SameSite cookie behavior, trusted-origin CORS, disabled H2 console, intended docs exposure and no Hibernate schema updates. Inspect effective configuration without printing secrets.
4. Rerun the relevant security/HTTP suites on a source-matched snapshot; report this as separate release-security acceptance. Do not discard unrelated user work or activate standalone finance.

## 6. Final gate

**GB-05A: PASS.** Mandatory guard/enqueue bypasses in the two named services are closed; meaningful legacy assertions execute; original source-matched 151/151 evidence is recovered and verified. The constructor-test naming/coverage caveat is recorded above, not hidden by the total.

Full GB-05 release acceptance is still open: CSRF remediation, effective release configuration, migration/restore rehearsal, mirror/dependency checks and query/lock-scale evidence remain separately authorized work. No claim of GB-05B/C completion or production readiness.

Review only: added this report and compact evidence; no application-source, permanent-test, migration, frontend or SecurityConfig edits, no new tests executed, no commit/push/public activation. Stop at the human approval gate.
