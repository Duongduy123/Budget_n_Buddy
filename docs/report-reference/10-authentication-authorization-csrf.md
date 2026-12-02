# 10 — Authentication, authorization and CSRF

**Scope:** login/registration/logout, sessions and Bearer tokens, CSRF, CORS, actor/resource authorization, release-profile cookie security, Flutter client behaviour. Sources: `backend/.../config/SecurityConfig.java`, `ReleaseConfigurationGuard.java`, [FRONTEND-BACKEND-CONTRACT.md](../FRONTEND-BACKEND-CONTRACT.md) hardening addendum, [HARDENING_SHARED_INTERFACE.md](../HARDENING_SHARED_INTERFACE.md) sections 2 and 6, evidence `docs/evidence/MVP-HARDENING/bea_security_checks.py` with results `bea_security_checks.final.txt`. Spring Boot 3.3.5 / Spring Security 6.3.

## 1. Architecture

```mermaid
sequenceDiagram
  participant B as Browser (Flutter Web)
  participant N as Native app
  participant F as Filter chain
  participant A as Controllers / services
  B->>F: GET /api/auth/csrf  (public)
  F-->>B: SESSION cookie (HttpOnly, SameSite=Lax) + {token, headerName X-XSRF-TOKEN}
  B->>F: POST /api/auth/login + X-XSRF-TOKEN + cookie
  F->>A: authenticated; session id rotated (changeSessionId)
  A-->>B: {token (Bearer), user}
  B->>F: unsafe request: cookie + X-XSRF-TOKEN
  N->>F: unsafe request: Authorization: Bearer (CSRF-exempt)
  F->>A: actor = authenticated principal only
  Note over F: invalid Bearer -> 401, never falls back to the cookie identity
```

| Topic | Fact (source, verified) |
|---|---|
| Filter chain | CORS source → `RequestAuthenticationFilter` (before `CsrfFilter`) → CSRF with `HttpSessionCsrfTokenRepository` + `CsrfTokenRequestAttributeHandler`; sessions `IF_REQUIRED`; public routes: login, register, csrf, health (and documentation only when `docs-public`) |
| Sessions | Spring Session JDBC, 15-minute idle timeout; cookie `SESSION`: `HttpOnly; SameSite=Lax; Path=/`, plus `Secure` under `release` |
| Bearer | raw token returned at login; only its SHA-256 hash is stored (`auth_bearer_tokens`); lifetime 12 h |
| Actor and authorization | `AuthenticatedUserResolver.currentUserId()`; roles inside groups are checked in services (OWNER vs member); closed accounts rejected |

## 2. Behaviour rules (implemented & verified live: 53/53 PASS)

1. **Bootstrap:** `GET /api/auth/csrf` is public; it creates the `SESSION` cookie when absent and returns a token bound to that session.
2. **Which requests need the token:** every non-GET/HEAD/OPTIONS request authenticated by cookie, **including login, register, logout and multipart uploads**; missing or wrong token → 403 with no effect (verified for register, wallet create, logout and multipart).
3. **Bearer:** a valid Bearer is exempt (a browser never attaches it automatically). A garbage, empty, expired or revoked Bearer, or a non-Bearer scheme → 401 and **never** falls back to the cookie session, even with a valid cookie and CSRF token. If a valid Bearer and a cookie are both sent, the Bearer identity wins and identities are never mixed.
4. **Token lifecycle:** login/register rotate the session id (session-fixation protection); the CSRF token value stays stable inside the session; the old session id is dead after rotation; clients should still refetch the token after login, register and logout. Logout invalidates the session **and revokes the Bearer issued with it**; the old cookie with the old token can no longer mutate (401).
5. **Account switch:** logging in as B on top of A's session rebinds it to B and kills A's previous session id; B never sees A's data.
6. **Expiry and recovery:** idle timeout 15 min (simulated by expiring the stored session: next call 401, re-login works); expired Bearer → 401.
7. **CORS:** development/test uses the patterns `http://localhost:*` and `http://127.0.0.1:*` with credentials; a foreign origin's preflight → 403 without `Access-Control-Allow-Origin`; never `*` with credentials. Release: only explicit `https://host[:port]` origins from `BUDGETBUDDY_ALLOWED_ORIGINS` (no wildcard, path, query, userinfo, or localhost/loopback/private literal).
8. **Release profile:** `ReleaseConfigurationGuard` fails startup unless cookies are Secure, origins explicit HTTPS, documentation off and Flyway is the only schema authority. Verified by the existing release tests on a scratch copy of the tree (cookie flags, framing denied, no public docs, CORS only for the trusted origin; unsafe overrides refuse startup; CSRF/Bearer flow). A live `release` runtime needs HTTPS: **NOT RUN**.

## 3. Endpoint and error fixes made in the hardening track

| Finding | Fix |
|---|---|
| `GET /v3/api-docs.yaml` returned 401 (matcher) | permitted together with `/v3/api-docs` when documentation is public |
| Framework client errors (415, 405, 400 parameter/type, 404 route, 413) were all turned into opaque 500 | now keep their real 4xx; unexpected exceptions are logged; body shape unchanged |
| Multipart upload under CSRF | no code change needed: `X-XSRF-TOKEN` works for multipart and Bearer is exempt |
| Review of the active API surface | frontend URLs map to existing controllers; no wrong endpoint found (backend and frontend traces) |
| Frontend client | login/register errors no longer expose raw exception text; the generic 401 text was corrected; session restore keeps the stored token on non-401 failures; first multipart write (`ApiClient.postMultipart`) added for the avatar; the client still never replays a request automatically, never follows redirects and sends only to the configured origin |

## 4. Recommended configuration per environment

| Environment | Settings |
|---|---|
| Development | profile `postgres`; plain HTTP; loopback origin patterns; documentation public |
| Isolated integration (`runtime.sh`) | as development, simulated AI/push, loopback-only port; `BBIT_ALLOWED_ORIGINS` only matters under `release` |
| Production | `postgres,release`; HTTPS; `BUDGETBUDDY_ALLOWED_ORIGINS` = explicit HTTPS origins; Secure cookies; documentation disabled; `ddl-auto=none` with Flyway (all enforced by the guard) |

**Preferred deployment is same-origin:** serve the Flutter Web build and `/api` from one HTTPS origin (reverse proxy: `/` static, `/api` → backend). Cookies are first-party, CORS is effectively unused, and CSRF plus SameSite=Lax give defence in depth. Cross-origin web works only with an explicit HTTPS origin and a Secure cookie; mobile uses Bearer. CSRF is never disabled and CORS never widened to make a client work. Reverse proxies must allow bodies of at least 6 MB on `/api/auth/me/avatar`.

## 5. Status

| Item | Status |
|---|---|
| CSRF/session/Bearer/CORS matrix (53 checks), account switch, expiry, multipart | Implemented & verified (isolated runtime, profile `postgres`) |
| Release-profile security | Implemented; verified by the existing automated release tests, **not** live (HTTPS runtime NOT RUN) |
| Natural 15-minute session expiry | simulated by expiring the stored session; real wait not run |
| Native token storage | **Implemented (PRODUCT-FINAL-CLOSURE):** Bearer persisted only in Android Keystore / iOS Keychain via `flutter_secure_storage` (`data/local/auth_token_store.dart`); Web persists no token (HttpOnly cookie + CSRF); legacy plaintext key deleted, never migrated; failures never fall back to plaintext. Analyze clean, 9/9 scratch cases passed; real Keystore/Keychain **NOT RUN** ([16](16-mobile-platform-support.md)) |
| Cross-origin deployment, TLS/proxy behaviour | not verified |
