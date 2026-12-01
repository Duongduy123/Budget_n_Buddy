# FDI-02 / T01-P — Account isolation: implementation-readiness report

Written for the Human Owner and Sol (reviewer). Preparation only: **no source, test, Git or backend action was taken and no test was run.** Method: read-only inspection of the files named below at the accepted checkpoint.

**Recommendation: READY**, as three independently reviewable slices (S1 → S2 → S3), after the Owner answers four small decisions (§8). No ApiClient change is required.

## 1. Updated baseline

| Item | Observed |
|---|---|
| Repository / branch / HEAD | `fe` / `refactor/duy/theme` / `b432838a3bd0878292305add572b078bf8c8b2f3` (parent `1e6cc14`) |
| Dirty state | Four untracked files only: `docs/FDI-00_DECISION_REGISTER.md`, `docs/FDI-00_REMEDIATION_PLAN.md`, `docs/FDI-00_SONNET_A_TASK_CONTRACTS.md`, `docs/FRONTEND_DATA_INTEGRITY_AUDIT.md`. No tracked changes. |
| Planning files preserved? | Present and non-empty (213 / 159 / 1328 / 1039 lines). **They are no longer where earlier checks saw them**: the three `FDI-00_*` files and the audit were at the repo root, plus a copy of the audit under `docs/`; the root copies are gone and the files now live under `docs/` (mtimes 10:24–10:48 today). I cannot prove byte equality with the earlier versions (no hash was recorded). The contracts still link to root paths (`FRONTEND_DATA_INTEGRITY_AUDIT.md`, `FDI-00_*`); those links are now stale. |
| FE-SEC | Accepted and committed; its status in the FDI-00 files ("PARTIAL / R-01 pending") is historical, not a blocker. `app.dart` and all controllers below are untouched by FE-SEC (the FE-SEC commit changed only `api_client.dart`, `api_constants.dart`, tests and docs). |

## 2. Revalidation of FDI-006 / 007 / 024 at b432838

| Finding | Still valid? | Evidence in current source |
|---|---|---|
| **FDI-006** Buddy chat/persistence crosses accounts | **Valid** | One app-lifetime `BuddyController` (`app.dart:162–166`). `int get _userId => _getUserId() ?? 1` is re-evaluated after awaits in `_saveToLocalDisk`, `_loadFromLocalDisk` and `resetSession` (`buddy_controller.dart:57–63, 248–317`). `initSession` returns early once `_isInitialized` is set, and nothing ever resets it, so B never loads B's history. `_onAuthChanged` never touches Buddy. `sendMessage`/`recommendGroupActivities`/`executeAction` mutate `_messages` after awaits with no owner check; the 20 s timer and `_processingNoticeIndex` also survive. The userId is sent in the AI request bodies (`api_buddy_repo.dart:32, 62, 120`). |
| **FDI-007** Financial caches survive logout; unordered loads | **Valid** | `app.dart` clears only categories, trips, notifications on logout. `WalletController`, `TemplateController`, `DashboardController`, `BudgetController`, `TransactionController` have no clear method, no actor and no request guard; each keeps old data while loading and on failure (e.g. `wallet_controller.dart:28–39`, `dashboard_controller.dart:26–38`). New observation: `_onAuthChanged` calls `loadWallets` and `loadTemplates` on **every** auth notification (for example after `updateProfile`), so duplicate, unordered loads already occur. Dashboard/Transaction/Budget controllers are created inline in provider `create:` callbacks (`app.dart:338–353`), so `app.dart` has no handle to clear them. |
| **FDI-024** Cookie-only logout skips the server | **Valid** | `ApiAuthRepo.logout` posts only `if (_client.authToken != null)`; `getCurrentUser` can restore a user from a browser cookie without a Bearer. |

## 3. Account-state ownership and lifecycle map

**Existing guard patterns that can be reused (no new framework):** `CategoryController`, `TripController` and `NotificationController` already have `currentUserId`, an `_activeRequestId` stale-response guard (bumped by load and `clear()`), and an immediate wipe on account change; `app.dart._onAuthChanged` already calls their `clear()`. `EventWorkspaceController` has `_requestId` but is screen-scoped. ApiClient credential generations protect HTTP only; they do not reset providers or disk writes.

| Transition | Today | Gap |
|---|---|---|
| Login / register / demo | `AuthController` sets user, `_onAuthChanged` loads categories, trips, notifications (if id changed) and always wallets and templates; pages load dashboard, budget, transactions themselves in `initState` | Old A data in unguarded controllers is visible while B loads or fails |
| Session restoration | `checkAuth()` → `getCurrentUser()` (token from SharedPreferences or browser cookie) | No sequence guard: a `checkAuth` finishing after a logout could re-authenticate. After a failed restore `AuthController.user` keeps the previous user while state is `unauthenticated`, and Buddy reads `_authController.user?.id` |
| Logout | pre-logout push unregister (≤3 s) → `repo.logout` (POST if Bearer, ≤3 s) → `_user = null` → listener clears categories/trips/notifications/push session | Wallets, templates, dashboard, budget, transactions, Buddy not cleared; cookie-only skips the POST; visible state clears only after the remote step (up to about 6 s) |
| Session expiry (401) | `ApiClient.onUnauthorized` → `_onSessionExpired` → `AuthController.logout()` (guarded only by `isAuthenticated`, which stays true during the logout) | Re-entrancy: a 401 from the logout POST itself re-enters `logout()` (pre-existing for Bearer; unverified by test). Needs an idempotent in-flight guard |
| Account switch | Only via logout then login (the login screen exists only when unauthenticated) | Same as logout/login rows |
| Pending async | Category/trip/notification loads are fenced; wallet/template/dashboard/budget/transaction loads, Buddy sends/actions/disk saves, and auth operations are not | Deferred A completions can land after B starts |
| Persistence | `buddy_session_user_<id>` in SharedPreferences, also written under `_1` when no actor; messages include `imageBase64` | Key computed after awaits; fallback user 1; chat images are persisted (observation, outside T01) |

## 4. Exact proposed allowlist

Production files (11). New test files only, so the accepted FE-SEC test files keep their hashes.

| # | File | Finding | Existing role | Required change | Focused evidence |
|---|---|---|---|---|---|
| 1 | `lib/data/repos/api_auth_repo.dart` | 024 | token/cookie auth, logout | Attempt the existing `POST /auth/logout` when a session is known (`authToken != null` **or** a restored `_currentUser`), exactly once, ≤3 s; then always clear token, user and stored token; report remote outcome | S1 tests: cookie-only, Bearer, timeout, 401, one request |
| 2 | `lib/domain/repos/auth_repo.dart` | 024 | repo interface | Only if D1 = yes: `logout` returns a small outcome enum (`confirmed / notAttempted / unverified`) defined in this file | compile + S1 tests |
| 3 | `lib/data/repos/mock_auth_repo.dart` | 024 | demo repo | Match the signature (only if D1 = yes) | demo tests unchanged |
| 4 | `lib/features/auth/presentation/controllers/auth_controller.dart` | 024, 006/007 trigger | auth state machine | Idempotent logout (one in-flight future), auth-operation sequence guard so a stale `checkAuth`/login cannot re-authenticate after logout, clear `_user` when restoration fails, expose the remote outcome. Keep the existing order: push unregister → remote logout → local clear | S1 tests |
| 5 | `lib/features/wallets/presentation/controllers/wallet_controller.dart` | 007 | wallet list | `clear()`, `_activeRequestId`, captured user id; stale completion discarded; writes invalidate older reads | S2 |
| 6 | `.../templates/.../template_controller.dart` | 007 | templates (no user id) | `clear()` + request id | S2 |
| 7 | `.../dashboard/.../dashboard_controller.dart` | 007 | summary/trend | `clear()` + request id + captured user id | S2 |
| 8 | `.../budgets/.../budget_controller.dart` | 007 | budgets/progress | same | S2 |
| 9 | `.../transactions/.../transaction_controller.dart` | 007 | list/filters | same; reset filters on clear | S2 |
| 10 | `lib/app.dart` | 006, 007 | wiring, auth listener | Promote the three inline controllers to state fields (`.value` providers, disposed in `dispose`); one `_clearAccountState()` called when not authenticated or the user id changes; Buddy actor = authenticated user id or null; call the Buddy hook | S2/S3 tests; existing widget tests still pass |
| 11 | `lib/features/ai_buddy/presentation/controllers/buddy_controller.dart` | 006 | chat + disk cache | Capture owner and an epoch before every await; compute the storage key and snapshot synchronously; discard stale completions; null owner = no load, save or send (remove fallback 1); `onAccountChanged`/`clear` cancels the timer, empties messages, resets `_isInitialized` | S3 |

New tests: `test/account_logout_test.dart` (S1), `test/account_state_isolation_test.dart` (S2), `test/buddy_account_isolation_test.dart` (S3). Existing tests expected unchanged: `buddy_controller_test` (constructor kept), `wallet_controller_test`, `auth_persistence_test`, `api_client_*`.

**Verified and deliberately not on the list:** `api_client.dart`. Under the accepted transport a Bearer-less `POST /auth/logout` is a CSRF-handled write (token bootstrap plus cookie on native; browser cookie plus header on web), so cookie-only logout needs no transport change. Category, Trip, Notification controllers (already fenced and cleared), `EventWorkspaceController` (screen-scoped), pages, and all geometry/navigation/typography files.

## 5. Implementation order and boundaries

One authorization, **three review gates** (each slice small enough to review alone):
1. **S1 — logout and auth lifecycle (FDI-024):** files 1–4.
2. **S2 — financial caches (FDI-007):** files 5–10 (`app.dart` hub and field promotion).
3. **S3 — Buddy (FDI-006):** file 11 and the one-line `app.dart` actor/hook wiring.

No authentication redesign, no T02–T22 work, no UI change. Loading/error messages may change only where the contract allows.

## 6. Focused regression matrix (to be created; none executed)

| ID | Slice | Case | Level |
|---|---|---|---|
| L1 | S1 | Cookie-only restore then logout sends exactly one `POST /auth/logout`, with CSRF, then clears | local-stub HTTP, native client |
| L2 | S1 | Bearer logout: one request; timeout ⇒ local clear completes, outcome `unverified` | stub |
| L3 | S1 | Logout POST returns 401: no recursive logout; one navigation | controller |
| L4 | S1 | `checkAuth` pending while logout runs: no re-authentication | controller |
| L5 | S1 | Existing unauthorized/session assertions unchanged | existing files |
| W1–W5 | S2 | For wallet, template, dashboard, budget, transaction: hold A's load, logout, B login, release A ⇒ B state unchanged | controller |
| W6 | S2 | A→logout→B: nothing of A visible while B loads or fails | controller + widget |
| W7 | S2 | Same-session out-of-order loads: latest wins; a pre-write read cannot overwrite the post-write list | controller |
| B1 | S3 | Deferred A reply/disk save after B login: not added to B, not saved under B's key | controller + SharedPreferences mock |
| B2 | S3 | B opens chat: loads B's history (not skipped) | controller |
| B3 | S3 | Null actor: no request, no save under key 1 or 0 | controller |
| B4 | S3 | B's chat shows none of A's messages during load | widget |

Not claimed: any live-backend or browser result. A later cookie-only restore→logout→reload check needs an explicitly granted isolated environment.

## 7. Pre-existing items found while mapping (kept inside T01 only where listed)

In scope: logout re-entrancy (L3), stale `AuthController.user` after failed restore (file 4), unordered duplicate loads (S2 guards). **Out of scope, reported only:** chat `imageBase64` is persisted to SharedPreferences; an existing `buddy_session_user_1` entry cannot be attributed to a real account; the `AuthController.updateProfile` notification re-triggering loads is only made harmless, not removed.

## 8. Decisions for the Owner

| ID | Question | Recommendation |
|---|---|---|
| D1 | Expose the remote logout outcome by changing `AuthRepo.logout` to return an enum (touches files 2–3)? | Yes, a three-value enum; no UI change |
| D2 | After logout, keep A's Buddy history on disk under A's key, or delete it? | Keep (isolated per account; the contract forbids blind deletion of per-account recoverable state); revisit privacy separately |
| D3 | Visible-state clearing timing: keep today's order (clear after the remote step, up to about 6 s) or clear first? | Keep today's order (a stated constraint); the window is bounded and documented |
| D4 | Promote the three inline controllers to `app.dart` fields? | Yes; smallest change within the Provider architecture |

## 9. Unresolved dependencies

None blocking. Needs only the Owner's approval of this allowlist and D1–D4, and a fresh HEAD/dirty-state freeze at dispatch. The contract file links should be corrected to the `docs/` paths when convenient.

**READY. Stopping for Human Owner approval of the exact scope.**
