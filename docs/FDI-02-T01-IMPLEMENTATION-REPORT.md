# FDI-02 / T01 — Account-scoped state, Buddy persistence and logout: implementation report

Written for Sol A (combined independent review) and the Human Owner.

**Candidate verdict: PASS (scoped) for FDI-006, FDI-007 and FDI-024 at source and focused-test level.** Not claimed: live backend, browser/cookie-only end-to-end, page-level widget checks of Buddy, or any other FDI task. Nothing is committed or pushed.

- Accepted starting checkpoint: `b432838a3bd0878292305add572b078bf8c8b2f3` (branch `refactor/duy/theme`). Dirty state at task start: only the four untracked FDI planning/audit files under `docs/`.
- Authorization: `docs/FDI-02-T01-READINESS-REPORT.md` section 4 (11 production files, 3 new tests); S1, S2, S3 executed in order.
- Evidence: `docs/evidence/FDI/T01/` (hashes taken before the run and re-verified after, commands, unfiltered output, direct exit statuses).

## Approved decisions (recorded)

| ID | Decision | Implemented as |
|---|---|---|
| D1 | Three-value remote logout outcome, no UI redesign | `LogoutRemoteOutcome { confirmed, notAttempted, unverified }` returned by `AuthRepo.logout`; `AuthController.lastLogoutOutcome` |
| D2 | Keep Buddy history on disk under the correct account key; never import ambiguous legacy fallback-user history | Key `buddy_session_user_<id>` kept. Saved payloads now carry `ownerId`; a payload without a matching owner (all legacy ones) is never loaded |
| D3 | Keep push-unregister -> remote logout -> local cleanup; mark logout in progress at once, block new actions, invalidate pending operations; no reentrancy, no stale restoration | `isLoggingOut`; `isAuthenticated` is false from the start of logout; one shared logout run; account-scoped state cleared at that moment; notification data and the push session cleared only at the end, because the remote logout needs the device token |
| D4 | Promote the three inline controllers to `app.dart` fields | Dashboard, Transaction, Budget controllers are state fields, `.value` providers, disposed |

## Exact changed files

Production (11, matches the allowlist; `api_client.dart` and every accepted FE-SEC file untouched; diffstat in the evidence folder: 737 insertions, 203 deletions):
`lib/app.dart`, `lib/data/repos/api_auth_repo.dart`, `lib/data/repos/mock_auth_repo.dart`, `lib/domain/repos/auth_repo.dart`, `lib/features/auth/presentation/controllers/auth_controller.dart`, `lib/features/wallets/presentation/controllers/wallet_controller.dart`, `lib/features/templates/presentation/controllers/template_controller.dart`, `lib/features/dashboard/presentation/controllers/dashboard_controller.dart`, `lib/features/budgets/presentation/controllers/budget_controller.dart`, `lib/features/transactions/presentation/controllers/transaction_controller.dart`, `lib/features/ai_buddy/presentation/controllers/buddy_controller.dart`.

New tests (3): `test/account_logout_test.dart` (15), `test/account_state_isolation_test.dart` (16), `test/buddy_account_isolation_test.dart` (13).

Documentation: this report; `docs/evidence/FDI/T01/`; corrected links and dated notes in `docs/FDI-00_SONNET_A_TASK_CONTRACTS.md` (links to `backend-reference/…`, "root audit" wording, FE-SEC accepted at `b432838`) and `docs/FDI-00_REMEDIATION_PLAN.md` (dated note). Original text and the audit are otherwise unchanged. No test double outside the three allowed files needed an update for the `AuthRepo` change (compiler and analyzer confirmed).

## S1 — logout and authentication lifecycle (FDI-024)

- `ApiAuthRepo.logout`: a session is known when a Bearer is held **or** a user was restored (cookie-only). It sends the existing `POST /auth/logout` exactly once, bounded to 3 s, then always clears token, user and stored token. 2xx is `confirmed`; timeout, network error, 401/403/5xx are `unverified`; no session is `notAttempted`. Revocation is never claimed otherwise. The accepted transport already adds the CSRF token and cookie for a Bearer-less POST, so `ApiClient` is unchanged.
- `AuthController`: idempotent logout (a second call returns the same run, one remote request); marks logout in progress first and notifies; guarantees local cleanup even if the remote step throws; a sequence number makes every earlier restore/login/register/demo stale once logout starts or a newer operation begins. A stale success revokes and clears the credentials it left in the repository (only when nothing newer is running and nobody is signed in). A failed restore or login clears the previous user. A profile update completing after logout cannot revive the user. New auth operations are refused while logging out.
- The 401-from-logout re-entrancy is closed (the session-expiry hook is blocked because `isAuthenticated` is false during logout).

## S2 — account-scoped financial state (FDI-007)

- Wallet, Template, Dashboard, Budget, Transaction controllers each got: an owner id, an account epoch bumped by `clear()` (so every pending read and write of the old account is ignored), a latest-read-wins sequence, immediate wipe on an owner change, and (budget, transaction, template) a write counter: a read that started before a local mutation is **re-read once or twice with another GET** instead of overwriting the newer state; it is never a write replay. A write that finishes after the account changed is reported to its caller but does not edit or reload the new account. Wallet writes still reload afterwards, now only into the same account.
- `app.dart`: one `_clearAccountState()` (wallet, template, dashboard, budget, transaction, Buddy, categories, trips) runs when logout starts or the account changes; an account switch without logout clears first; repeated notifications for the same account no longer reload wallets/templates (`currentUserId` checks). Category, trip and notification controllers keep their existing guards; verified still integrated (notifications and the push session are cleared at the end of logout as before).

## S3 — Buddy (FDI-006)

- Explicit owner and epoch; the actor is the authenticated user id or null (stale or fallback users are never used; `?? 1` is gone).
- Every operation (send, group recommend, action, load, save, reset) captures owner and epoch before its first await. The storage key and JSON payload are computed synchronously, so a save can only go to the account that produced it. Stale replies, failures, timers and disk loads are dropped.
- On an account change the previous conversation is saved under its own key, memory is reset immediately, the timer and pending index are cleared and `_isInitialized` is reset, so the next account loads its own history. A null actor loads, sends, saves and executes nothing. If the wiring ever forgot to notify, the next operation re-reads the actor and switches state itself.

## Closure evidence

| Finding | Source locations | Focused evidence | Level |
|---|---|---|---|
| **FDI-024** | `api_auth_repo.dart` logout; `auth_controller.dart` `_performLogout` | Cookie-only logout: 1 Bearer-less POST with CSRF; Bearer logout: 1 POST, no CSRF fetch; no session: no request; 5xx and 3 s timeout: `unverified`, credentials cleared, no replay; 401 does not recurse; push hook runs before remote step; stale restore/login/profile cannot revive the account (15 tests, `account_logout_test.dart`) | Mock HTTP client / fakes. **Not** a real browser cookie-only restore, logout, reload check |
| **FDI-007** | five controllers; `app.dart` `_clearAccountState`, `_onAuthChanged` | Held-future tests per controller (A completes after logout/B login in both orders; B failure shows no A data, observed on every notification; same-session out-of-order reads; pre-mutation reads re-read, not applied; writes after logout; filters reset) and one app-level test through `BudgetBuddyApp`: demo login loads data, same-account notification does not reload, logout empties every controller (16 tests) | Controller and app-wiring level, mock repos |
| **FDI-006** | `buddy_controller.dart`; `app.dart` actor wiring | A reply/failure/action after B login dropped, not saved under B, A history kept under A's key; B gets own history; A restored on return; slow A disk load cannot fill B; null actor sends/saves nothing and writes no key; legacy ownerless history ignored; timer notice never reaches B; self-healing actor sync (13 tests) | Controller level with mocked SharedPreferences. The "B's chat shows nothing of A" criterion is checked on controller state, not by rendering the chat page |

Results: affected regression suite (3 new files, the three FE-SEC tests, 12 other existing test files covering Buddy, wallets, notifications, categories, trips, templates, app widgets): **251 passed, exit 0**. `flutter analyze`: no issues, exit 0. `test/persistent_header_test.dart`: 24 passed, 2 failed, exit 1; both failures are the pre-existing baseline failures (Personal Finance fixed header; 1280x800 proportions), unchanged names; not T01 regressions. The accepted FE-SEC test files kept their hashes. Full suite, live backend and browser were not run.

## Remaining limitations

- A Buddy action that completes after an account switch ran on the server but is not recorded in the first account's saved history (the executed flag is lost), and an AI reply arriving after a switch is dropped. Idempotency or recovery of such actions belongs with the later financial-journal tasks.
- Notification data and the push session are cleared at the end of logout, not at its start (bounded by the 3 s plus 3 s hooks), to keep the device token available; account-scoped financial state and Buddy clear immediately.
- Buddy history still persists chat images in SharedPreferences (unchanged; outside T01). Old same-day history written before this change is not restored for any account.
- Remote revocation is reported honestly but not independently verified; no live or browser run exists for cookie-only logout and reload.
- Dependence on `currentUserId` to avoid duplicate loads means a failed first wallet/template load is retried by page-level loads, not by repeated auth notifications.
- `isAuthenticated` is now false during logout; pages observed in the tests behave, but no visual comparison was performed (no UI change was made).
- The two baseline `persistent_header_test` failures and the third baseline failure (`unit_test.dart`) remain; date dependence is an unconfirmed hypothesis.

## Not done (by scope)

No `api_client.dart` change, backend change, Docker operation, T02-T22 work, UI/geometry change, commit or push.
