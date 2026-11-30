# GB-03 cross-account execution handoff

> **STATUS UPDATE (GB-05SG): GB-05S/GB-05S.1 ACCEPTED (independent PASS, `GB-05S-REVIEW-REPORT.md` §7) and checkpointed locally as `feat(security): enforce release configuration and safe compose integration`. Layer 2 accepted; Layer 3, GB-05B, GB-05C, GB-06 pending. Frontend live integration (FE-SEC-01) remains pending.**
>
> **Earlier (superseded): CSRF restored, release profile, Compose layer 2 implemented and smoke-tested; awaiting independent review (`GB-05S-IMPLEMENTATION-REPORT.md`). Not accepted yet; GB-05B/C and GB-06 pending.**
>
> **Earlier: (GB-05AG): GB-05A ACCEPTED (independent PASS, `GB-05A-REVIEW-REPORT.md`; 151/151, 273-file manifest) and checkpointed locally as `refactor(groups): harden financial dependencies and regression coverage`. Consolidated report documentation: `docs/report-reference/README.md`. Pending, not implemented: GB-05S (release security, incl. the uncommitted SecurityConfig CSRF disablement, which is NOT accepted architecture), GB-05B (migration/restore, mirror consistency, pg_depend), GB-05C (measured query/lock costs), GB-06. Public standalone finance stays OFF.**
>
> **Earlier: (GB-04G): GB-04 ACCEPTED after independent review PASS (`GB-04-REVIEW-REPORT.md`) and checkpointed locally as `feat(groups): generalize budget evaluation and alert lifecycle` (parent `95ff82f`). Next: GB-05, separately authorized. Public standalone finance stays OFF. The tested snapshot (manifest SHA256 `27ee1b38d5fb7954ddaeb2beff2ef7ad196122f1a2823d4f63271ad1dc4a8352`, 272 files) contained the unrelated uncommitted `SecurityConfig.java` modification (SHA256 `9d8d49ed…b177`); the accepted commit excludes it.**
>
> **Earlier status: GB-03R decided — RETAIN `transactions.trip_id` (see `GB-03R-ARCHITECTURE-REVIEW.md`). GB-04 implementation candidate is complete and awaits independent review (`GB-04-IMPLEMENTATION-REPORT.md`); it is uncommitted. Next after GB-04 acceptance: GB-05 (separately authorized).**
>
> **STATUS UPDATE 2026-11-30 — GB-03 and GB-03.1 ACCEPTED.** Independent closure PASS: `GB-03-REVIEW-REPORT.md` section 16. Accepted by the Product Owner; checkpointed as local commit `feat(groups): generalize allocation and settlement engine` on `feat/ai-interface` (parent `90af7f12`). Migration V18 is accepted and frozen. Evidence: `evidence/GB-03/` (77/77 PASS; manifest SHA256 `e03e7ac6379b9f90ad3b6d05caf5b5f49e361adce47e652a6e18e7b189fd8ac1`). **Next task: GB-03R, which requires separate authorization.** GB-04 and public standalone activation are not authorized; standalone finance remains OFF. The unrelated `SecurityConfig.java` change is deliberately not part of this checkpoint. The text below is the historical pre-acceptance handoff.

Prepared 2026-11-30, Asia/Saigon. **Execution-contract blocker RESOLVED: complete approved 17-section GB-03-TASK-CONTRACT.md supplied; implementation authorized by RESUME GB-03.** This document requires no conversation history or account memory. Repository documents are authoritative. Preparation is documentation-only; GB-03 implementation is in progress; see GB-03-IMPLEMENTATION-REPORT.md for the final candidate status.

## A. Project context

Budget&Buddy manages personal/shared expenses, wallets, financial reports, budgets, obligations, transfers/settlements and AI assistance. Backend: Java 17, Spring Boot 3.3.5, Spring Security, JPA/Hibernate plus JDBC, PostgreSQL, Flyway and Maven. Tests use JUnit/Spring/MockMvc and real isolated PostgreSQL. Existing Flutter frontend has a separate implementation phase.

GroupBudget is the canonical shared financial scope. It may stand alone or be linked one-to-one to an Event. EventBudget means an Event-linked GroupBudget, not a separate financial entity. Trip/trips is the retained technical representation of Event. GB-01 added standalone metadata/management; GB-02 generalized transaction association while keeping standalone finance unavailable. GB-03 generalizes allocation, debt, settlement and financial lifecycle through the existing engine.

## B. Responsibilities

- Product Owner: business decisions, final acceptance and phase authorization.
- Astra: approved architecture and independent review.
- Sol: backend implementation, focused tests and evidence. Own HOW within approved architecture and measurable acceptance criteria; do not redesign business rules.
- Sonnet: frontend implementation.

## C. Authoritative reading order

All paths below were verified to exist. Do not repeat GB-00 or perform another full architecture audit.

1. `AGENTS.md` (and applicable scoped instructions if subsequently added).
2. `docs/group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md` v1.1: authoritative approved business rules.
3. `docs/group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md` v1.1: relevant sections 4-7 and acceptance matrix; final approval record supersedes earlier proposal wording.
4. `docs/group-budget/GROUP_BUDGET_IMPLEMENTATION_PLAN.md` v1.1: section 6 GB-03, dependencies, acceptance and phase gates. Historical status text is preserved; consult execution/approval records for current state.
5. `docs/group-budget/GB-02-REVIEW-REPORT.md`, section 10 GB-02R.1: final PASS closure. Earlier FAIL text is historical.
6. `docs/group-budget/GB-02-REMEDIATION-REPORT.md`: implementation and runtime provenance.
7. `docs/FRONTEND-BACKEND-CONTRACT.md` and `docs/FRONTEND-FINANCIAL-ACTION-CONTRACT.md`.
8. `docs/group-budget/GB-03-TASK-CONTRACT.md`: complete approved 17-section execution contract, now available.

Accepted prior checkpoint context: `docs/group-budget/GB-01-CHECKPOINT.md`, `docs/group-budget/GB-01-REVIEW-REPORT.md`. The former describes pre-commit archive handling; the commits below now exist.

## D. Invariants to preserve

- GroupBudget is canonical; Trip remains Event representation. Never fabricate a Trip for standalone groups or confuse integer group IDs with Event IDs.
- Preserve integer IDs end-to-end and exact whole-VND arithmetic. Reject fractional monetary input at HTTP boundaries.
- Transaction Trip mirrors remain required and consistent for Event-linked groups. No transactions.trip_id removal without separate approval after GB-03R investigation.
- Historical retired splits keep original provenance even after their parent expense moves. Proposal/receipt history, IDs, versions and exact bilateral consent remain intact. M3 derives split/proposal group from each row's own stored Trip, never its moved parent.
- Keep payment fingerprints/request-key replay unchanged; one shared atomic payment/wallet/notification engine. Routing and obligation versions stay separate. At most three successful installments; third clears remaining balance.
- Same-scope attach is a no-op after locks/authorization, including paid expenses. Explicit allocation edits remain distinct.
- Route-specific detach validates expected source against refreshed locked expense. Stale source: 409 FINANCIAL_SCOPE_CHANGED. Generic explicit-null detach keeps its contract.
- Association-only moves have zero wallet delta. Retire old allocations before scope mutation. Paid/applied-offset/legacy-settled expenses are immutable.
- Preserve membership-authorized reads: Event/group expense selection combines active membership/account with selected rows in one SQL statement. Former members retain only their authorized historical obligations/receipts/party proposals.
- Lock order: complete sorted user discovery -> sorted groups -> sorted Trips -> expenses/splits -> sorted wallets; revalidate discovery/actor after locks. GB-03 explicitly integrates split locking before wallets; do not introduce reverse-order late scope locks. Follow TD section 6 and existing FinancialMutationGuard.
- Public standalone finance remains OFF. GB-03 may enable it only in isolated acceptance configuration; passing tests is not public activation or deployment approval.
- Preserve AGENTS.md worker lease fencing, push semantics, credential fail-closed rules and historical migration immutability. No unrelated SecurityConfig changes.

## E. Environment and reproducible workflow

Actual workspace: `D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy`; PowerShell on Windows, Docker Desktop with Linux containers. Host Maven is not installed/required. New session may need its own Docker execution approval; do not interpret a sandbox access error as Docker being absent. Report exact failed command/error if denied.

Verified local images: `maven:3.9.6-eclipse-temurin-17`, `bb-gb01-maven-cache:latest`, `bb-gb01-maven-cache-v2:latest`, `postgres:16-alpine`. backend/Dockerfile uses Maven 3.9.6/Java 17 builder and JRE-only runtime. Existing acceptance image Java 17.0.11; observed test DB PostgreSQL 16.15. No environment redesign needed.

Dedicated container: `bb-gb01-postgres`, currently stopped. Existing isolated DB: `gb02_test`; unique Flyway fixture schemas preserve historical comparisons. Use a new GB-03 test DB/schema as appropriate. Do not run destructive tests against Compose development/production databases. Existing acceptance container `bb-gb021-acceptance` is stopped with exit 0; keep prior evidence containers, including failing independent `bb-gb02r-probe`.

Test URL variables: `BB_TEST_DB_URL` and `BB_ACCEPTANCE_DB_URL`. Payment suites also accept `BB_TEST_DB_USER` / `BB_TEST_DB_PASSWORD`; some group fixtures currently use fixed local test-only credentials in test source. Use the existing isolated test configuration; do not substitute production credentials. This handoff contains no passwords/tokens/keys. No provider authentication is needed with simulated AI/push.

Known-working command pattern from repository root (choose a fresh container name if one already exists):

```powershell
docker start bb-gb01-postgres
docker run --name bb-gb03-focused --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -w /work -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb02_test -e BB_ACCEPTANCE_DB_URL=jdbc:postgresql://localhost:5432/gb02_test bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && mvn -B -Dtest=GroupScopeRemediationPostgresTest,GroupScopeMigrationPostgresTest,MemberPaymentPostgresTest test'
```

This is an inherited working build/test pattern, not a command executed during handoff or a complete GB-03 validation plan. Select the GB-03 test DB and suites from its task contract. Build from copied `/work` source, not directly in the Windows bind mount (target file locks occurred previously). Use simulated transport/AI and disabled schedulers from test properties. Do not delete prior logs or run Maven clean against their only copy.

Copy `/work/target/surefire-reports` and `/work/src` out with docker cp. Save full logs under ignored backend/target using docker logs; distinguish accumulated failed and final runs. Produce a sorted relative-path SHA256 manifest of backend/src and compare copied tested source against the final candidate. Record exact commands, counts, environment, exceptions/skips and limitations. Stop the dedicated DB when finished if this session started it. Never treat source assertions as executed evidence.

## F. Accepted baseline and evidence

Verified branch `feat/ai-interface`; HEAD `90af7f12f695619a3fe3ac4efcc3cc4ef0d1fe5e`.

| Milestone | Local commit | State |
|---|---|---|
| GB-01 | 949cb402b078d79f5cac19d3d6eec4362d474d0a | Accepted PASS; M1/V16 |
| GB-02 | 90af7f12f695619a3fe3ac4efcc3cc4ef0d1fe5e | Accepted PASS including remediation; M2/V17; child of GB-01 |

Latest migration: `backend/src/main/resources/db/migration/V17__canonical_transaction_group_scope.sql`. No V18 exists at preparation time. No push was performed for these checkpoints; account switching on this machine retains local commits, but another clone will need their transfer separately.

Initial index empty. Initial git status contains only modified `backend/src/main/java/com/budgetbuddy/config/SecurityConfig.java`. Preserve it byte-for-byte: SHA256 `9D8D49ED46DCF33D92FB047C86E1FF30368F150F887478793ECFB297A7B0B177`. The two handoff documents are newly untracked; no commit authorized for this handoff.

Accepted latest regression: 61 tests, 0 failures/errors/skips, final run 2026-11-30 09:35:13 UTC (16:35:13 Asia/Saigon). Parsed XML and source hashes were rechecked during handoff; tests were NOT rerun. Evidence:

- `backend/target/gb021-final-reports/` final XML; `backend/target/gb021-tests.log` includes prior failures and final successful footer.
- `backend/target/gb021-tested-src/` copied tested source.
- `backend/target/gb021-source-hashes.json`, SHA256 `ac29a9282941dc8eca217627d4ba30a92b428e5a3028da09dd50ddd514afe3ee`; current backend/src matches (including intentionally excluded-from-commit SecurityConfig state).
- `docs/group-budget/GB-02-REVIEW-REPORT.md` section 10 records independent closure; `GB-02-REMEDIATION-REPORT.md` details assertions.
- `review-evidence/gb01-accepted/` protects accepted pre-GB02 ZIP/manifest outside Maven clean; checkpoint commits now also preserve history.

Ignored backend/target evidence and local Docker images/DBs are machine-local, absent from Git clones and vulnerable to cleanup. If absent in the new environment, use tracked reports as historical claims and run required new evidence; do not invent old logs or call inherited PASS a fresh execution. Git normalizes CRLF under core.autocrlf=true; worktree bytes were preserved during checkpoint creation. GB-01 has recorded pre-existing whitespace, including Markdown hard line breaks.

## G. Next task and stop conditions

GB-03 has resumed under the saved task contract. Expected M3 filename version is V18, subject to rechecking migrations/branch. Approved plan section 6 covers canonical allocation/debt/payment/offset/lifecycle integration, migration/replay equivalence, authorization, summaries and deterministic concurrency. Do not duplicate financial engines or repeat accepted architecture planning. Read its exact task contract once supplied before making changes.

Stop after implementation evidence/report for independent review and human settlement-integrity approval. Do not execute GB-03R, GB-04, public activation, production migrations, commit or deployment automatically.

## H. Accepted limitations and deferred work

No mandatory GB-02 acceptance blocker remains. Carry these explicit limits forward:

- Raw SQL hard-delete Trip can trigger the legacy SET NULL FK; permitted API uses archive. Do not claim universal DB parent-delete protection or add a hard-delete writer. Operational/release review remains required.
- Pre-existing SecurityConfig disables CSRF in the inspected checkout; separate release-security concern, preserved and excluded from milestone commits.
- Historical tests are bounded, not production-scale migration/restore rehearsals or exhaustive race proof.
- GB-03R investigates Trip mirror removal only after accepted GB-03 and separate authorization; no removal currently approved.
- GB-04 handles budget/alert integration and lifecycle/worker acceptance.
- GB-05 handles independent backend/release acceptance and restored-data/scale evidence.
- GB-06 handles frontend integration/nullable IDs, client recovery and activation compatibility. No frontend implementation in GB-03 scope unless its exact contract explicitly says otherwise.

## I. Bootstrap prompt for the new Sol session

> Read docs/group-budget/GB-03-HANDOFF.md first, then docs/group-budget/GB-03-TASK-CONTRACT.md and the canonical documents in its reading order. Verify branch/HEAD, dirty worktree, migration numbering and Docker test infrastructure. Preserve SecurityConfig and all unrelated changes. Once the exact approved GB-03 execution prompt has been pasted into the task-contract file and its implementation authorization is present, proceed directly with GB-03 within that contract; do not repeat GB-00 or a full audit. Use isolated Docker/PostgreSQL tests and retain source-matched evidence. Stop for independent review; do not automatically execute GB-03R or GB-04.

**Resume update:** the complete approved prompt is now saved in `docs/group-budget/GB-03-TASK-CONTRACT.md`. Implementation may proceed under the explicit resume authorization. Everything else needed for baseline orientation is repository-local; runtime evidence remains machine-local as disclosed above.
