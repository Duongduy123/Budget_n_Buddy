# FE-SEC-02 / FE-SEC-02L — Authentication Integration & Acceptance Closure

**Candidate verdict: PASS (scoped).** The required frontend safety checks passed, and the actual Dart `ApiClient`/`ApiAuthRepo` passed all live scenarios against the Java backend (native Dart VM and a real Chrome browser). **Not executed:** Windows desktop runtime (no Visual Studio toolchain), Android/iOS, and the login/register UI forms. See §6.

Builds on `FE_SEC_01_IMPLEMENTATION_REPORT.md` (baseline reconciliation, retry policy, pre-existing failures).

## 1. Source and runtime identity

| Item | Value |
|---|---|
| Frontend repo / branch / HEAD | `fe` / `refactor/duy/theme` / `1e6cc14` (FE-SEC work uncommitted) |
| Modified | `lib/core/services/api_client.dart`, `lib/core/constants/api_constants.dart` |
| New | `test/api_client_session_test.dart` (18 tests), `test/live/live_auth_probe_test.dart` (4 live tests, skipped without `API_BASE_URL`), `docs/backend-reference/`, `docs/FE_SEC_01_IMPLEMENTATION_REPORT.md`, this report |
| Backend (read-only) | `Budget_n_Buddy` / `feat/ai-interface` / `d4f2b2b8b17278c67c02e9d575343f2757f45409` (verified; only `FRONTEND-INTEGRATION-RUNTIME.md` and `scripts/compose-smoke/runtime.sh` are uncommitted) |
| Runtime used | **`http://127.0.0.1:62546/api`**, project `bbit-fe-sec-01`, run `fe-sec-01`, container `bbit-fe-sec-01-backend` healthy (+ postgres 16, no published DB port) |
| Image | `sha256:e2938b4bf3b891d4fac4b06166f8730a858c82453286d4c3c417bd6bc94e3095` — equals `docker inspect` and the handoff |
| Runtime history | The first runtime (port 53784) had stopped; the owner recreated it on a **new port, 62546**. The old port no longer answers. Handoff in `docs/backend-reference/` is identical to the backend's current file. |
| Pre-test checks | `GET /api/health` → 200 `UP`; `GET /api/auth/csrf` → 200; `POST /api/auth/register` without CSRF → 403 (CSRF enabled) |

## 2. Implementation state

Unchanged since FE-SEC-02 (no `lib/` change this session): no automatic replay of any request; CSRF handling only for login/register (no Bearer sent) and Bearer-less writes; Bearer writes never bootstrapped or replayed; 403 on a CSRF-handled write clears token and cookies and is returned; authentication generations discard old responses; single-flight CSRF bootstrap; cookies bound to the API origin; web = CSRF header with browser-managed cookies; `ApiClient()` default enables session support; `API_BASE_URL` build-time override.

Evidence that supports the no-replay policy: the real backend's CSRF rejection is Spring's default error JSON (`timestamp`, `status`, `error`, `path`; no `code`/`message`), so it cannot be distinguished reliably from other 403s.

## 3. Source / test delta this session

Only `test/live/live_auth_probe_test.dart` changed:
1. **Correction:** the first probe used `repo.getCurrentUser()` for the Bearer GET, which returns the cached user after register and sends no request. It now calls `api.get(authMe)` and asserts the request count increased and the body has an `id`.
2. **Added** a stale-CSRF live test using a client-side fault-injection wrapper (replaces `X-XSRF-TOKEN` with a stale value on the first login POST) so the **real backend** produces the rejection. Backend configuration is untouched.

## 4. Commands executed and results

| # | Command | Result |
|---|---|---|
| 1 | `flutter test test/live/live_auth_probe_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:62546/api` (twice: first run 3/3 with the cached-GET flaw, then corrected) | **4/4 PASS** |
| 2 | `flutter run -d windows -t .claude/auth_probe_main.dart --dart-define=API_BASE_URL=…62546/api` | **Not executed**: `Unable to find suitable Visual Studio toolchain` (exit 1, before any probe code ran) |
| 3 | `flutter build web -t .claude/auth_probe_main.dart --dart-define=API_BASE_URL=…62546/api`, served by `python -m http.server 8765 --bind 127.0.0.1`, driven with `puppeteer-core` + installed Chrome 158 (headless) at `http://127.0.0.1:8765/` | **8/8 PASS** |

The probe entry in #2/#3 was a temporary git-ignored file using the production default `ApiClient()` and `ApiAuthRepo`; it was deleted afterwards (as were the web build and the static server). Passwords are random and never printed; tokens/cookies/bodies are not recorded (the stale-CSRF line prints the first ~110 chars of the 403 error, which contains no credentials).

### Live Dart probe (command #1) — expected vs actual

| Scenario | Expected | Actual |
|---|---|---|
| Health, base URL override | 200, `ApiConstants.baseUrl` = runtime URL | PASS |
| CSRF bootstrap + register | 1 csrf fetch, 1 register POST, token issued | PASS (1 / 1) |
| Bearer GET `/auth/me` (real request) | 200, body has `id` | PASS |
| Bearer write `PUT /auth/users/{id}` | 200, **no** extra CSRF fetch | PASS |
| Financial `POST /transactions` (invalid payload) | rejected, sent exactly once, no CSRF bootstrap, nothing created | PASS: status `[400]`, 1 request |
| Logout + local credential clearing | token cleared | PASS |
| Revocation (observation) | contract: "as implemented" | old Bearer **REJECTED** after logout |
| Fresh login | 1 login POST, success | PASS |
| Invalid Bearer | 401, `onUnauthorized` fired once | PASS |
| Write with invalid Bearer | sent once, not replayed | PASS |
| Stale CSRF on login (injected) | real 403, surfaced once, not replayed; next attempt re-bootstraps and succeeds | PASS: 403 (Spring default body), 1 POST, then csrf refetch + success |

### Browser probe (command #3)

Platform line `kIsWeb=true csrfEnabled=true manualCookies=false` (browser-managed cookies). PASS: health, register (CSRF + session bootstrap), Bearer GET, Bearer write, financial invalid POST (400, sent once), logout clears credentials, fresh login, final logout → `ALL PASS`. Network log showed CORS preflights for every Bearer/unsafe request, one `/auth/csrf` before register, and a **new** `/auth/csrf` before the second login (state cleared by logout). Origin `http://127.0.0.1:8765` is same-site with the backend and within its CORS allow-list.

## 5. Evidence levels (not interchangeable)

- MockClient tests: `api_client_unauthorized_test`, `auth_persistence_test`, others.
- Local stub-server tests: `api_client_session_test` (23/23 with the two files above; not re-run this session).
- **Actual Dart client vs Java backend:** command #1.
- **Actual browser:** command #3 (client layer in Chrome, not the app's login UI).
- Native Flutter desktop runtime: not executed.

## 6. Unverified scenarios and platforms

- Windows desktop / any Flutter native shell run (tooling), Android and iOS (physical devices cannot reach a loopback runtime; emulator not used).
- Login/register **UI forms** in the app (no UI driving; the browser probe exercises the client layer only).
- Natural stale session (15-minute idle expiry) — only an injected stale token was tested. Stale CSRF in the browser — not tested.
- Concurrent login/register against the real backend (covered by the stub test only).
- A valid financial mutation and a business 403 on a Bearer financial write against the live backend (only an invalid-payload 400 and non-replay were verified; no real transaction was created).
- TLS/secure cookies, reverse proxy, cross-site cookies, `release` profile (the runtime uses plain HTTP).
- Pre-existing and unchanged: `ApiAuthRepo` persists the Bearer in SharedPreferences.

## 7. Pre-existing baseline failures (unrelated)

`unit_test.dart` GetDashboardSummary "calculates totals for demo user"; `persistent_header_test.dart` Personal Finance fixed-header; `persistent_header_test.dart` 1280×800 proportions. They reproduce at the unchanged baseline (FE-SEC-01 report §7); date dependence is an **unconfirmed** hypothesis. Not touched; full suite not re-run.

## 8. Runtime hand-back

The frontend no longer needs the runtime for this task. Disposable accounts created: 3 (one per probe run), all logged out; data is destroyed by the owner's `down`. Cleanup is Sonnet B's decision; the frontend did not start, stop or modify any container.

---
**Clarification (FE-SEC-03):** "reproduce at the unchanged baseline" in section 7 refers to a two-file comparison (`unit_test.dart`, `persistent_header_test.dart`), not the full suite. Section 1's runtime URL `…:62546` is the last verified runtime; current availability is not asserted. Origin confinement of the CSRF token (R-01) was added afterwards; see `docs/FE-SEC-03-REMEDIATION-REPORT.md`.
