# FE-SEC-03 — CSRF Origin Confinement Remediation

**Candidate verdict: PASS (scoped) for R-01 and R-02.** Not a checkpoint approval: the delta needs the independent closure review. Branch `refactor/duy/theme`, HEAD `1e6cc14`, changes uncommitted. Reviewer finding source: `docs/FE-SEC-INDEPENDENT-REVIEW-REPORT.md` (R-01, R-02, section 9).

## R-01 — correction

Defect: with session support on, a Bearer-less unsafe request to a foreign URL first fetched the API CSRF token and attached it to the foreign request (cookies were already fenced).

Change (only `lib/core/services/api_client.dart`, in `_send` and helpers):
1. **Reject before anything else.** If session support is enabled (the production default: `ApiClient()` with no injected client) and the target is not the configured API origin, the call throws `API Error [origin]…` before any CSRF fetch, cookie, header or send. This covers all verbs and Bearer or Bearer-less requests.
2. **Origin comparison** is scheme + host (case-insensitive) + effective port (default 80/443 filled in). Relative URLs, non-http(s) schemes, suffix hosts, `user@host` tricks and port/scheme differences never match. `Uri.origin` is not used because it throws for non-http(s) URLs.
3. **Redirects:** session-managed clients now send through `http.Request` with `followRedirects = false`.

### Selected origin policy and rationale
Reject (not "send without credentials"). `ApiClient` is API-specific in this app: every inspected production call site builds its URL from `ApiConstants` (a `grep` over `lib/` found no other absolute http(s) URL in API calls), so rejection breaks nothing and removes the whole class, including the pre-existing Bearer-on-any-URL behavior for the default client. Injected-client/legacy mode (session off) is unchanged so existing mock tests keep their behaviour.

### Redirect boundary assessment
Experiment with the real `IOClient` and two loopback servers, before the fix: a POST answered with **303** was followed to the second origin and forwarded `X-XSRF-TOKEN` (confirmed leak). 301/302/307/308 on POST were not followed; GET redirects were followed but carry no CSRF header; the Cookie header did not leak on this Dart version (not guaranteed by design). After the fix a 3xx is returned as `API Error [30x]`, exactly one request is sent and the target is never contacted. On web, `package:http` 1.6.0 maps `followRedirects=false` to fetch `redirect: 'error'` (fails closed; confirmed by source inspection, not by a browser run). Trade-off: a legitimate same-origin redirect now fails instead of being followed; the API does not redirect.

### Separately noted (pre-existing, not changed)
A non-session `ApiClient` (injected client without `manageSession`) still attaches its Bearer to any URL it is given and follows redirects as before; the default production client is now confined. Bearer persistence in SharedPreferences is unchanged.

## Tests
Permanent regressions in `test/api_client_session_test.dart` (existing assertions kept; one strengthened — see below):
- off-origin POST on a fresh client: nothing sent to the foreign server, no CSRF fetch;
- off-origin POST/PUT/PATCH/DELETE with an established session: no leak, no new CSRF fetch;
- Bearer off-origin GET/POST not sent;
- same-origin register/login still carry the matching SESSION cookie and fresh token;
- exact origin matching (case, default ports, scheme, port, suffix host, userinfo, relative, ftp, https:443) via MockClient;
- redirect 301/302/303/307/308 on GET and POST forward no cookie/CSRF; a 303 is one send, surfaces `[303]`, target not contacted.

Strengthened, not weakened: "cookies are never sent to another origin" used to assert that the other server received no Cookie header on a GET; the request is now rejected before sending, so it asserts the other server received **nothing**, and still asserts the cookie is sent to the API origin. Generation, single-flight, no-replay and Set-Cookie tests are unchanged and pass.

Results (`docs/evidence/FE-SEC/fe-sec-03/`): focused command exit 0, **40/40**; `flutter analyze` exit 0, no issues. Source hashes at execution time, exact commands and unfiltered logs are in that folder.

## R-02 — documentation
`docs/backend-reference/README.md`: the runtime section now labels 53784 / image `747a1cf6…4007` historical, names 62546 / image `e2938b4b…e3095` as last verified (2026-12-01 03:10–03:14 UTC), asserts no current availability, and points to the latest dated handoff and its owner. The baseline comparison scope is clarified (two test files, not the full suite) by appended notes in `docs/FE_SEC_01_IMPLEMENTATION_REPORT.md`, `docs/FE-SEC-02-INTEGRATION-REPORT.md` and `docs/evidence/FE-SEC/README.md`; originals and recovered evidence are preserved.

## Limitations
- No live backend, desktop or browser rerun (not requested); the origin guard was exercised against stubs and local servers only. Live evidence of FE-SEC-02 predates this delta and was not refreshed.
- Web redirect behavior rests on source inspection.
- Native cookie jar remains a limited session-cookie implementation (no Expires enforcement, path/domain/Secure policy); TLS/deployment untested.
- Full suite not run; the three baseline failures are unrelated and untouched.
- Runtime availability was not probed and is not asserted.

Stop at the independent closure-review gate.

---

# FE-SEC-03.1 — Complete redirect protection (CSRF bootstrap)

**Candidate verdict: PASS (scoped).** Closes the remaining blocker from section 11 of `docs/FE-SEC-INDEPENDENT-REVIEW-REPORT.md`: CSRF acquisition used `_client.get()` and bypassed the no-redirect helper. Branch `refactor/duy/theme`, HEAD `1e6cc14`, uncommitted. Earlier FE-SEC-03 text above is preserved.

## Source changes (only `lib/core/services/api_client.dart` and the permanent test)
1. `_fetchCsrf` now sends through `_sendNoRedirect` (`followRedirects = false`), still wrapped in the existing `ApiConstants.timeout`, still inside the single-flight future and checked against the authentication generation.
2. **Credentials are accepted only from a successful, valid response.** Order is now: status check (any 3xx or non-2xx is rejected), then body validation (must be a map with a non-empty string `token`), and only then `_captureCookies` and caching of the token/header name. Before, cookies were captured before the status check and a missing token was silently accepted.
3. `isBackendAvailable` (health) uses the same origin and no-redirect policy when session support is on; it sends no headers or credentials and imports no state, so this is consistency rather than a leak fix. Non-session clients keep `_client.get`.
4. Unchanged: origin guard in `_send`, one send / no replay, generation isolation, single-flight, 403 clearing, same-origin login/register, Bearer handling, browser-managed cookies, injected-client compatibility.

## Inventory of internal HTTP dispatch paths (`_client` use in `api_client.dart`)
| Path | Session-managed policy | Non-session (legacy / injected) |
|---|---|---|
| `_fetchCsrf` | `_sendNoRedirect`; same origin by construction (the CSRF URL defines the API origin); validated before import | not reachable (CSRF only when session support is on) |
| `_send` ordinary requests | origin guard first, then `_sendNoRedirect` | unchanged direct `_client.get/post/put/patch/delete` (only when `!_csrfEnabled`) |
| `_sendNoRedirect` | the single `_client.send` with `followRedirects=false` | n/a |
| `isBackendAvailable` | origin check, then `_sendNoRedirect`, 2 s timeout | unchanged `_client.get` |

No session-managed path calls `_client.get/post/...` directly; those calls remain only in the `!_csrfEnabled` branches.

## Final credential-origin and redirect policy
A session-managed client (production default; any client created with `manageSession: true`) (a) talks only to its configured API origin (scheme, host, effective port), (b) never follows a redirect on any request including internal bootstrap, (c) imports cookies/CSRF token only from a 2xx response with a valid body, (d) never starts the original write when bootstrap fails, (e) never replays. A redirect is returned as `API Error [30x]`. Web: `http` 1.6.0 maps `followRedirects=false` to fetch `redirect: 'error'` (source inspection only).

## Regression tests (`test/api_client_session_test.dart`, 35 → 43; native `http.Client` and two in-process servers, dummy credentials)
- For each of 301/302/303/307/308: after a normal register (API cookie in the jar), a redirected `/auth/csrf` makes the next login fail with `[30x]`; the API server receives exactly one bootstrap request, the foreign server receives zero requests (so no foreign token or cookie can be accepted), the original login POST is not sent, the cookie set on the redirect response is not imported, and a following explicit same-origin login bootstraps successfully with an API-issued token and the API session cookie (exactly one login POST).
- Bootstrap answering 200 with an empty body, and answering 500, each carrying a `Set-Cookie`: error, no replay of the bootstrap, original write not sent, the response cookie not imported.
- Health check refuses a different origin without any request.
- Existing assertions are unchanged.

Results (`docs/evidence/FE-SEC/fe-sec-03.1/`): focused command exit 0, **48/48** (43 + 2 + 3); `flutter analyze` exit 0, no issues; source hashes recorded before the run and verified unchanged after. A one-off mutation check (transcript only) showed the 5 redirect tests fail when the bootstrap transport is reverted.

## Remaining limitations
- Not rerun: live backend, native desktop, browser, full suite (not requested). FE-SEC-02 live evidence predates this change.
- Web redirect and cookie behavior rest on source inspection; native cookie jar remains a limited session-cookie implementation; TLS/deployment untested.
- Non-session clients keep legacy behaviour (Bearer to any URL, redirects followed).
- A legitimate same-origin redirect (including on bootstrap) now fails instead of being followed.
- Three unrelated baseline failures remain untouched.

Stop at the independent closure-review gate.
