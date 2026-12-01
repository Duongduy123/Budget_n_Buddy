# FDI-CLEAN-01-R — API-only runtime and final T01 acceptance

**2026-12-01, Asia/Saigon — PASS (scoped) for FDI-CLEAN-01 and final T01 closure. Local checkpoint recommended, subject to human approval.** No mandatory scoped blocker remains. R1-M is resolved by removal of its defective runtime path, not by claiming the test fake was repaired.

## Scope and source identity

Reviewed the CLEAN-01 implementation report, current source, retained CLEAN-01 evidence and test migrations against the prior T01-R.1 review. Reused the accepted T01 production findings and their limitations. No complete FDI or FE-SEC review was repeated.

HEAD remains `b432838a3bd0878292305add572b078bf8c8b2f3`, branch `refactor/duy/theme`. T01, T01.1 and CLEAN-01 are uncommitted in the same worktree. The current tracked diff is cumulative: 39 files, +1288/-1634; it is not a standalone CLEAN-01 diff. Earlier uncommitted source cannot be reconstructed as a separate historical checkout. Prior hashes, source descriptions, current source and the baseline diff establish the cleanup boundary.

Independently hashed all **45/45** current entries in `docs/evidence/FDI/CLEAN-01/source-sha256-at-execution.txt`: zero mismatches. The retained post-run check also records zero mismatches. Deleted runtime files are absent and listed in retained status. Compared the previous T01.1 manifest separately to distinguish unchanged accepted behavior from inputs requiring the new evidence.

## Runtime acceptance

| Requirement | Disposition and inspected source |
|---|---|
| Real production startup | **PASS.** `lib/main.dart:6–15` unconditionally runs `const BudgetBuddyApp()`. `lib/app.dart:135–162` defaults to ApiAuthRepo, ApiCategoryRepo, ApiTransactionRepo, ApiBudgetRepo, ApiAiParserService, ApiNotificationRepo, ApiTripRepo, ApiTemplateRepo, ApiWalletRepo and ApiBuddyRepo using the API client. Constructor injection remains a test seam; main injects no alternative implementation. |
| Obsolete selection and implementations | **PASS.** USE_MOCK, isDemo, runtime MockAuthRepo selection and the eight runtime mock repository files are removed. MockData is removed from lib; MockAiParserService is removed from the production parser module. No lib import/export reaches test/support. Searches find no runtime mock classes, selection flags, demo credentials or loginDemo method/call. |
| Demo authentication and fabricated fallback in cleanup scope | **PASS.** AuthRepo, ApiAuthRepo and AuthController no longer expose loginDemo. LoginPage removes its demo handler/button; app startup no longer skips restoration for demo mode. Runtime failures do not select a fake repository or parser. The parser interface and real API parser remain. This does not claim that every pre-existing hardcoded value elsewhere in the app was removed. |
| R1-M | **RESOLVED BY REMOVAL.** The defective runtime MockAuthRepo and its selectable startup path no longer exist. The fake still has simplified delayed behavior under test/support; it is not runtime reachable and does not prove production auth fencing. Re-running the retired demo-path diagnostic would not establish current runtime behavior. |
| Test-only implementations | **PASS.** Eight repositories, MockData and MockAiParserService remain under test/support. Checked retained seeded data and seven non-auth repository bodies against baseline: unchanged except imports. Auth fake retains test-only login/register/logout/profile behavior with the retired demo method removed. Mock HTTP clients, controlled preferences, held futures and production-repository regressions remain available. |

The retained production scan's four matches are comments saying “no silent mock fallback.” Its regex does **not** match every occurrence of the word “demo”; a broader independent search also finds stale auth comments and event UI disclosure strings. These are not runtime authentication selectors. For the event path, `ApiTripRepo.getEventTransactions/getMemberSummaries` (`lib/data/repos/api_trip_repo.dart:332–357`) returns API-derived lists/empty lists or throws; `EventWorkspaceController` enters its error state on ledger failure rather than substituting seeded event data. The session-local disclosure branch is retained for other injected sources. Existing identity/category/default-amount and invented-income issues outside this cleanup remain outside acceptance, as recorded by the implementation report.

## Preservation of T01 and FE-SEC

| Prior finding | Final disposition |
|---|---|
| **R1** | **CLOSED in the remaining runtime.** ApiAuthRepo still checks revision before credential/identity acceptance, serializes durable token operations and invalidates pending work at logout start without destroying cleanup credentials (`api_auth_repo.dart:31–44,49–100,135–195,215–245`). Cleanup removes its demo method; the login/register/restore/logout/profile protections remain. The controller retains stale-result fences and no indiscriminate stale-result cleanup logout. R1-M is resolved by runtime removal. |
| **R2** | **CLOSED (scope preserved).** Controller actor hiding, profile entry refusal, logout-start invalidation and remote cleanup order remain. App clear/activate wiring remains. Five financial controller files are byte-identical to the accepted T01.1 snapshot. |
| **R3** | **CLOSED (scope preserved).** Buddy controller, action model and card are byte-identical to the accepted snapshot; durable submission marker, no second dispatch and original-owner late-result handling are unchanged. |
| **R4** | **CLOSED (scope preserved).** Budget controller is byte-identical; shared progress revision, mutation fencing, confirmed-write semantics and bounded rereads remain. |
| **R5** | **CLOSED (scope preserved).** Buddy controller and controlled preferences helper are byte-identical; per-key persistence ordering and conditional expiry removal remain. |
| **FDI-006** | **CLOSED within T01 scope**, with previously stated T16/platform limitations. |
| **FDI-007** | **CLOSED within T01 scope**, with no acceptance of unrelated financial semantics. |
| **FDI-024** | **CLOSED within T01 scope**: accepted production cookie/Bearer logout behavior and honest outcomes remain; the remaining mock runtime blocker is removed. Live remote-revocation acceptance is not inferred. |

The five accepted FE-SEC files (ApiClient, ApiConstants, session test, unauthorized test and auth-persistence test) match their prior hashes and have no diff against accepted HEAD. Their tests are included in the current focused command. Accepted historical native/Chrome evidence remains historical evidence for unaffected behavior, not execution of this cleanup snapshot.

## Regression assertions and retirements

The three T01 files still contain **79 cases** (24 auth, 28 financial/lifecycle, 27 Buddy). The Buddy isolation test file is byte-identical. Auth and financial files migrate fake imports/sign-in setup and remove unused demo overrides; substantive assertions remain:

- Actual ApiAuthRepo tests hold backing-store completion, inspect durable token/client Bearer/repository identity, exercise both login response orders and stale restore failure, and verify logout uses A's captured Bearer.
- Held-logout tests assert zero new profile requests, one cleanup POST, closed financial entry and the real profile control's disabled/no-dialog behavior.
- Buddy tests restore submitted actions and attempt execution again, count dispatches, refuse dispatch after failed marker persistence, and inspect durable save/remove ordering. Budget tests retain competing progress completions and bounded reread assertions.

Inspected all tracked test migration diffs. They repoint imports, inject wallet/template fakes explicitly and replace demo-button interaction with seeded login through the real AuthController. `test/support/test_session.dart` changes setup rather than application authentication behavior. Existing downstream UI and lifecycle assertions remain.

Only retired functionality changes its expected behavior: the login recipe now asserts the demo button is absent; the old implicit mock-auth-to-mock-trip wiring assertion is replaced by checking that all seven uninjected repository providers are the real API implementations (`test/trip_api_test.dart:997–1016`). The existing ApiClient-to-ApiTripRepo wiring test remains. No meaningful production security or account-isolation regression was retired.

## Verified execution evidence

Evidence root: `docs/evidence/FDI/CLEAN-01/`. Inspected exact commands, unfiltered stdout/stderr, source manifest/recheck and separate direct exit files. Recorded window: **2026-12-01 08:07:37–08:08:30 UTC / 15:07:37–15:08:30 +07:00**.

| Command/evidence | Verified result |
|---|---|
| Affected `flutter test --no-pub --reporter expanded` command, 19 explicitly named files in commands.txt | **295 passed**, terminal `+295: All tests passed!`, direct **exit=0**. Adds activity_luminous_test.dart to the prior 18-file command. |
| `flutter analyze` | **No issues found**, direct **exit=0**. |
| Separate persistent_header_test.dart + unit_test.dart command | **41 passed / 3 failed**, direct **exit=1**. Same named baseline failures: Personal Finance fixed header (`Bad state: No element`), 1280x800 proportions (`50.704374216513784` versus `<50`) and seeded dashboard totals (`0` versus `>0`). Assertions remain; no suppression or unrelated repair. |
| Production scan | Four comment matches, direct **exit=0** meaning matches found. Independently inspected broader search results and reachability; grep alone is not runtime proof. |
| Input integrity | **45 current manifest entries match**. Five FE-SEC entries additionally verified through the previous manifest; relevant unchanged T01 sources reused by exact hash. |

These are independently inspected retained executions, not reviewer reruns. Existing baseline comparison remains qualified as in the prior report: matching failure names/output support separation from this scoped change, not a complete historical baseline hash attestation or proof of date causality. No full-suite pass is claimed.

**Additional reviewer executions:** read-only source/diff/search/hash checks only. No test, browser, build, backend or Docker execution was needed to resolve a remaining uncertainty. No implementation/permanent-test change, Git mutation, commit or push occurred. Only review documentation was written.

## Limitations and acceptance gate

This is source and focused automated acceptance of the API-only selection/removal and T01 lifecycle protections. No live backend availability, API-only end-to-end login/logout/reload, platform packaging, browser visuals, remote revocation or general financial correctness was established. Previous cookie-runtime, intermediate-history, storage-failure and T16 unknown-outcome recovery limits remain. Simplified test fakes must not be mistaken for production authentication implementations or used alone to prove repository fencing. No new scoped implementation defect was identified.

**Combined verdict: PASS (scoped), FDI-CLEAN-01 accepted and final T01 closure accepted. R1–R5 closed in scope; R1-M resolved by removal; FDI-006/007/024 closed within T01 scope. Recommend a local checkpoint for human approval. This recommendation performs no commit, push or next-milestone execution. Stop at the combined acceptance gate.**
