# FE-SEC-01 / FE-SEC-01.1 — Native Authentication Session Support

Branch: `refactor/duy/theme` (frontend only). Status: implementation and focused tests complete;
**live backend integration PENDING** (see §8). Not committed, not pushed.

## 1. Baseline reconciliation (FE-SEC-00 vs FE-SEC-01)

Two different frontend code bases exist on this machine; the earlier findings are both correct for their own tree.

| Tree | `ApiClient` baseline |
|---|---|
| `Budget_n_Buddy/frontend` (read-only, backend repo) | Has CSRF: `_prepareWrite()` fetches `GET /auth/csrf` only when unauthenticated and no token is cached, sends `X-XSRF-TOKEN`, keeps `_credentialGeneration`, no retry, no manual cookies (browser manages cookies). This is what FE-SEC-00 described. |
| `fe` (this repo, `refactor/duy/theme`) | **No CSRF code at all** (`git grep -i csrf HEAD -- lib test` is empty). Constructor `ApiClient({client})`; `createHttpClient()` is `http.Client()` on native and `BrowserClient()..withCredentials = true` on web. |

Consequence in `fe`: native login/register cannot work against a CSRF-enabled backend (no token, no cookie jar), and **web has the same gap for the token** (browser cookies alone are not enough). FE-SEC-01 as first delivered said web needed nothing; that was wrong about the token and is corrected below. The new web behaviour mirrors the sibling tree (token header, no manual cookies), so there is no conflict or duplication.

## 2. Retry safety (Task 1)

Backend facts (committed `SecurityConfig`, read-only): CSRF required for every non-GET/HEAD/OPTIONS/TRACE request that is not Bearer-authenticated; no custom access-denied handler, so a CSRF rejection is Spring's default bare 403. Controllers also return 403 for permission cases (`AuthController` private-profile, `GlobalExceptionHandler` forbidden body). **A CSRF 403 therefore cannot be reliably told from a business 403.**

First delivery (FE-SEC-01) retried any 403 on an unauthenticated write once. That is removed.

Current policy:
- **No automatic replay of any request.**
- Eligible for CSRF handling (token fetched + header): non-GET requests that are either `…/auth/login` or `…/auth/register` (bootstrap) or carry no Bearer. Bootstrap requests never send a Bearer header (contract: no old Bearer with a new session).
- Bearer-authenticated requests (all financial mutations): never get CSRF handling, never replayed, a 403 leaves credentials untouched.
- After a 403 on a CSRF-handled write: CSRF token and cookie jar are cleared and the error is returned unchanged; the next user-initiated attempt re-bootstraps. This is the "stale CSRF recovery" achievable without ambiguous replay.

## 3. Production client wiring (Task 2)

All production construction sites call `ApiClient()` with no arguments (`app.dart:136`, and the repository / service defaults). `app.dart` creates one client and shares it with every repository and `PushNotificationService`.

Policy: `ApiClient()` → CSRF enabled (all platforms) and manual cookie jar on native only (`!kIsWeb`). Injecting an `http.Client` keeps legacy behaviour unless `manageSession: true` is passed (existing tests rely on this). No production site injects a client, so no compatibility gap exists; the policy was kept. Pinned by tests ("production wiring policy").

## 4. Authentication-generation behaviour (Task 3)

- `setAuthToken` (login, logout, restore, 401 handling) increments a generation counter and drops the cached CSRF token; clearing the token also clears the cookie jar.
- Responses (CSRF bootstrap and the request itself) that complete under an older generation are discarded: no cookies/token stored, no `onUnauthorized`, `StateError('Account changed')` thrown.
- Cookies are bound to the API origin (origin of the CSRF URL): stored only from, and sent only to, that origin.
- Cookie change ⇒ cached CSRF token dropped (token always belongs to the current session).
- `Set-Cookie` parsing: comma-joined values split only at `, name=`; `Expires=Wed, 21 Oct…` is not split; attributes are not captured; empty value or `Max-Age<=0` deletes. Expires-date comparison is not implemented (backend uses Max-Age=0; not verified live).
- Nothing is logged. Cookie jar and CSRF token live in memory only. The pre-existing Bearer persistence in SharedPreferences (`ApiAuthRepo`) is unchanged and out of scope.

## 5. Changes

- `lib/core/services/api_client.dart` — session layer as above; `authToken` getter retained; `@visibleForTesting csrfEnabled/manualCookies`.
- `test/api_client_session_test.dart` — 17 tests, real `dart:io` HTTP against an in-process stub that imitates the contract (**not** the Java backend). Coverage: wiring policy, web mode (no Cookie header), register → Bearer GET/POST, logout/login re-bootstrap, stale Bearer on login, stale CSRF (one request, state cleared, next attempt works), business 403, Bearer financial 403 non-replay, unauthenticated write non-replay, delayed CSRF from old generation, delayed Bearer response after logout, jar cleared on logout, cross-origin cookie isolation, Set-Cookie parsing, 401 callback.
- No backend, UI, layout or dashboard changes.

## 6. Focused test results

- `api_client_session_test`, `api_client_unauthorized_test`, `auth_persistence_test`: 22/22 pass.
- `ai_expense_image_parser`, `notification_api`, `template_api`, `trip_api`, `category_state` (inject mock clients): 91/91 pass.
- `flutter analyze`: no issues.
- Full suite **not** re-run, by instruction.

## 7. Pre-existing failures (reproduced at unchanged baseline)

With the FE-SEC changes stashed (checkpoint `1e6cc14`), the full suite failed the same three tests; they are therefore not caused by this work:

1. `test/unit_test.dart` — "Dashboard and Budget Use Cases Unit Tests GetDashboardSummary calculates totals for demo user" (expected > 0, got 0).
2. `test/persistent_header_test.dart` — "fixed header + single scroll region Personal Finance" (finder found no element).
3. `test/persistent_header_test.dart` — "measured header proportions … 1280x800" (50.70% vs < 50% expected).

Hypothesis, **unconfirmed**: they depend on the current date (the run happened on 1 December, the first day of a month, when demo data for "this month" is empty and Finance content/height changes). They passed (248/248) at the 06C.1 candidate on an earlier date. No dashboard, layout or test code was modified.

## 8. Live integration — PENDING

No backend stack owned by this task exists. Containers `bb-gb05s1-a` and `bb-gb04-postgres` belong to the backend agent and were not touched; the defective GB-05S Compose runner was not run. Nothing was executed against the real Java backend, and no Flutter desktop/native probe or Android/iOS run was performed.

Needed before acceptance:
1. An isolated, CSRF-enabled backend stack that is explicitly assigned to this task, or the GB-05S.1 runner reported as passing its ownership/cleanup validation. Record backend commit and effective `SecurityConfig`/cookie settings.
2. A bounded probe with the actual non-web `ApiClient`: register, login, Bearer request, logout/clear, one deliberately stale-CSRF attempt (expect the 403 surfaced once, then success on a fresh attempt).
3. Confirm against the real backend: the CSRF-rejection response shape, that `Set-Cookie` uses `Max-Age=0` for expiry, and web-origin cookie behaviour (SameSite/CORS) for the chosen deployment.
4. One Flutter desktop probe if feasible; mobile device acceptance only if actually executed.

---
**Clarification (FE-SEC-03):** the baseline comparison in section 7 executed **two** test files (`test/unit_test.dart` and `test/persistent_header_test.dart`) with the FE-SEC files stashed, not the whole Flutter suite. The wording "the full suite failed the same three tests" above is imprecise; see `docs/evidence/FE-SEC/README.md`. The original text is kept unchanged.
