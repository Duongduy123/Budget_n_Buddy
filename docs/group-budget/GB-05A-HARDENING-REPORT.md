# GB-05A — Targeted backend hardening report

Prepared 2026-11-30, Asia/Saigon. **Recommendation: PASS candidate for review** (all four named legacy failures corrected, mandatory dependencies enforced, 151/151 focused tests pass). Not accepted; nothing committed or pushed; public standalone finance OFF; no GB-05B/05C/06 work.

## 1. Starting checkpoint

Branch `feat/ai-interface`, HEAD `a68a63b` (GB-04, parent `95ff82f`); index empty. Only pre-existing dirty file: `SecurityConfig.java`, untouched (SHA256 `9d8d49ed46dcf33d92fb047c86e1ff30368f150f887478793ecfb297a7b0b177`, re-verified at the end).

## 2. Changed files

| File | Change |
|---|---|
| `alert/GroupAlertEvaluationService.java` | `FinancialMutationGuard` is now a required final constructor parameter (`Objects.requireNonNull`); setter and null-skip removed. |
| `event/GroupBudgetService.java` | Alert enqueue service is now a required constructor dependency (non-null, with the guard); the `if (alertJobs != null)` bypass and optional field injection are gone. |
| `GroupBudgetAlertIntegrationTest` | Harness builds the evaluator with a real `FinancialMutationGuard` (see 3). |
| `AlertAndNotificationPersistenceIntegrationTest`, `FlywayMigrationIntegrationTest`, `AlertEvaluationJobEnqueueIntegrationTest` | Stale fixtures/expectations (section 4). |
| `event/DebtReadModelPostgresTest`, `event/EventMemberSummaryTest` | Valid business assertions restored on current fixtures (section 5). |
| New `alert/RequiredSafetyDependenciesTest` | Fail-fast unit test. |

No migration, application behavior other than the two constructors, SecurityConfig, frontend or `trip_id` change.

## 3. Dependency hardening

- Spring wiring needed no change: both beans are unconditional `@Service`s and the constructors are the only ones, so component scanning supplies them. Full-context startup is demonstrated by every `@SpringBootTest` in the run (GroupAlertLifecycle, GroupBudgetManagement/Remediation, GroupSummaryRemediation, DebtReadModel, EventMemberSummary): all started and passed.
- Fail fast: `RequiredSafetyDependenciesTest` asserts a `NullPointerException` naming `mutationGuard`, `guard` or `alertJobs` when any is missing, and that valid wiring constructs.
- Legacy hand-wired harness now uses a **real** guard. The harness uses resource-local Hibernate transactions, so the guard is given a `DataSource` that hands out the same physical JDBC connection as the current Hibernate transaction (non-closing proxy), which avoids self-deadlock on the user/group row locks, and `inTx` marks the transaction active with `TransactionSynchronizationManager.setActualTransactionActive` because the guard requires an actual transaction. This is test-only plumbing; production code uses Spring-managed transactions.
- Preserved and re-run: lock order, archive/evaluation race tests (both orders, real PostgreSQL lock waits), enqueue atomicity and rollback, lease fencing and expiry tests (all in `GroupAlertLifecyclePostgresTest`, 9/9), plus the legacy group alert suite 17/17 now exercising the real guard.
- Not changed: `TripService`/`TransactionService` keep their optional group enqueue service (outside this task's named scope). Recommend a follow-up decision on the same fail-closed treatment.

## 4. The four legacy failures

| Method | Cause | Correction and justification |
|---|---|---|
| `FlywayMigrationIntegrationTest.testFlywayMigrateAndValidateOnIsolatedTestDb` | Expected 4 migrations / target "4" | Now expects 18 migrations / target "18" (accepted chain V1..V18). Clean/validate assertions unchanged. The hardcoded count must be bumped with each future migration. |
| `AlertAndNotificationPersistenceIntegrationTest.testValidAlertScopeCombinations` and `.testReferentialDeletionBehavior` | Fixture saved a `GroupBudgetEntity` without V16 `name`/`tag` (NOT NULL) | Fixture sets a valid name and tag `OTHER`. Scope-combination and deletion/referential assertions untouched; they now execute and pass (20/20), which also verifies the deletion assertions that were previously unreachable. |
| `AlertEvaluationJobEnqueueIntegrationTest.testProductionConstructorEnforcesNonNullEnqueueService` | Called the five-argument `TransactionService` overload expecting an NPE | Inspected the constructors: the five-, four- and two-argument overloads are documented compatibility constructors that delegate with a nullable enqueue service and fail fast **at write time** with `IllegalStateException` (already asserted by the legacy write tests in the same class); the six-argument overload requires non-null. The test's first assertion was obsolete, so it now targets the six-argument overload. The `BudgetService` assertion is unchanged and passes. I did not make the compatibility overloads throw: that would break other tests that deliberately construct read-only services. |

## 5. Bounded fixture maintenance

- `DebtReadModelPostgresTest` (6/6): the offset test used a synthetic raw payment row and a raw proposal insert (missing V18 group scope). It now uses `MemberPaymentService.pay`, `DebtOffsetService.preview/propose/resolve` and the supported flow, with the same business assertions (pending offset does not alter debt; applied offset: remaining 40000, paid 40000, offset 20000, count 1, PARTIALLY_SETTLED; summary payable/receivable 40000; expenses sum 240000). The cancellation test now uses `TransactionService.deleteTransaction` instead of a raw `UPDATE` that violated the V18 allocation-scope trigger. The unsafe `localhost:55432` default URL was removed so an unset `BB_TEST_DB_URL` fails instead of reaching a developer database. The manual-settlement test still sets `legacy_settled` directly: this models migrated historical data, not a user operation (kept, with its comment).
- `EventMemberSummaryTest` (1/1): the Mockito fixture predated the canonical SQL summary service (`financialReads` was null). Rewritten as a PostgreSQL test with the same assertions: legacy expenses (scope present, no allocations) retain paid totals, expose unallocated amounts, create no fair share, and now also assert no debt is fabricated. Legacy rows are inserted directly because that is how migrated unallocated data exists; no supported operation creates them.

## 6. Test execution

Environment: Docker `bb-gb01-maven-cache-v2` (Java 17, Maven 3.9.6, offline), disposable PostgreSQL 16 container `bb-gb04-postgres` (no host ports), databases `gb05a_test` and the legacy fixtures' disposable `budgetbuddy_testdb`; no development/production database.

| Run | Result |
|---|---|
| Before (fixtures, two files) | 7 tests: 3 errors (offset proposal raw insert, cancellation raw update, null `financialReads`) — log `backend/target/gb05a-fixtures-before.log` |
| After, 14 suites | **151 tests, 0 failures, 0 errors, 0 skips** — `backend/target/gb05a-run1.log` |

Suites: Flyway 3, RequiredSafetyDependencies 2, GroupAlertLifecycle 9, GroupBudgetAlert (legacy) 17, AlertAndNotificationPersistence 20, AlertEvaluationJobEnqueue 19, AlertEvaluationWorker 15, AlertEvaluationEngine 24, ForecastAlert 16, DebtReadModel 6, EventMemberSummary 1, GroupBudgetManagement 9, GroupBudgetRemediation 6, GroupSummaryRemediation 4. The full backend suite and the GB-03 payment/settlement suites were not rerun (the changed constructors are exercised by the full-context suites above; unaffected GB-03/GB-04 evidence is reused). Formal source-matched manifest/XML evidence was not packaged in this intermediate task; logs are local, and the source tree is what the container copied. A manifest and compact evidence can be produced at review time.

## 7. Release-security inventory (read-only; SecurityConfig not modified)

**Pre-existing SecurityConfig working-tree change (not part of any accepted commit).** Compared with the committed version: CSRF protection is replaced by `.csrf(csrf -> csrf.disable())` (the original token repository and Bearer-exemption matcher are commented out with a note "TEMPORARY local debugging ... Restore CSRF protection before deployment"); the remainder is reformatting. Effect if released: session-cookie browser users lose CSRF protection on all state-changing endpoints (login stays open, bearer tokens unaffected).

**Minimal remediation recommendation (separate task, human decision):** discard the working-tree change (restore the committed CSRF configuration) or, if local debugging needs it, gate it behind a non-production profile property that defaults to CSRF on. Verify with the existing real-filter tests and a CSRF negative test. Not done here.

Other observations (not verified against a deployment, from configuration text only):
1. Committed and working configuration permit unauthenticated `/h2-console/**`, `/v3/api-docs/**`, `/swagger-ui/**` and `/swagger-ui.html`; `springdoc` try-it-out is enabled. Recommend disabling in production.
2. `headers.frameOptions().disable()` removes clickjacking protection (committed behavior); confirm whether it is needed.
3. `budgetbuddy.security.secure-cookie` defaults to false and allowed origins default to localhost patterns; production must set both explicitly.
4. `application.properties` sets `spring.jpa.hibernate.ddl-auto=update`; the active `postgres` profile overrides it to `none`. Confirm the production profile and that Flyway is the only schema authority.
5. The GroupBudget financial endpoints rely on the standard authenticated filter chain; no new unauthenticated route was found in GB-01..04 code.
6. Token/credential handling per AGENTS.md was not re-audited here; no secret files are tracked (`.env`/service-account search of tracked files found none).

## 8. Remaining blockers and deferred work

- **Blocker for release (GB-05B/C):** the SecurityConfig CSRF disablement must be resolved before any deployment.
- GB-05 items still open: mirror consistency query and `pg_depend` inspection, migration/restore rehearsal (V15→V18 restored data), measured query and lock costs including the new per-evaluation user locks, release-security assessment beyond this inventory.
- Optional follow-ups: fail-closed enqueue in `TripService`/`TransactionService`; automate the expected migration count from the classpath instead of a literal.

## 9. Gate

PASS candidate. Stop for review before committing; no push, no GB-05B/05C/06, no activation. Working tree: the changes above, the pre-existing `SecurityConfig.java` modification, and this report.
