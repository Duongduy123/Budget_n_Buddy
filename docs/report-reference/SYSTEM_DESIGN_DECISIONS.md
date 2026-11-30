# System design decisions

Accepted through GB-05A. Each record states problem, solution, purpose, benefits, trade-offs, implementation references and validation evidence. Only documented rationale is recorded; where a source does not state a motivation it is marked *not documented*. Rule IDs (`BR-*`) refer to [BUSINESS_RULES_REGISTER.md](BUSINESS_RULES_REGISTER.md). Full detail lives in the linked authoritative sections.

| ID | Decision | Status |
|---|---|---|
| SD-01 | GroupBudget as the single canonical financial scope | Accepted |
| SD-02 | Retain the `transactions.trip_id` compatibility mirror | Accepted (GB-03R) |
| SD-03 | Integer identifiers end to end | Accepted |
| SD-04 | Whole-VND integer money | Accepted |
| SD-05 | One financial lock order | Accepted |
| SD-06 | Separate routing and obligation versions | Accepted |
| SD-07 | Idempotency by request key + payload fingerprint | Accepted |
| SD-08 | One canonical debt view and payment/offset engine | Accepted |
| SD-09 | Migration strategy (frozen V1, additive V17/V18) | Accepted |
| SD-10 | Historical provenance preserved on splits and proposals | Accepted |
| SD-11 | Capability flag for standalone finance | Accepted, public OFF |
| SD-12 | Alert evaluation by canonical group aggregation | Accepted (GB-04) |
| SD-13 | Durable alert jobs with transactional enqueue | Accepted (existing, extended GB-04) |
| SD-14 | Lease-fenced workers | Accepted (existing ADR) |
| SD-15 | Evaluation serialized with archive and writers | Accepted (GB-04) |
| SD-16 | Mandatory financial safety dependencies | Accepted (GB-05A) |
| SD-17 | Backend testing architecture | Accepted; layer 2 accepted (SD-19), layer 3 planned |
| SD-18 | CSRF and release-profile security | Accepted (GB-05S/05S.1) |
| SD-19 | Application-level Compose integration | Accepted (GB-05S.1) |
| SD-20 | Session-ID rotation without guaranteed CSRF-token rotation | Accepted (documented behavior) |

---

## SD-01 Canonical GroupBudget scope
- **Problem:** Shared finance (allocation, debts, payments, offsets, alerts) existed only for Events (Trips). Standalone shared budgets needed the same engine without a parallel one.
- **Solution:** `group_budgets` is the canonical scope; Trip is the Event representation. `transactions`, `event_expense_splits` and `debt_offset_proposals` carry `group_budget_id`; no synthetic Trip for standalone groups; no second ledger.
- **Purpose/rationale:** Reuse one accounting path ([TD §1](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md)); Domain GB-01..05.
- **Benefits:** One implementation of allocation, debt, payment, offset, lifecycle; Event APIs keep working.
- **Trade-offs:** Dual identity (group ID vs Event ID) must never be confused; Event adapters remain.
- **References:** V17, V18 migrations; `event/GroupFinancialController`, `GroupFinancialReadService`, `GroupFinancialLifecycle`; `transaction/TransactionService`.
- **Evidence:** GB-02/03 reviews and [GB-03 closure](../group-budget/GB-03-REVIEW-REPORT.md#16-gb-031-remediation-closure-review).
- **Limitations:** Standalone finance is test-only (SD-11).

## SD-02 Retain the transaction Trip mirror
- **Problem:** Is `transactions.trip_id` redundant now that group scope is canonical?
- **Solution:** Retain it. `trips.group_budget_id` is `NOT NULL UNIQUE` and Trips are only created with their own group, so the mirror is derivable, but removal does not simplify the API and would rewrite the lock/closure/normalizer code just accepted. New logic uses `group_budget_id`.
- **Rationale and trade-offs:** See [GB-03R §4–6](../group-budget/GB-03R-ARCHITECTURE-REVIEW.md): retained redundancy guarded by a composite FK, a CHECK and the `trg_transaction_event_mirror` trigger, versus risk and rollback cost of a V19 drop.
- **References:** V17 (`fk_transaction_trip_group`, `check_transaction_event_mirror`); `TransactionScopeNormalizer`.
- **Evidence:** Source inventory (GB-03R), mirror equality by construction and tests; performance **unverified**.
- **Limitations:** Mirror consistency query and `pg_depend` inspection deferred to GB-05B/C.

## SD-03 Integer identifiers end to end
- **Problem:** Group and Event IDs are different namespaces with the same type; JSON number precision and confusion risks.
- **Solution:** Keep INTEGER IDs in database, Java and API; Event routes keep Trip IDs, group routes use group IDs; no string IDs ([handoff §D](../group-budget/GB-03-HANDOFF.md)).
- **Rationale documented:** avoid fabricating Trips and confusing IDs. Other motivations *not documented*.
- **Benefits:** No migration of existing IDs, compatible with the existing app. **Trade-offs:** IDs are guessable; authorization must not rely on obscurity. Nullable `tripId` on transactions for standalone groups.
- **References:** `GroupFinancialController`, DTO `groupBudgetId`; [FE/BE contract GB-03](../FRONTEND-BACKEND-CONTRACT.md).
- **Evidence:** HTTP matrix tests (`GroupSummaryRemediationPostgresTest`).

## SD-04 Whole-VND integer money
- **Problem:** Floating point and fractional amounts corrupt balances.
- **Solution:** All amounts are whole VND in `BIGINT`/`long`; `WholeVndDeserializer` rejects fractions with 400; arithmetic uses `Math.addExact/subtractExact`; equal splits use deterministic remainder.
- **Benefits:** Exact sums and reconciliations (`DebtBalance` equation). **Trade-offs:** No sub-VND currencies; a second currency needs a redesign.
- **References:** `payment/WholeVndDeserializer`, `DebtBalance`, `EventExpenseAllocationService`.
- **Evidence:** fractional-input test; 100001-split test; accepted payment suites.

## SD-05 One financial lock order
- **Problem:** Concurrent payments, moves, archive, closure and alerts could deadlock or interleave.
- **Solution:** Discover scope, then lock `users → group_budgets → trips → transactions → proposals → splits → wallets` ascending; rediscover and abort if scope changed ([TD §6.2](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md)). Implemented by `FinancialMutationGuard`.
- **Purpose:** Group row serializes archive against expense/member/settlement; avoids group-lock then user-FK lock inversion.
- **Benefits:** Deterministic ordering; no new global lock. **Trade-offs:** Group-wide serialization and locking of all historical participants; cost unmeasured; guard discovery SQL is intricate.
- **Evidence:** payment-first/move-first schedules, archive/closure races (PostgreSQL lock-wait tests). Not an exhaustive proof.
- **Limitations:** Scale cost deferred (GB-05C); error mapping differs from design (D4).

## SD-06 Separate routing and obligation versions
- **Problem:** A payment must target the destination wallet the creditor currently expects, and must not be applied to a changed debt.
- **Solution:** `receiving_route_version` (user and split) and `settlement_version` (obligation) are validated independently at payment/consent time; routing changes invalidate old payments but not offset consent.
- **Benefits:** Stale clients fail safely without side effects. **Trade-offs:** Clients must carry both tokens.
- **References:** V13; `MemberPaymentService`, `DebtOffsetService`. **Evidence:** stale-destination/version tests in `MemberPaymentPostgresTest`.

## SD-07 Idempotency by key and fingerprint
- **Problem:** Retried money requests must not double-pay.
- **Solution:** Unique `(sender, request_key)` with a SHA-256 fingerprint of `debtId:recipient:fromWallet:toWallet:amount:expectedDebtVersion:expectedRoutingVersion`; replay is checked before eligibility; different payload with the same key → 409. Offset proposals replay against the stored exact plan.
- **Trade-offs:** The fingerprint string is frozen (changing it breaks replay of historical receipts); no general idempotency for expense creation ([contract table](../FRONTEND-FINANCIAL-ACTION-CONTRACT.md)).
- **Evidence:** GB-03 R2 migration fixture proves V17→V18 replay.

## SD-08 Canonical debt view and single payment/offset engine
- **Problem:** Duplicated debt calculations and JOIN multiplication risks.
- **Solution:** `group_debt_balances` (V18) pre-aggregates payments and APPLIED offsets per split before joining; `event_debt_balances` is a projection; payment/offset services are shared.
- **Benefits:** One arithmetic; Event column names preserved. **Trade-offs:** View complexity. **References:** V12, V18, `DebtQueryService`. **Evidence:** two-payment/two-offset aggregation test, row-equality across migration.

## SD-09 Migration strategy
- **Solution:** V1 is frozen ([AGENTS.md §5](../../AGENTS.md)); schema evolves by additive Flyway migrations: V16 metadata, V17 transaction scope, V18 split/proposal scope with preflight that fails closed (no silent repair); coordinated maintenance deployment, no mixed old/new writers ([TD §4.4](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md)).
- **M3 audit exception:** only `trg_event_expense_splits_audit` is disabled inside V18 to preserve `updated_at`; documented in TD §4.4.
- **Trade-offs:** No downgrade; recovery is forward fix or restore. **Evidence:** migration, rollback-on-late-failure and preflight tests. **Limitations:** restored-data rehearsal pending (GB-05B).

## SD-10 Historical provenance
- **Solution:** Splits and proposals keep their own stored Trip and group; retired splits retain original scope after a move; V18 triggers make provenance immutable. **Benefit:** receipts and consent remain verifiable. **Trade-off:** nullable `trip_id` on splits/proposals. **Evidence:** GB-03 R2 closure.

## SD-11 Capability flag
- **Solution:** `budgetbuddy.groups.standalone-financial-enabled` (default false) gates all standalone expense/allocation writes in the shared service; recovery of existing debts stays available. **Benefit:** ship code before activation. **Trade-off:** tests must enable it explicitly. **References:** `GroupFinancialCapability`, `TransactionScopeNormalizer`.

## SD-12 Alert evaluation by canonical group aggregation
- **Problem (GB-04):** The evaluator resolved spending through the Trip, so standalone groups always counted zero.
- **Solution:** `TransactionRepository.sumAmountByGroupBudgetId[GroupedByCategory]`; Event totals unchanged because Trip↔group is 1:1; Trip name for Event titles, group name for standalone.
- **Trade-offs:** Duplicate Trip-named queries remain for compatibility. **References:** `alert/GroupAlertEvaluationService`. **Evidence:** `GroupAlertLifecyclePostgresTest` (9) with negative control (6/9 fail on old logic); [GB-04 review](../group-budget/GB-04-REVIEW-REPORT.md). Discrepancy D2.

## SD-13 Durable alert jobs with transactional enqueue
- **Solution:** `group_alert_evaluation_jobs` queue; `GroupAlertEvaluationJobEnqueueService` is `MANDATORY`-propagation and upserts (coalescing, version bump) in the writer's transaction; standalone limit/category/member changes now also enqueue. **Benefit:** no lost or phantom jobs on rollback. **Trade-off:** extra upsert per mutation. **Evidence:** enqueue/rollback tests, legacy group alert suite.

## SD-14 Lease-fenced workers
- **Problem:** A delayed worker could commit stale alert effects after its lease expired ([ADR](../../ALERT_WORKER_LEASE_OWNERSHIP_DECISION.md); [AGENTS.md §1](../../AGENTS.md)).
- **Solution:** Claim in a separate transaction; evaluation and fenced acknowledgement (`locked_until` match and DB-clock expiry) commit together; failed acknowledgement rolls the evaluation back; bounded backoff on failure.
- **Evidence:** lease-reclaim and expired-lease tests; legacy worker suites. **References:** `GroupAlertJobLeaseService`, `GroupAlertEvaluationWorkerService`.

## SD-15 Evaluation serialized with archive and writers
- **Problem:** An in-flight evaluation could notify after the group was archived.
- **Solution:** `FinancialMutationGuard.forAlertEvaluation(group)` takes the same users→group→Event locks (no actor, no row locks) before reading state; archived groups are invisible (entity restriction) so the job is an acknowledged no-op.
- **Trade-offs:** Evaluation locks all participant user rows; cost unmeasured. **Evidence:** both-order lock-wait tests.

## SD-16 Mandatory financial safety dependencies
- **Problem (GB-04 review P2):** The guard on the evaluator and the enqueue service in `GroupBudgetService` were optional and silently skipped when null.
- **Solution (GB-05A):** required final constructor dependencies with `Objects.requireNonNull`; no null bypass. Legacy hand-wired harness uses a real guard on the same JDBC connection.
- **Benefit:** fail fast instead of fail open. **Trade-offs:** harness plumbing; `TripService`/`TransactionService` still treat the group enqueue service as optional (follow-up). **Evidence:** `RequiredSafetyDependenciesTest`; [GB-05A review](../group-budget/GB-05A-REVIEW-REPORT.md). Caveat D7.

## SD-17 Backend testing architecture
See [TESTING_AND_VALIDATION.md](TESTING_AND_VALIDATION.md): isolated real-PostgreSQL integration tests are the acceptance basis; unit-only mocks are insufficient for financial behavior.

---

## SD-18 CSRF and release-profile security (accepted, GB-05S.1)
- **Problem:** Browser sessions use cookies, so unsafe requests need CSRF protection; a temporary local edit had disabled it, and release defaults (insecure cookie, localhost CORS, public docs, frame options off) were unsafe.
- **Solution:** Keep the accepted CSRF configuration (token from `/api/auth/csrf`, header `X-XSRF-TOKEN`; requests authenticated by a *validated* bearer token are exempt because the flag is set only after token validation). Add a `release` profile and a startup guard (`ReleaseConfigurationGuard`, called from `SecurityConfig`) that validates the **effective** environment (including overrides) and refuses unsafe settings: structurally parsed explicit HTTPS origins only (no wildcard, local/loopback, credentials, path, query, fragment), Secure cookies, H2 console off, docs-public off, OpenAPI and Swagger disabled, `ddl-auto=none`, Flyway on (GB-05S.1); `X-Frame-Options: DENY`.
- **Benefits:** CSRF cannot be silently disabled by configuration in release; no new framework. **Trade-offs:** clients should refetch the CSRF token after register/login (token rotation is not guaranteed either way, [contract](../FRONTEND-BACKEND-CONTRACT.md)); DENY framing; OpenAPI/Swagger disabled in release.
- **References:** `config/SecurityConfig`, `common/security/RequestAuthenticationFilter`, `application-release.properties`.
- **Evidence:** security tests with negative control and the container release run ([GB-05S report §2](../group-budget/GB-05S-IMPLEMENTATION-REPORT.md)). **Limitations:** no browser, TLS or proxy verification.

## SD-19 Application-level Compose integration (accepted, GB-05S.1)
- **Problem:** Layer-1 tests never run the packaged application image, Flyway at startup, workers and HTTP together.
- **Solution:** Reuse the real Dockerfile and base Compose file with an override that isolates project, containers, image tag, volume, network, credentials and port per run (unique run id), publishes no database port and resets the developer `env_file`; a bounded HTTP smoke driver plus `run.sh`: atomic host-side lock, refusal of pre-existing resources (nothing deleted to acquire ownership), cleanup limited to this run's project and image, attested restart/recreate lifecycle, failures propagated (GB-05S.1; the first GB-05S runner used one fixed project and unsafe cleanup).
- **Trade-offs:** slower than layer 1; Compose v2.24+ needed; a run id left behind after a cleanup failure keeps its lock for manual inspection. **Evidence:** [GB-05S report §4–5](../group-budget/GB-05S-IMPLEMENTATION-REPORT.md).

## SD-20 Session-ID rotation without guaranteed CSRF-token rotation (accepted)
- **Problem:** Documentation had claimed that login/register invalidate the CSRF token; the implementation does not (the independent review observed a pre-registration token still valid with the renewed cookie).
- **Solution:** Keep behavior (`AuthController.bindHttpSession` changes the session ID and retains attributes). Document that rotation of the session ID is guaranteed, invalidation of the CSRF token is not, and clients must refetch and associate the current token with the current `SESSION` cookie after any authentication change. Public login/register require CSRF even with an `Authorization` header; the validated-bearer exemption applies to protected routes.
- **Benefits:** Contract matches code; no behavior change or new authentication rule. **Trade-offs:** If token invalidation is wanted later it is a separate, tested change that clients must tolerate. **Evidence:** `ReleaseSecurityPostgresTest`, [GB-05S review §3 F1](../group-budget/GB-05S-REVIEW-REPORT.md), [contract](../FRONTEND-BACKEND-CONTRACT.md).

### Accepted GB-05S/05S.1 operational facts (reference)
`ReleaseConfigurationGuard` validates the effective release configuration (SD-18). The Compose runner uses a per-run identity, an atomic host lock, refusal of pre-existing resources, cleanup limited to its own project, attested restart/recreate and failure-propagating lifecycle/database steps (SD-19). Limitations carried forward: no browser/TLS/proxy verification; cross-site `SameSite=Lax` untested; ownership assumes cooperating invocations on one host; early build failure may leave the lock for manual inspection; the original smoke exit status and the deleted image binary were not independently re-checkable.
