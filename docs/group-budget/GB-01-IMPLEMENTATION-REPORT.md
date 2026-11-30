# GB-01 implementation evidence - 2026-11-30

Verdict: PARTIAL acceptance. Implementation candidate compiles and focused suites pass; broader acceptance evidence gaps listed below remain. GB-02 is not authorized by this report.

## Baseline and scope

Branch feat/ai-interface, HEAD a1c0a3b7f1a4e3ea12c2941fc92975b5eac10a7c. Initial worktree: dirty SecurityConfig.java and untracked docs/group-budget/. SecurityConfig SHA256 preserved: 9D8D49ED46DCF33D92FB047C86E1FF30368F150F887478793ECFB297A7B0B177. No pre-change runtime baseline suite was executed; do not attribute hypothetical old failures to this change.

Canonical documents remain v1.1. Existing approval record reused. No FE changes, M2/M3, financial activation, commit, deployment or development/production DB operations.

## Implementation

New production files: event/GroupBudgetService.java, GroupBudgetController.java, GroupBudgetExceptionHandler.java, GroupBudgetTag.java, GroupFinancialCapability.java; db/migration/V16__group_budget_metadata.sql.
Existing production changes: GroupBudgetEntity adds name/tag and validation; TripService initializes Event group name and OTHER in common creation (HTTP and AI); FinancialMutationGuard locks groups between users and Trips; TransactionEntity rejects groupBudgetId at binding even if null.
New tests: GroupBudgetManagementPostgresTest, GroupMetadataMigrationPostgresTest. General FE/BE contract includes GB-01 routes, fields, retries and capability limitations.

V16 is M1. V1-V15 untouched. Metadata columns name VARCHAR(255), tag VARCHAR(32), required/check constraints. Backfill uses associated Event name or Group #id and OTHER. Ownership preflight stops on inconsistent owner/member/Trip state or closed owner of active group. No inferred tags or financial repair; audit update timestamps can advance.

Routes implemented under /api/group-budgets: POST/GET collection (default STANDALONE, EVENT_LINKED/ALL filters), GET/PATCH /{id}, PUT /{id}/budget, GET/POST members, DELETE member, POST leave, POST transfer-ownership, GET category limits, PUT/DELETE category limit, DELETE standalone archive. Group response fields: id/name/tag/ownerId/totalLimit/eventId/kind/actorRole/createdAt/updatedAt. Existing TripMemberDto is reused for Event adapters; standalone members expose equivalent fields.

Authorization: actor from authenticated request, active after mutation locks; OWNER management, active membership reads; transfer updates owner/member roles and linked Trip.createdBy atomically. Standalone scope locks all historical members plus actor/target in sorted user order, then group, rechecks discovery. Existing Event paths gain sorted group locks before Trip locks. Ownership/user locks coordinate with account closure. Linked groups delegate existing Event membership/limit/ownership operations. Group archive rejects linked scope; pre-M2 standalone has no financial association storage, and no synthetic Event is created.

Standalone finance is unavailable. Config true fails startup in GB-01. Any transaction JSON groupBudgetId is rejected rather than ignored; no transaction group column or allocation/debt/payment engine added. Limits on standalone are configuration only pending GB-04.

## Docker and commands

Host Maven absent; no global installation. Dockerfile builder is maven:3.9.6-eclipse-temurin-17, runtime JRE lacks Maven. No Maven Wrapper found. Docker server 29.9.3; PostgreSQL 16.15.
Default-context command `docker info --format '{{.ServerVersion}}'` returned `permission denied while trying to connect to the docker API at npipe:////./pipe/docker_engine` and Docker config access denied. Authorized elevated Docker invocation succeeded. No remaining Docker permission blocker.

Dedicated container created (no mounted development volume and no published ports):
```powershell
docker run -d --name bb-gb01-postgres -e POSTGRES_DB=bb_test -e POSTGRES_USER=bb_test -e POSTGRES_PASSWORD=bb_local_acceptance postgres:16-alpine
```
Only local disposable test credentials above. Databases bb_test (psql smoke), gb01_upgrade (manual V15 fixture), gb01_spring (initial tests), gb01_final (final Flyway/integration). Upgrade test creates unique gb_upgrade_* schema in gb01_final.
Initial compilation used official Maven image with backend bind mount and `mvn -B -DskipTests compile`: BUILD SUCCESS. Cached images bb-gb01-maven-cache and bb-gb01-maven-cache-v2 retain downloaded build tools/dependencies only; no app dependencies added.

Final isolated-source invocation:
```powershell
docker run --name bb-gb01-acceptance --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -w /work -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb01_final -e BB_ACCEPTANCE_DB_URL=jdbc:postgresql://localhost:5432/gb01_final bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && mvn -B -Dtest=GroupBudgetManagementPostgresTest,GroupMetadataMigrationPostgresTest,MemberPaymentPostgresTest,AiAgentWorkflowTest,GroupExpensePostgresAcceptanceTest test'
# After fixing the test exception assertion:
docker start -a bb-gb01-acceptance
```
Schedulers disabled and AI/push simulated by test properties. No provider credentials or external AI calls. Docker source copy avoids Windows bind-mount target file locks.

## Verification record

- Initial PostgreSQL suite: 34 tests, zero failures/errors/skips (6 early GB-01 tests + 28 MemberPaymentPostgresTest).
- Manual psql V1-V16 empty schema smoke passed. Manual V15 Event/OWNER fixture -> V16 passed: id=1, name Historical Event, tag OTHER, total_limit 100000 unchanged. These are SQL smoke results, not Flyway proof.
- Full isolated-source attempt: 42 tests, one failure, zero errors/skips. New rollback assertion expected raw IllegalStateException; Spring translated it. Fixed assertion to require translated exception with exact injected root cause, retaining post-rollback row count checks. Failed reports preserved in backend/target/gb01-failed-reports.
- One intermediate bind-mount rerun interrupted; another clean invocation failed deleting /app/target/classes. Not acceptance evidence. Superseded by isolated /work source-copy runs.
- Final run: BUILD SUCCESS, 42 tests, 0 failures, 0 errors, 0 skips. AiAgentWorkflowTest 4; GroupExpensePostgresAcceptanceTest 2; GroupBudgetManagementPostgresTest 7; MemberPaymentPostgresTest 28; GroupMetadataMigrationPostgresTest 1.
- Final reports: backend/target/gb01-final-reports; full container log backend/target/gb01-acceptance.log (includes earlier failed attempt plus final successful rerun). These generated files are intentionally not source-controlled; stopped containers retain /work evidence.
- Empty database Flyway V1-V16 and unique-schema Flyway V15-V16 upgrade verified. Final migration fixture checks archived and standalone fallback, Event name/tag, IDs, limit and association preservation.
- git diff --check passed. SecurityConfig hash unchanged. Only M1/V16 added, no historical migration edited.
- Dedicated test PostgreSQL container stopped after evidence collection; data retained for review, no development containers stopped.

## Independent review boundaries

Review complete dirty diff including untracked new source/tests, while excluding pre-existing SecurityConfig ownership. No historical migrations modified. Financial SQL unchanged except group lock acquisition in guard. Inspect source/API error consistency, sorted lock discovery and Event delegation, all metadata writers and rejected unknown transaction scope.

Coverage limits to report honestly: no full run of old hard-coded-port 5432 suites; no production-size restored data/performance measurements; upgrade fixture covers Event, standalone and archived metadata/ownership but not a populated financial ledger with every receipt/proposal variant; AI workflow test mocks providers/TripService, complemented by real TripService creation tests, not full provider-to-DB AI execution. HTTP tests disable filters and verify controller/service boundary; they are not a complete deployed security-filter acceptance test. No production migration/rollout rehearsal.

These remaining acceptance gaps must be considered by Astra before accepting GB-01 and authorizing GB-02. Stop at GB-01 gate.


## Additional acceptance: ownership DTO consistency (2026-11-30)

Finding: TripMemberDto stored a mutable boolean independently of role; constructor/setOwner/setRole could create contradictory DTOs. Existing fromEntity factories populated correct flags; no observed production response contradiction is claimed. Jackson's existing isOwner() getter exposes JSON owner, not isOwner. Standalone membership SQL also exposed owner only. This was a compatibility naming gap for clients reading isOwner.

Correction: remove independent DTO boolean; derive owner from authoritative membership role on each serialization. Preserve legacy JSON owner and expose additive isOwner alias with exactly the same value. Preserve constructor/setOwner signatures for Java compatibility; their boolean input cannot override role. Standalone membership list/add responses expose both aliases derived from role. No persisted flag, schema or frontend changes. Existing atomic transfer continues to keep membership OWNER, group.owner_id and linked Trip.created_by aligned.

Focused tests: HTTP membership JSON for standalone, /api/events and /api/trips after creation, member addition and ownership transfer; compare every role and both boolean aliases to actual group.owner_id, assert exactly one owner, and verify linked Trip owner. DTO regression injects contradictory constructor/setter values then changes role and verifies flags always follow role. MockMvc uses existing filter-disabled test configuration; security filter acceptance remains separately unverified.

Command: docker start bb-gb01-postgres; docker start -a bb-gb01-acceptance (container re-copies current source into /work and runs the five suites documented above). Result BUILD SUCCESS, 44 tests, 0 failures/errors/skips: management 9, migration 1, payment 28, group expenses 2, AI workflow 4. Evidence: backend/target/gb01-ownership-reports and backend/target/gb01-ownership.log. Test DB stopped afterward. SecurityConfig hash unchanged; git diff --check passes.

Additional ownership requirement: PASS for covered lifecycle/serialization. Overall GB-01 remains PARTIAL for the previously documented broader acceptance gaps; no GB-02 authorization.
