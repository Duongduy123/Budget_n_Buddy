# FDI-CLEAN-01 — Remove the mock runtime architecture: implementation report

Written for Sol A (combined independent closure review) and the Human Owner.

**Candidate verdict: PASS (scoped).** The application runtime is API-only; the R1-M defective path no longer exists in `lib/`. Nothing is committed or pushed. T01/T01.1 changes are preserved underneath (baseline `b432838`).

Results: affected tests **295 passed, exit 0**; `flutter analyze` **no issues, exit 0**; production scan: only 4 doc comments ("no silent mock fallback"). `persistent_header_test.dart` + `unit_test.dart` show exactly the 3 known baseline failures (41 passed / 3 failed). Full suite, live and browser runs not executed. Evidence: `docs/evidence/FDI/CLEAN-01/`.

## 1. Runtime mock inventory and classification

| Item | Where | Classification | Action |
|---|---|---|---|
| `USE_MOCK` flag and mock bootstrap | `lib/main.dart` | REMOVE_RUNTIME_MOCK | `main()` now only runs `const BudgetBuddyApp()` |
| Demo selection (`isDemo`, `authRepo is MockAuthRepo`, per-repo ternaries, skipped `checkAuth`) | `lib/app.dart` | REMOVE_RUNTIME_MOCK | Removed; real API repos always; `checkAuth` always runs |
| `MockAuthRepo` | `lib/data/repos/` | REMOVE_RUNTIME_MOCK (the R1-M defect) | Moved to `test/support/` as a test-only fake |
| `MockBudgetRepo`, `MockCategoryRepo`, `MockNotificationRepo`, `MockTemplateRepo`, `MockTransactionRepo`, `MockTripRepo`, `MockWalletRepo` | `lib/data/repos/` | REMOVE_RUNTIME_MOCK | Moved to `test/support/` |
| `MockData` (seeded users, transactions, budgets, trips, templates) | `lib/core/mock_data.dart` | REMOVE_RUNTIME_MOCK | Moved to `test/support/` |
| `MockAiParserService` (fabricated parse results) | `lib/core/services/ai_parser_service.dart` | REMOVE_RUNTIME_MOCK | Moved to `test/support/mock_ai_parser_service.dart`; the interface and `ParsedExpenseCandidate` stay |
| Demo login chain: `AuthRepo.loginDemo`, `ApiAuthRepo.loginDemo` (shared `demo@budgetbuddy.vn` / `demo123`), `AuthController.loginDemo`, login-page `_onDemo` and the "Dùng thử ứng dụng · Demo" button | auth layers, `login_page.dart` | REMOVE_RUNTIME_MOCK | Removed (no legitimate caller remains) |
| `AppConstants.demoUserId/Email/Name` | `app_constants.dart` | REMOVE_RUNTIME_MOCK (no users) | Removed |
| Comments naming a "mock / session-local mode" | `trip_repo.dart`, `event_workspace_controller.dart`, `trip_detail_page.dart` | cosmetic | Reworded; the capability logic is unchanged |
| `Api*Repo`, `ApiAiParserService`, `ApiClient`, `ApiAuthRepo` | `lib/` | PRESERVE_REAL_IMPLEMENTATION | Unchanged except removal of `ApiAuthRepo.loginDemo` |
| `MockHttpClient` / `http.testing.MockClient` stubs, controlled prefs store, fakes inside tests | `test/` | PRESERVE_TEST_ONLY | Kept |
| Hardcoded values in real code: wallet `userId ?? 1`, template `categoryId ?? 1`, budget default text `'5000000'`, dashboard `month ?? 1`, invented income history (FDI-008) | various | OUT_OF_SCOPE_DATA_INTEGRITY_FINDING | Not changed (see section 6) |

## 2. Removed files and dependencies

Deleted from `lib/` (9): `core/mock_data.dart`, `data/repos/mock_{auth,budget,category,notification,template,transaction,trip,wallet}_repo.dart`. No package dependency was added or removed (`pubspec.yaml` untouched). Edited production files: `main.dart`, `app.dart`, `auth_repo.dart`, `api_auth_repo.dart`, `auth_controller.dart`, `login_page.dart` (the demo button and its spacer only, no other layout change), `app_constants.dart`, `ai_parser_service.dart`, three comments. `BudgetBuddyApp` gained one injection parameter, `walletRepo`, matching the existing `categoryRepo`/`tripRepo`/... test seams; it defaults to `ApiWalletRepo`.

## 3. Test-only implementations, migrations and retirements

- **Retained as test-only (moved, content unchanged apart from imports):** the 8 mock repos, `MockData`, `MockAiParserService` in `test/support/`; the demo `loginDemo` method of the fake auth repo was dropped. New `test/support/test_session.dart` provides `signInSeededUser`, which signs the seeded fake account in through the real `AuthController.login`.
- **Migrated:** 12 test files re-pointed their imports to `test/support/`; 19 demo-button taps (11 in `widget_test`, 4 in `activity_luminous_test`, one each in `event_expense_entry`, `event_workspace`, `p3_final_06a`, `persistent_header`) now call `signInSeededUser`, keeping all their assertions. `isDemo: true` was replaced by explicit `walletRepo`/`templateRepo` fakes. T01 tests: `loginDemo` calls became `auth.login(seeded...)`; fake `loginDemo` overrides removed.
- **Retired/changed with justification:**
  1. `trip_api_test` "MockAuthRepo activates MockTripRepo in Demo Mode" asserted removed demo wiring; replaced by "every repository not injected by the test is the real API implementation" (Trip, Template, Wallet, Notification, Category, Budget, Transaction are `Api*`) — this is the application-bootstrap API-only assertion. The existing "ApiMode activates ApiTripRepo" test is kept and now runs without wallet/template fakes.
  2. `activity_luminous_test` asserted the demo button was present; it now asserts it is absent.
- No other assertion was weakened or deleted. Formatting was applied only to explicitly edited production files; existing test files were not reformatted.

## 4. Final API-only runtime wiring

`main()` -> `BudgetBuddyApp()` -> `ApiClient` -> `ApiAuthRepo`, `ApiCategoryRepo`, `ApiTransactionRepo`, `ApiBudgetRepo`, `ApiNotificationRepo`, `ApiTripRepo`, `ApiTemplateRepo`, `ApiWalletRepo`, `ApiAiParserService`, `ApiBuddyRepo`. The constructor parameters remain only as dependency-injection seams used by tests. Startup always calls `checkAuth()`; a failing backend yields the existing unauthenticated or error states, never fabricated data.

## 5. R1-M disposition and preserved safeguards

- **R1-M: proposed RESOLVED_BY_REMOVAL, pending independent review.** `lib/` contains no `MockAuthRepo`, no `USE_MOCK`, no `loginDemo`, no demo credentials; a production scan returns only the four "no silent mock fallback" comments. The only remaining sign-in is `AuthController.login/register/checkAuth` over `ApiAuthRepo`. The test-only fake keeps its old behavior and is not reachable from `lib/`.
- **Preserved, with tests passing:** R1 repository fence and ordered token storage, R2 logout barrier and closed controllers, R3 submitted-action state, R4 progress arbitration, R5 ordered Buddy persistence (all T01/T01.1 suites in the 295). `api_client.dart`, `api_constants.dart` and the FE-SEC test files are untouched (FE-SEC session/unauthorized/persistence tests pass).
- T01 documentation updated: addendum in `docs/FDI-02-T01.1-REMEDIATION-REPORT.md`.

## 6. Remaining FDI findings (not addressed here)

Everything outside T01 stays open, including: the hardcoded or fabricated values listed in section 1 as out of scope (FDI-008 income history and the `'5000000'` budget default, `userId ?? 1`, `categoryId ?? 1`), the three baseline test failures (date dependence unconfirmed), and T02-T22. Not verified: the post-removal app against a live backend, and the login page visually (only the demo button was removed; existing widget tests pass).

## 7. Notes and limits

- The T01.1 evidence manifest no longer matches the tree for files this task changed; `docs/evidence/FDI/CLEAN-01/source-sha256-at-execution.txt` is the current manifest.
- Deleted files appear in `git status` as deleted and the moved copies as untracked under `test/support/`; nothing was staged.

Stop for the combined independent closure review.
