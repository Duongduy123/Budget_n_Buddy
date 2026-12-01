# FE-SEC-R — Independent Authentication Integration Review

Date: **2026-12-01, Asia/Saigon**. Review-only; no implementation, permanent test or backend changes, and no Git mutations.

## Verdict and approval gate

**PARTIAL.** The focused suite independently passed **23/23**, and retained original execution records corroborate the **corrected native Dart 4/4** and **Chrome client-layer 8/8** results. These are useful, scoped authentication transport results. They do not establish successful financial mutation correctness, full Flutter UI acceptance or deployment readiness.

**One mandatory scoped correction remains:** the new CSRF credential is not confined to the API origin. A POST to another origin receives the API CSRF header even though API cookies are withheld. This was independently reproduced using a mocked transport, with no backend access. No current production call site was found that accepts an untrusted off-origin URL; this is a client boundary defect, not a demonstrated exploit in the app UI. It matters here because origin-bound manually managed credentials are an explicit FE-SEC-R requirement.

**Do not create the proposed local FE-SEC checkpoint yet.** First guard off-origin credential attachment and add the narrow regression assertion described in R-01. Then re-review that delta and run the focused authentication suite. No full-suite or live-runtime replay is required merely to correct that boundary. The documentation inconsistency and evidence limitations below are recorded separately.

The broader frontend data-integrity audit is not reopened by this review. Existing financial ownership, application cache, cookie-only product lifecycle and architecture decisions outside these two production-file changes are not promoted into new FE-SEC blockers.

## 1. Reviewed repository and exact delta

Verified at review start, **10:23:27 +07:00**:

| Item | Observed |
|---|---|
| Repository root | `D:/HCMUT/K261/dath-cnpm/ass/fe` |
| Branch | `refactor/duy/theme` |
| HEAD | `1e6cc149013e854716e925494ea315273800520a` |
| Comparison base | `1e6cc14`, resolved to the expected HEAD |
| Tracked production delta | Two files, **223 insertions / 61 deletions** in total |
| Backend branch/HEAD, read-only | `feat/ai-interface` / `d4f2b2b8b17278c67c02e9d575343f2757f45409` |

Starting working tree:

```text
 M lib/core/constants/api_constants.dart
 M lib/core/services/api_client.dart
?? .claude/
?? FRONTEND_DATA_INTEGRITY_AUDIT.md
?? docs/FE-SEC-02-INTEGRATION-REPORT.md
?? docs/FE_SEC_01_IMPLEMENTATION_REPORT.md
?? docs/backend-reference/
?? test/api_client_session_test.dart
?? test/live/
```

Git warned that `C:/Users/Duy/.config/git/ignore` was unreadable in the sandbox. This is the observed status, not an attestation of all global-ignore behavior.

Exact production changes against HEAD:

- [api_client.dart](../lib/core/services/api_client.dart): imports platform/test annotations; adds an opt-in/production-default session policy, native in-memory cookies, CSRF acquisition/header state, credential generations, single-flight bootstrap, and a common one-send request path. Existing 401 callback and response/error decoding remain. No retry loop is added.
- [api_constants.dart](../lib/core/constants/api_constants.dart): adds the `API_BASE_URL` build-time override and removes trailing slashes; the fallback stays `http://$defaultHost:8081/api`. The event-member-summary getter also has a formatting-only line wrap.
- New untracked permanent tests reviewed: `test/api_client_session_test.dart` (**18 tests**) and `test/live/live_auth_probe_test.dart` (**4 live tests**, skipped without the define). The former 17/22 totals belong to earlier versions.
- Existing `test/api_client_unauthorized_test.dart` and `test/auth_persistence_test.dart` have **no tracked delta**. They contribute 2 and 3 tests respectively.
- Production construction/call sites were inspected in `lib/app.dart`, all API repositories/services, `ApiAuthRepo` and `AuthController`. Those files are context, not newly modified implementation.

Current reviewed SHA-256 values, not historical test-time hashes:

| File | SHA-256 |
|---|---|
| `lib/core/services/api_client.dart` | `0F6116FD8A419F785F9F23714696EA555E19E153BF80DEE36BE210CC17DAE787` |
| `lib/core/constants/api_constants.dart` | `8770713F5CBA8FB13D8EF0E3E1594284AF8D169AC7BF597656F85EEB781E8F46` |
| `test/api_client_session_test.dart` | `6C7DE25768202B0140EFB380BFF409789ECEFC526251749F354071E3B2E195E5` |
| `test/api_client_unauthorized_test.dart` | `207E85613E081E368DA4FCEC24D90C4609AB3ADA28F218B32F303FDAAAA4FC54` |
| `test/auth_persistence_test.dart` | `83F8E957130B7F965F73BEEC11C46EEB055F406B68291EDADE8313467DF5EFA2` |
| `test/live/live_auth_probe_test.dart` | `39297FE12A4165443ECFBDA4D75B492611E54B3837BFD64942DDE56825D763EF` |

## 2. Concrete authentication safety findings

### R-01 — API CSRF token is attached to an off-origin POST

**P2 — CONFIRMED implementation defect; mandatory scoped correction.**

Locations:

- `lib/core/services/api_client.dart:51–55`: canonical API/CSRF origin is known.
- `api_client.dart:80–81,108–121`: cookie capture and Cookie attachment check that origin.
- `api_client.dart:172–187`: a Bearer-less unsafe request bootstraps against the canonical origin, then attaches the resulting CSRF token to the requested URI **without an origin check**.
- `test/api_client_session_test.dart:319–329`: the existing cross-origin test checks a **GET** and only the Cookie header, so it cannot catch CSRF leakage on writes.

Relevant source:

```dart
bool _sameOrigin(Uri uri) => uri.origin == Uri.parse(_csrfUrl).origin;

// Cookies are fenced:
if (_manualCookies && _cookies.isNotEmpty && _sameOrigin(uri)) { ... }

// CSRF attachment is not:
final needsCsrf =
    _csrfEnabled && method != 'GET' && (bootstrap || !_hasBearer);
if (needsCsrf) {
  await _ensureCsrf(generation);
  if (generation != _generation) throw StateError('Account changed');
  if (_csrfToken != null) extra[_csrfHeaderName] = _csrfToken!;
}
```

Observed behavior: with session support enabled, `api.post('http://other.example.invalid/receive')` first obtains a dummy cookie/token from the configured API origin, then passes the token to the other origin. The Cookie header is correctly absent.

Independent diagnostic:

- Transport: `http.MockClient`, so neither the backend nor a real external service was contacted.
- API/CSRF origin: `http://api.example.invalid`.
- Request origin: `http://other.example.invalid`.
- Assertions: two requests observed (bootstrap + foreign POST); foreign host correct; Cookie absent; `X-XSRF-TOKEN` equals the dummy API token.
- Result: **1/1 diagnostic passed, exit 0**, confirming the defect. This is an assertion of the observed unsafe behavior, not a passing safety regression.

Output:

```text
CONFIRMED: foreign-origin POST received the API CSRF header; API cookies were withheld.
00:00 +1: All tests passed!
```

Impact and boundary: the reusable public client can disclose its newly managed CSRF secret to an unintended origin. All inspected production callers currently construct API URLs from `ApiConstants`, so a UI path to an attacker-controlled URL was **not** established. Pre-existing broad Bearer-header behavior is outside this delta and is not being claimed as a newly introduced defect.

Minimal correction, **not implemented**: reject an off-origin session request before attaching API credentials, or otherwise ensure that the CSRF credential is never forwarded outside its configured API origin. Preserve the current one-send/no-replay policy. Do not fix this by adding a retry or by treating every 403 as CSRF.

Acceptance:

1. A foreign-origin POST does not receive either the API Cookie or CSRF header.
2. Same-origin bootstrap/register/login still carries the associated cookie/token.
3. Existing 23 focused tests pass, plus the new narrow origin regression.
4. No backend/runtime/full-suite execution is necessary for this correction.

### R-02 — Backend-reference README contains obsolete runtime identity/status

**P3 — CONFIRMED documentation inconsistency; non-blocking to the transport implementation.**

`docs/backend-reference/README.md:18–20` still says “NOT currently running,” port **53784**, and old image prefix **747a1cf6**. The current handoff and retained live-execution record identify port **62546** and image **e2938b4b…e3095**.

This does **not** establish that the runtime is running now. Current availability was intentionally not probed. It establishes that the README's runtime paragraph describes the superseded runtime while appearing current.

Minimal correction, not implemented: point readers to the dated handoff/owner record, label the old runtime as historical, and avoid an undated live-status assertion.

### Evidence limits that are not additional implementation blockers

- The native jar is deliberately a limited session-cookie implementation. It handles the tested joined Set-Cookie format, value replacement, empty-value deletion and Max-Age <= 0. It does not implement a complete browser cookie store: Expires time enforcement, path/domain/Secure policy and timed cookie expiration are not certified. The implementation report states the Expires limitation. TLS/deployment testing is deferred.
- `_handleResponse` invokes the existing 401 callback; it does not itself call `setAuthToken(null)`. Production supplies `_onSessionExpired`, and `ApiAuthRepo.logout` eventually clears the client. The tests prove callback behavior and explicit token clearing, not an independently self-clearing standalone client on 401.
- The production app's general cache lifecycle and existing Bearer persistence are unchanged. This review does not claim this delta implements full application account isolation.

## 3. Implementation state-transition review

| Requirement | Concrete path | Independent assessment |
|---|---|---|
| Production policy | `app.dart:136–169` creates one default ApiClient and shares it among repos and push; repo/service defaults also call ApiClient without an injected http.Client | Default session support is enabled. Injected transports disable it unless manageSession=true, an explicit compatibility policy; no inspected normal call site accidentally opts out |
| Native SESSION acquisition | `api_client.dart:145–157` GETs CSRF; `80–105` captures Set-Cookie; `117–121` attaches cookies to API-origin requests | Correct for the supported local session format, aside from the separately identified CSRF-origin defect |
| Cookie/token association | Capturing any changed cookie clears cached CSRF; successful CSRF fetch then records that response's token; setAuthToken clears CSRF | Ordinary sequential bootstrap/login transitions preserve association. No assumption that backend CSRF must rotate is needed |
| Public login/register | `73–75,173–187` recognizes bootstrap routes, fetches CSRF even if an old Bearer exists, and omits Bearer on the auth request | Matches accepted contract; sequential old-Bearer login is explicitly tested |
| Post-auth generation | `ApiAuthRepo:49–54,67–72` sets the returned Bearer, incrementing generation and discarding CSRF | Native cookie jar can retain the rotated server session; browser manages its own cookie. Next required bootstrap refetches |
| Valid Bearer protected request | `114–115,174–175`: Bearer attached; no CSRF bootstrap for protected Bearer writes | Correct transport behavior; server, not client, decides token validity |
| Invalid Bearer | Still sent once; server 401 passes through the callback path | No fallback to cookie auth or automatic replay is added |
| No replay | `190–204` performs exactly one underlying HTTP send; all verbs delegate here; no retry catch/loop | Confirmed in source, focused request-count assertions and retained live logs |
| CSRF-handled 403 | `200–203` clears CSRF and native cookie jar, then surfaces the error | Next explicit request bootstraps. Does not distinguish business/CSRF 403 or replay an uncertain mutation. Web cannot manually delete HttpOnly cookies, but clears its cached token and refetches |
| Bearer 403 | needsCsrf=false means that clearing branch is bypassed | Preserves credentials and surfaces the failure once; stub test verifies a later authenticated GET still works |
| Old-generation CSRF/result | Generation checks at `150,181,198` run before storing cookies or processing the response/callback | Requests begun with an earlier credential generation reject with StateError; newer auth state is not overwritten by those HTTP responses |
| Single-flight fetch | `131–142` shares one CSRF Future within one generation and only clears the identical completed Future | Covered by an actual HTTP stub with held bootstrap. This is one-fetch behavior, not proof that simultaneous real login/register requests both succeed after session rotation |
| Concurrent authentication boundary | Repo calls setAuthToken on successful login/register; an older-generation pending request then rejects | Rejecting stale results is supported. Real-server concurrent bootstrap remains deferred as requested; no live concurrency guarantee is inferred from the permissive stub |
| Manual cookie origin | Capture/send use _sameOrigin; request URL origin includes scheme/host/port | Cookie confinement verified. CSRF confinement fails in R-01; do not combine them into one PASS |
| Set-Cookie parsing | Split on comma followed by cookie name=, not the Expires date comma; only first name=value segment stored | Focused tests cover multiple joined cookies, equals within a value, ignored attributes and deletion. Not a general RFC cookie-jar conformance claim |
| Logging/persistence | New ApiClient state is in memory; it emits no credential logs or storage writes | No newly introduced credential logging/persistence found. Existing ApiAuthRepo SharedPreferences Bearer persistence is explicitly unchanged/out of scope |
| Base URL | `api_constants.dart:8–34`: optional String.fromEnvironment; trim trailing slashes; original fallback unchanged | Correct source delta. Configured URL exercised in retained live test/build; no production release endpoint certification |

The accepted security contract is specific: login/register require CSRF even with Authorization; a validated Bearer is exempt only on protected routes; an invalid Bearer must not fall back to a valid SESSION cookie; session-ID rotation does not guarantee CSRF-token rotation. These interpretations were verified in the accepted snapshots, not assumed from older reports.

## 4. Focused permanent-test assertion review

### Current 23 tests

| File / coverage | Assertions inspected | What it does not prove |
|---|---|---|
| `api_client_session_test.dart:154–178`, 3 wiring tests | Default flags native=true; injected-client compatibility; explicit manualCookies=false sends CSRF but no Cookie | Simulated web mode runs on Dart VM, not in Chrome. The actual Chrome execution is separate |
| `181–212`, 3 happy-path tests | A real HTTP GET /auth/me; protected POST without extra CSRF; explicit logout/clear then bootstrap; old Bearer omitted on login | The stub uses minimal user bodies and its own session behavior, not Java |
| `215–262`, 4 no-replay tests | Stale CSRF returns one 403, next explicit request refetches; login business403 once; Bearer financial403 exactly once/no bootstrap/credential retained; Bearer-less non-auth mutation once | Unauthenticated non-auth case swallows the error and checks send count, not detailed status semantics |
| `264–330`, 5 generation/concurrency tests | Held old CSRF rejected before auth POST; in-flight Bearer result rejected after token change/no stale callback; concurrent requests share one fetch/token; explicit logout clears jar; cross-origin GET has no Cookie | The old Bearer test uses immediate token change around in-flight HTTP, not a controlled delayed server response. Cross-origin POST CSRF was absent from coverage and is R-01. Stub concurrency is not real-server concurrency |
| `332–358`, 2 Set-Cookie tests | Correct joined-header parsing, Expires comma preservation, no attributes in Cookie, removal of a cookie set earlier in the header | Expires date enforcement is not tested/implemented; current date in the sample is not an expiration assertion |
| `360–368`, 1 session-file 401 test | Invalid Bearer throws and invokes callback | Does not assert automatic credential clearing |
| `api_client_unauthorized_test.dart:8–44`, 2 tests | 401 callback; no callback on 400 | The second test title mentions 200/400/500, but its body tests **400 only**. Do not claim three-status coverage |
| `auth_persistence_test.dart:80–131`, 3 tests | Login writes mock prefs/token, fresh repo restores saved Bearer and sends /me with it, logout clears mock prefs/client | MockClient/prefs only, session support disabled by injected-client compatibility. Not actual browser F5 or durable storage/platform acceptance |

Counts: **18 + 2 + 3 = 23**. Current exact test files independently passed the targeted command below. No permanent tests were changed by the reviewer.

### Effect of later live-probe edits

The live file was corrected after earlier evidence:

1. `repo.getCurrentUser()` following registration was a cached read. The earlier native **3/3** result does not prove a network Bearer GET.
2. Current `test/live/live_auth_probe_test.dart:120–124` calls `api.get(ApiConstants.authMe)`, asserts a map with an ID and verifies GET count increased.
3. A fourth test at `200–225` injects one stale CSRF header on the client side, requires the Java backend to return 403 exactly once, then verifies explicit retry causes a fresh CSRF fetch and succeeds.
4. The focused concurrency test was added before the authoritative retained **23/23** run. The FE-SEC-01 report's **17 / 22** figures are historical.
5. Adding/correcting live tests does not invalidate the unchanged client/session focused results. The reviewer reran the current 23 tests to remove any ambiguity. No full-suite rerun was needed.

Live-file assertion limits:

- Financial invalid POST (`133–146`) asserts an error, one POST and no extra bootstrap. It does **not** assert specifically 400 in code; **[400]** is present in the retained output.
- Invalid Bearer GET (`175–184`) asserts a thrown exception and exactly one callback; known callback code makes that evidence of a handled 401.
- Invalid Bearer write (`186–194`) asserts an exception and one added POST, not a particular error body.
- Logout asserts local token removal. Old-token “REJECTED” (`155–164`) catches any error and is an observation, not a precise server revocation-status assertion.
- The live file injects a real http.Client counting wrapper and manageSession=true. It exercises the actual native ApiClient logic, while the Chrome source below separately exercises the **production default constructor**.
- Natural expiry, successful money mutation and financial business403 are not asserted by this live file.

## 5. Live execution evidence and provenance

### Original records located and recovery cross-check

The implementation reports were initially the only repository-local references; they were not accepted as proof on their own. The reviewer located the original local execution transcript:

`C:/Users/Duy/.claude/projects/d--HCMUT-K261-dath-cnpm-ass-fe/f49703f1-c28a-43e8-95be-4ebb6c835d9b.jsonl`

The record contains original tool-use commands and tool-result output. Repeated copies of messages inside later context records were not counted as new executions.

During this review, concurrent work added [docs/evidence/FE-SEC](evidence/FE-SEC/README.md). These files were **not written by the reviewer**. The reviewer inspected the new package and checked the relevant results against the original transcript rather than relying on its README:

| Evidence | Original transcript anchor | Repository-local recovered reference |
|---|---|---|
| Baseline comparison, two files | Tool call line 3990, result 3991, 2026-11-30 18:20:22.587 UTC | `execution-excerpts.md:101–123` |
| Final focused23/analyze clean before live extension | Tool call 4315, result 4322, 2026-12-01 03:05:29.517 UTC | `execution-excerpts.md:327–341` |
| Runtime identity and CSRF check | Tool call 4359, result 4360, 03:10:29 UTC region | `execution-excerpts.md:473 onward` |
| Flawed first native3 | Tool call 4364, result 4365, 03:10:43.904 UTC | `execution-excerpts.md:345–372` |
| Corrected native4 + analyzer | Tool call 4383, result 4384, 03:11:45.118 UTC | `execution-excerpts.md:376–430` |
| Original temporary Dart source | Original creation command line 4397 | `recovered-sources/auth_probe_main.dart.txt` |
| Original Chrome driver | Original Write command line 4458 | `recovered-sources/webprobe.js.txt` |
| Browser result and request list | Tool call 4480, result 4482, 03:14:02.015 UTC | `execution-excerpts.md:448–469` |
| Web build and desktop toolchain failure | Recovered task output files | `task-outputs/b468lmmqo.output.txt`, `bfvi8w3vb.output.txt`, `be7cl4q18.output.txt` |

The archived Dart probe and driver were compared with their original creation commands: **both match exactly after CRLF/LF and surrounding newline normalization**. This is retrieval of the original recorded source, not a newly reconstructed probe or re-execution. The standalone original Dart file and compiled web bundle remain deleted.

### Native Dart versus actual Java backend — corroborated 4/4

Retained command, with the actual runtime define:

```text
flutter test test/live/live_auth_probe_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:62546/api
```

The original execution command also applied the live-file patch and ran analyzer, then filtered stdout. Its result includes:

```text
No issues found! (ran in 11.0s)
[live] health ok
[live] register ok; csrf fetches=1 register posts=1
[live] bearer GET /auth/me ok (real request)
[live] bearer PUT profile ok; no extra csrf fetch
[live] financial POST rejected once, status=[400]
[live] logout done; local credentials cleared
[live] old bearer after logout: REJECTED (observation)
[live] fresh login ok
[live] invalid bearer -> 401 handled once
[live] bearer write with invalid token sent once, not replayed
[live] stale csrf -> Exception: API Error [403]: ...
[live] next attempt re-bootstrapped and succeeded
00:00 +4: All tests passed!
```

Assessment: corroborates actual native Dart/Java authentication transport, including the corrected real GET and injected stale-token rejection/retry. It is not a native Flutter Windows application run and not Android/iOS acceptance. The deliberate invalid transaction body demonstrates rejection and non-replay, **not successful financial mutation correctness or database-state verification**.

### Chrome client layer — corroborated 8/8, with explicit limits

Original temporary source uses:

```dart
final api = ApiClient(); // production default wiring
final repo = ApiAuthRepo(client: api);
WidgetsFlutterBinding.ensureInitialized();
runApp(const SizedBox.shrink());
```

It runs eight named steps: health, registration, real /auth/me GET, profile PUT, expected400 transaction POST, local credential clearing, fresh login and final logout. The retained result says:

```text
[probe] platform kIsWeb=true csrfEnabled=true manualCookies=false base=http://127.0.0.1:62546/api
[probe] PASS health
[probe] PASS register (csrf+session bootstrap)
[probe] PASS bearer GET /auth/me
[probe] PASS bearer write PUT profile
[probe] PASS financial POST invalid payload rejected (sent once)
[probe] PASS logout clears credentials
[probe] PASS fresh login
[probe] PASS final logout
[probe] RESULT ALL PASS
```

The independent review of the original driver/result confirms a browser request-path list containing **one POST /api/transactions**, a real GET /api/auth/me, a CSRF fetch before registration and another before the later login, plus OPTIONS preflights. The probe itself does not count the financial POST; the retained request list supplies that narrower corroboration.

Execution: a Flutter web build was served at `http://127.0.0.1:8765/`; the original driver launched installed Google Chrome headlessly through puppeteer-core. No login/register form, route or app page was driven. Browser-managed cookies plus the explicit CSRF header are supported by successful registration through the production default client. The runtime is cross-origin by port but same-site; cross-site/TLS behavior is not established.

Driver/source limits:

- The driver prints PASS/FAIL/RESULT and a list of request methods/paths; it does not export a HAR or response headers/statuses.
- It does not convert a FAIL/timeout result into a robust nonzero CI exit code. Here the explicit eight PASS lines and ALL PASS are present; shell exit0 alone is not used as proof.
- Profile PUT completion does not verify persistence of every mapped profile field. Final logout has no separate remote-revocation assertion.
- The exact original Dart and driver source are now available in the recovered transcript/package, but the built bundle, dependency/runtime manifest and historical source hashes are not. **No claim of immediately reproducible identical historical browser bytes is made.** No browser build was recreated during this review.

### Runtime identity — historical cross-check, not a current availability claim

| Field | Corroborating evidence |
|---|---|
| Backend source | Read-only Git HEAD matches accepted `d4f2b2b8b17278c67c02e9d575343f2757f45409`; branch feat/ai-interface |
| Project/run | `bbit-fe-sec-01` / `fe-sec-01`, recorded in handoff and `backend/target/bbit-runs/fe-sec-01/runtime.txt` |
| Image | `sha256:e2938b4bf3b891d4fac4b06166f8730a858c82453286d4c3c417bd6bc94e3095`, agrees across original docker-inspect output, handoff and ownership record |
| Container | `80f02f4623c705915da07f18347679d46ccc1b897c433d25cc395f6a1f69fd15` in ownership record; matching handoff prefix |
| URL | `http://127.0.0.1:62546/api`; ownership-record port62546 and original request/build commands agree |
| Historical readiness | Original health200/UP, container healthy, /auth/csrf200 and register without CSRF403; old port53784 did not answer |
| Current backend worktree | Only untracked handoff and runtime.sh observed, matching the stated boundary; no backend mutation performed |
| Current runtime availability | **UNVERIFIED by this reviewer.** No Docker start/restart/stop/status command or live HTTP probe was issued |

The ownership record is an operational artifact, not cryptographic proof that a source commit produced an image. Combined source/record/output agreement supports scoped historical identity; there is no claimed reproducible image-build attestation.

## 6. Contract provenance and documentation scope

The following frontend copies were independently compared with `git show d4f2b2b:<original-path>` in the read-only backend. **All five matched** after line-ending and trailing-newline normalization:

| Frontend snapshot | Accepted backend path |
|---|---|
| `FRONTEND-BACKEND-CONTRACT.md` | `docs/FRONTEND-BACKEND-CONTRACT.md` |
| `FRONTEND-FINANCIAL-ACTION-CONTRACT.md` | `docs/FRONTEND-FINANCIAL-ACTION-CONTRACT.md` |
| `FRONTEND-BACKEND-CONTRACT-REVIEW.md` | `docs/FRONTEND-BACKEND-CONTRACT-REVIEW.md` |
| `GB-05S-REVIEW-REPORT.md` | `docs/group-budget/GB-05S-REVIEW-REPORT.md` |
| `GB-05S-IMPLEMENTATION-REPORT.md` | `docs/group-budget/GB-05S-IMPLEMENTATION-REPORT.md` |

The runtime handoff copy also matched the backend's **current uncommitted** handoff after line-ending normalization. It is not part of the accepted commit. These comparisons do not certify current service availability.

Relevant authoritative statements:

- Main contract:47–79 and 448–454 — cookie/Bearer precedence, bootstrap CSRF, SESSION/CSRF association, rotation caveat and actor/generation isolation.
- Financial-action contract:20–39 — do not treat timeout as non-commit; no blind replay; keep the same operation key/body where that API supports it.
- No backend security architecture or business implementation was re-reviewed or modified.

Documentation evolution is visible: the FE-SEC-01 report still labels live integration pending and reports17/22; FE-SEC-02/02L and original later results supersede those historical claims. R-02 identifies the separate stale README runtime paragraph.

### Three unrelated baseline failures

Retained original evidence shows:

1. Earlier with-change failure listing contains the three named failures.
2. The baseline command stashed only `lib/core/services/api_client.dart` and `test/api_client_session_test.dart`, ran **only** `test/unit_test.dart` and `test/persistent_header_test.dart`, then restored the stash.
3. Its filtered output is **+41 -3**, listing the same three failures.

Those historical commands were inspected; **the reviewer did not stash, restore or rerun them**.

| Failure | Evidence / interpretation |
|---|---|
| GetDashboardSummary calculates totals for demo user | Expected >0, actual0 in retained detail |
| Personal Finance fixed header / single scroll region | Retained failure name and Bad state/no-element detail in recovery package |
| Header proportion1280×800 | Retained failure name; the implementation report gives 50.70 versus <50, but that exact numerical comparison was not corroborated in the recovered filtered output |

The baseline comparison was a **two-file test run, not a whole-suite baseline run**. The FE-SEC-01 report's wording that “the full suite failed the same three” overstates that comparison. The evidence supports separating these named failures from the auth regression result; it does not prove every possible full-suite failure is unrelated. The month-boundary explanation remains an unconfirmed hypothesis.

An intermediate whole-lib formatting run also exists in the transcript: it showed23 passing auth tests but **9 analysis issues**. Its unrelated formatting changes were subsequently restored; a later clean analyzer +23 run is retained. That contaminated intermediate run is not used as the accepted clean evidence.

## 7. Additional executions performed by the reviewer

### Focused authentication suite

```powershell
flutter test --no-pub --reporter expanded test/api_client_session_test.dart test/api_client_unauthorized_test.dart test/auth_persistence_test.dart
```

**Result: 23 passed, 0 failed, exit0.**

```text
00:00 +23: All tests passed!
```

Reason for the bounded rerun: the initial reports omitted artifact paths and mixed historical17/22 with current18/23 counts, while the live test changed after earlier execution. Testing the current three focused files directly resolved current assertion/execution uncertainty without touching the Java runtime or full suite.

The first sandboxed invocation produced no test output and was interrupted; it is **NOT RUN to a test result**, not a test failure. The same targeted command subsequently ran outside the sandbox with execution approval and completed successfully.

### Origin diagnostic

Temporary file: `.dart_tool/fe_sec_r_origin_probe_test.dart`, created solely for the R-01 check and **deleted after execution**. It used a MockClient and dummy credentials; no permanent test file or network endpoint was changed.

```powershell
flutter test --no-pub --reporter expanded .dart_tool/fe_sec_r_origin_probe_test.dart
```

**Result: 1 diagnostic passed, exit0**, proving the unsafe observed behavior described in R-01. The useful assertions were:

```dart
expect(seen.length, 2);
expect(foreign.url.host, 'other.example.invalid');
expect(foreign.headers['cookie'], isNull);
expect(foreign.headers['X-XSRF-TOKEN'], 'test-csrf');
```

The diagnostic deliberately asserts what the current implementation did. The future permanent regression must instead assert that the API token cannot reach that origin.

No other test suite, analyzer, build, browser or live backend scenario was rerun by the reviewer. Existing analyzer results were verified from retained outputs, not represented as a fresh reviewer execution.

## 8. Missing historical evidence and deferred work

### Precisely what remains unavailable

The implementer's recovered package and original transcript preserve **filtered execution output**, not complete raw stdout/stderr. Missing/unavailable:

- Unfiltered stdout/stderr and direct Flutter process exit status for historical foreground test/analyzer pipelines. A grep/tail pipeline's status is not Flutter's status.
- Historical SHA-256 manifest for the uncommitted frontend inputs at each execution.
- Deleted compiled browser bundle and a complete build/dependency/browser-version manifest.
- Browser HAR/full response headers/statuses/cookie trace beyond the driver's printed request-path list.
- Original desktop log deleted after execution; only retained task-output error/exit1 excerpts survive.

The exact deleted browser probe **source is no longer wholly missing**: its original creation command and a byte-equivalent normalized text copy were found and compared. It was not reconstructed by the reviewer. Chrome8/8 is therefore supported by original source plus original output, with the artifact/manifest limitations above.

These limits prevent a claim of complete historical reproducibility or full deployment acceptance. They do not erase the explicit historical runner summaries or the new independent23/23 result.

### Deferred scenarios — not required merely to broaden this scoped milestone

| Scenario | Status / minimum future purpose |
|---|---|
| Windows desktop native Flutter shell | NOT RUN; build attempt stopped at missing Visual Studio toolchain, before probe code |
| Android/iOS | UNVERIFIED; no emulator/device execution; physical devices cannot use the loopback URL directly |
| Login/register UI forms | UNVERIFIED; current Chrome probe drives client code in an empty Flutter shell |
| Natural session idle expiry | UNVERIFIED; injected stale token is a separate, narrower scenario |
| Real-backend concurrent bootstrap/login/register | UNVERIFIED; stub single-flight test only |
| Successful financial mutation | UNVERIFIED; invalid400 request is rejection/non-replay evidence |
| Financial business403 on real backend | UNVERIFIED; stub403 behavior does not replace that scenario |
| TLS/Secure cookies/reverse proxy/cross-site deployment | UNVERIFIED; retained browser run was local plain-HTTP, same-site across ports |
| Browser stale-CSRF recovery | UNVERIFIED; current stale injection ran on native Dart |
| Real storage/reload/session-revocation semantics | Only scoped local clearing/restore assertions and retained observations; no blanket product guarantee |

**No additional live execution is needed to establish or correct R-01.** If the historical live evidence later needs refreshing, the smallest useful run is the existing four-test native live file against an owner-confirmed runtime, capturing unfiltered stdout/stderr, direct process exit status and current source hashes. That would create disposable accounts and therefore needs the runtime owner's authorization. It is not requested or performed here. A browser refresh would additionally need a reviewed/restored probe entry and retained build inputs; no browser rebuild is authorized by this review.

## 9. Mandatory remediation and checkpoint recommendation

Mandatory before the scoped frontend checkpoint:

1. **R-01:** constrain the new CSRF credential to the configured API origin and add the off-origin POST regression.
2. Rerun only the affected focused authentication tests and that regression.
3. Review the resulting exact frontend diff for preservation of one-send, generation and cookie behavior.

Documentation follow-up: correct R-02 and retain the recovered-evidence limitations, including the **two-file** baseline comparison scope. This does not call for a full-suite rerun or platform expansion.

Until R-01 is closed: **PARTIAL; no local checkpoint recommendation.**

## 10. Final integrity and concurrent artifacts

At **10:35:38 +07:00**, all **179 beginning-baseline Dart/Markdown/pubspec files** still matched their recorded SHA-256 values, including all 123 lib Dart files and the permanent tests. Branch and HEAD remained unchanged; the tracked delta was still the same two files with 223 insertions / 61 deletions. The temporary origin diagnostic no longer existed.

Concurrent work added the evidence-recovery package and `docs/FRONTEND_DATA_INTEGRITY_AUDIT.md` during this review. These were preserved; no authorship or modification of those files is claimed by the reviewer. The recovered source/driver text was separately inspected and matched to the original transcript as described above. The only intentional persistent reviewer write was this report; targeted test runs also used normal ignored tool caches.

No implementation, permanent test update, commit, push, GB-06 or P3-FINAL-07 was performed. Stop for human review and approval.

## 11. FE-SEC-R.1 — Independent origin-confinement closure

**Date: 2026-12-01, Asia/Saigon. Final verdict: PARTIAL. No local checkpoint recommendation.** Direct off-origin request rejection is corrected, but CSRF bootstrap still follows redirects outside the configured API origin and accepts foreign credential state. This remaining scoped blocker must be corrected before closure. R-02 and baseline-comparison wording are closed.

### Exact reviewed remediation delta

Repository/branch/HEAD remain `fe`, `refactor/duy/theme`, `1e6cc149013e854716e925494ea315273800520a`. Reviewed FE-SEC-03 against the preceding independently reviewed snapshot, rather than treating the entire uncommitted diff against HEAD as remediation:

- `lib/core/services/api_client.dart`: adds `_originKey` and replaces the origin comparison; rejects off-origin session-managed requests at the beginning of `_send`; sends session-managed ordinary requests through `_sendNoRedirect` using `http.Request.followRedirects=false`. The tracked two-file production diff against HEAD is now 260 additions / 61 deletions, compared with 223 / 61 before remediation: a net 37-line increase. The base-URL file is unchanged from the prior review.
- `test/api_client_session_test.dart`: 17 additional cases (18 → 35), plus strengthening the existing cross-origin GET assertion to require no foreign request. Covers direct-origin rejection, established session/Bearer requests, same-origin bootstrap, exact origin matching and ordinary-request redirect scenarios.
- `docs/backend-reference/README.md`: replaces obsolete current-runtime wording with historical versus last-verified identities and explicitly unverified current availability.
- Appended baseline-scope clarifications in `docs/FE_SEC_01_IMPLEMENTATION_REPORT.md:78`, `docs/FE-SEC-02-INTEGRATION-REPORT.md:89` and `docs/evidence/FE-SEC/README.md:52`. Original historical evidence remains preserved.
- FE-SEC-03 report and its separate execution evidence were inspected. No backend operations or implementation edits were performed by this reviewer.

### Current hashes and retained execution verification

Each of the five entries in `docs/evidence/FE-SEC/fe-sec-03/source-sha256-at-execution.txt` was recomputed independently; **all matched current source**:

| File | SHA-256 |
|---|---|
| `lib/core/services/api_client.dart` | `B085E68D47E096BB3A3996F9CE831477765859194CD5C40296124D8D29FA4DCA` |
| `lib/core/constants/api_constants.dart` | `8770713F5CBA8FB13D8EF0E3E1594284AF8D169AC7BF597656F85EEB781E8F46` |
| `test/api_client_session_test.dart` | `34BCB25D555FD087CF0F5C11B19BC03615B97CC6C9D8E7C8F3D08330361CAB31` |
| `test/api_client_unauthorized_test.dart` | `207E85613E081E368DA4FCEC24D90C4609AB3ADA28F218B32F303FDAAAA4FC54` |
| `test/auth_persistence_test.dart` | `83F8E957130B7F965F73BEEC11C46EEB055F406B68291EDADE8313467DF5EFA2` |

Retained remediation execution window: **03:43:59–03:44:08 UTC (10:43:59–10:44:08 +07:00)**. The unfiltered focused-test output ends `+40: All tests passed!`; its separate direct-status file says `exit=0`. The command was:

```text
flutter test --no-pub --reporter expanded test/api_client_session_test.dart test/api_client_unauthorized_test.dart test/auth_persistence_test.dart
```

This is **35 + 2 + 3 = 40 tests**. The analyzer output says no issues and its direct-status file also records `exit=0`. These are verified retained FE-SEC-03 results for matching source hashes, **not tests rerun by this closure reviewer**. Source review and the diagnostic below explain why 40 passing tests do not establish complete redirect confinement.

### R-01 status — PARTIALLY CLOSED; bootstrap redirect remains a mandatory blocker

**Direct requests: CLOSED.** In `api_client.dart:184–190`, the origin guard runs before generation capture, CSRF fetch, header construction or send. Scheme/host/effective-port comparison rejects relative URLs, non-HTTP schemes, changed scheme/port and suffix/userinfo host tricks used in the regression. Legitimate inspected production call sites use `ApiConstants` API URLs and remain same-origin. Legacy injected clients without session support retain their prior policy. Rejecting all ordinary redirects also rejects legitimate same-origin redirects; no inspected API caller relies on following one.

**Ordinary-request redirects: CLOSED by source and scoped tests.** `_sendNoRedirect:231–241` sets followRedirects=false. The GET/POST matrix covers 301/302/303/307/308; the separate303 case asserts one send, a surfaced error and no foreign hit. Some matrix assertions iterate over foreign requests and can pass with no such requests, so they alone are not a complete no-follow assertion. The helper itself and the explicit303 assertion supply that evidence. Installed `http-1.6.0/lib/src/browser_client.dart:96` maps false to fetch redirect='error'; this is source inspection only, not new browser execution.

**CSRF-bootstrap redirects: OPEN — P2, independently confirmed.** `api_client.dart:157–169` still executes:

```dart
final res = await _client
    .get(uri, headers: _buildHeaders(uri, withBearer: false))
    .timeout(ApiConstants.timeout);
_captureCookies(res, uri);
// The response's token/headerName are then cached.
```

This bypasses `_sendNoRedirect`. The initial URI is correctly API-origin, but the HTTP transport may follow its Location to another origin. Response cookies are then attributed to the original API URI, and a foreign token is cached as authoritative API bootstrap state.

One targeted diagnostic used the actual native http.Client and two in-process loopback HttpServers on different ports:

1. API-origin GET /seed installed a dummy API SESSION cookie.
2. API-origin GET /csrf returned302 to the other server.
3. The foreign server returned a dummy token and `Set-Cookie: SESSION=foreign-session`.
4. The original API POST /write received the foreign token and foreign SESSION cookie.

**Observed, exit0:**

```text
CONFIRMED bootstrap followed foreign redirect; foreign received cookie=false; foreign response token accepted=true; foreign cookie accepted=true
00:00 +1: All tests passed!
```

This diagnostic intentionally asserts the observed defect; it is not a passing safety regression. No cookie reached the foreign server on this installed transport, and this result does **not** claim otherwise. It proves the remaining acquisition/response-provenance bypass. A hostile or misconfigured bootstrap redirect can populate API credential state from an unauthorized origin. No current backend redirect or UI exploit was demonstrated; no backend was contacted.

**Minimal remaining correction, not implemented:** apply the no-follow policy to CSRF acquisition too, surface the3xx without accepting its token/cookies, and keep the original write unsent. Add a permanent bootstrap-redirect regression asserting zero foreign hits, no imported credential state and no original write after the bootstrap rejection. Preserve the current single-flight/generation checks and no-replay policy. This is within the existing remediation boundary, not a request for broader authentication architecture changes.

### Permanent regression and preserved behavior

- The fresh off-origin POST regression (`test/api_client_session_test.dart:342–355`) detects the original direct leak: it requires an origin error, no foreign request **and no API bootstrap**. The preceding implementation would perform bootstrap/send and fail these assertions.
- Established-session POST/PUT/PATCH/DELETE, Bearer GET/POST, default-port normalization and scheme/host separation are covered.
- The same-origin test checks cookie/token presence and refresh; the stub rejects a mismatched pair. Existing successful register/login cases still pass.
- The generation, single-flight, Set-Cookie and one-send/no-replay logic is preserved; the matching-source40-test run includes those existing assertions. Single-flight on the real backend remains deferred, as before.
- No permanent test covers redirecting **GET /auth/csrf**. Ordinary /redir tests cannot establish that path's confinement.

### R-02 and documentation closure

**R-02: CLOSED.** Backend-reference README now labels port53784/old image historical, and62546/new image last verified at the historical execution time. It does not assert current runtime availability and points to the dated handoff/owner.

**Baseline wording: CLOSED by explicit appended corrections.** All three requested documents identify the comparison as two files, not the full Flutter suite. The original imprecise sentence remains as historical text with an explicit correction; it is no longer accepted as a whole-suite baseline claim. The date hypothesis remains unconfirmed.

### Additional executions, limitations and gate

The sole new test execution was the bootstrap-redirect diagnostic:

```text
flutter test --no-pub --reporter expanded .dart_tool/fe_sec_r1_bootstrap_probe_test.dart
```

It exited0 with one confirming diagnostic. Its temporary file was removed; no permanent test or implementation file was changed. The40-test suite and analyzer were not needlessly repeated after verifying their source hashes, raw output and direct status.

The independently corroborated native4/4 and Chrome8/8 from FE-SEC-02 are reused only for unaffected historical behavior. **They predate FE-SEC-03 and are not executions of this remediation snapshot.** No full-suite, browser, backend live, Docker, commit, push or next-milestone execution occurred. Windows/mobile/UI, natural expiry, live concurrent bootstrap, successful financial mutation, financial business403 and TLS/cross-site deployment limitations remain unchanged.

**Final: PARTIAL.** R-01's direct path is fixed, but its bootstrap redirect boundary remains open. Do not checkpoint the scoped origin-confinement closure until that path and its regression are corrected and independently checked. Stop at human review and approval.

## 12. FE-SEC-R.2 — Final redirect protection closure

**2026-12-01, Asia/Saigon — PASS (scoped). R-01 is fully CLOSED.** This verdict supersedes section 11's PARTIAL verdict for the FE-SEC-03.1 snapshot identified below. R-02 and the baseline-comparison wording remain closed. **A local frontend FE-SEC checkpoint is recommended for human approval; none was created.**

### Reviewed delta against section 11

Branch and HEAD remain `refactor/duy/theme` and `1e6cc149013e854716e925494ea315273800520a`; remediation is uncommitted. Review was confined to the FE-SEC-03.1 changes recorded in the appended portion of `docs/FE-SEC-03-REMEDIATION-REPORT.md`:

- `api_client.dart:157–183`: bootstrap now calls `_sendNoRedirect` instead of `_client.get`, retains the timeout and generation check, rejects non-2xx status, decodes and validates a nonempty string token, and only then captures cookies and stores token/header state.
- `api_client.dart:259–273`: session-managed health checks now enforce the configured origin and no-redirect transport too. Health sends no credentials and imports no state.
- `test/api_client_session_test.dart`: 35 → 43 cases, adding five bootstrap redirect codes, two invalid-bootstrap-response cases and one health-origin case. Previous assertions remain.
- The base-URL configuration and the other two focused test files are unchanged from the preceding verified snapshots. New execution artifacts are under `docs/evidence/FE-SEC/fe-sec-03.1/`.

### Dispatch and credential-state verification

| Path / invariant | Reviewed evidence | Closure |
|---|---|---|
| Ordinary session-managed requests | `_send:198–204` checks origin before acquisition/attachment; `226–227` uses the no-redirect helper | PASS; prior direct-origin correction preserved |
| CSRF acquisition | `_fetchCsrf:158–165` targets the configured CSRF URL (which defines the API origin), sends without Bearer through the no-redirect helper | PASS; section 11's bypass removed |
| Redirect transport | `_sendNoRedirect:245–255` creates http.Request with followRedirects=false and performs one underlying send | PASS; used by all three session-managed dispatch paths |
| Health | Origin check followed by no-redirect GET with empty headers and no state import | PASS |
| Remaining raw _client.get/post/put/patch/delete calls | Reachable only in non-session legacy branches | No session-managed bypass found |
| Bootstrap acceptance order | Generation check → successful HTTP status → JSON parsing/map-token validation → cookie capture → token/header assignment | PASS; rejected/invalid bootstrap cannot import its response credentials |
| Failure propagation | Failed bootstrap throws through the awaited acquisition at `_send:212–215`, before the ordinary send | PASS; original write remains unsent |
| Generation and single-flight | Existing request-generation checks and `_ensureCsrf:143–154` shared-Future logic preserved | PASS within the previously established scope |
| No replay | No retry loop added; bootstrap and ordinary sends remain single dispatches | PASS |
| Same-origin authentication | Existing register/login and explicit-retry cases remain in the matching-source focused run | PASS |

“No foreign credential state imported” is supported both by preventing any request to the redirect destination and by rejecting the API's own 3xx response before cookie capture. This is stronger than merely checking whether the HTTP library happens to suppress cookies while following a redirect.

Bootstrap body validation here means successful JSON with a nonempty string token; optional nonempty string headerName is accepted, otherwise the existing default remains. It is not a general schema-validation claim for every API response. Ordinary API response processing remains outside this narrow bootstrap-validation change.

### Permanent regression review

`test/api_client_session_test.dart:460–490` now exercises bootstrap redirects **301/302/303/307/308** with the real native http.Client and two in-process loopback servers. For each code it:

1. Establishes an API SESSION cookie, then redirects the next /auth/csrf.
2. Requires the corresponding surfaced status error and exactly one additional bootstrap.
3. Asserts the foreign server log is empty and its CSRF fetch count is zero.
4. Asserts **zero original login POSTs**.
5. Removes the redirect and explicitly retries; the login succeeds with an API-issued token and a SESSION cookie, without the redirect-response cookie, and exactly one login POST.

These assertions detect the original section 11 defect: the former automatically followed bootstrap would contact the foreign server and would not surface the original 3xx as required. This conclusion follows from the inspected assertions and the independently executed diagnostic already recorded in section 11. The implementer also reports a transcript-only mutation check; this closure does **not** represent that mutation check as an independently executed or separately verified raw artifact.

At `493–511`, the two invalid-response cases verify no original write, no bootstrap replay and no imported rejected-response cookie before a later explicit successful attempt. Precisely, “empty” supplies a **200 JSON object with no token**, not an empty byte body; “fail” supplies HTTP500. The implementation also parses JSON before importing cookies, so malformed JSON rejects before state acceptance.

The retained suite includes existing same-origin pairing, generation isolation, single-flight acquisition, origin normalization, Set-Cookie, invalid-Bearer and financial non-replay assertions. No unrelated tests or financial business semantics were re-reviewed.

### Execution-time hashes, output and direct status

All five current hashes were independently recomputed and match `fe-sec-03.1/source-sha256-at-execution.txt`:

| File | Current / execution SHA-256 |
|---|---|
| `lib/core/services/api_client.dart` | `02B5F549FE9CC8A38E966ACFE7BFCB91F1D3F85105EE3543DA3D29E5C356953D` |
| `lib/core/constants/api_constants.dart` | `8770713F5CBA8FB13D8EF0E3E1594284AF8D169AC7BF597656F85EEB781E8F46` |
| `test/api_client_session_test.dart` | `CA953069D1521EEE62366094C6904664EC29BA7DECC8B90115154A3D8B90A375` |
| `test/api_client_unauthorized_test.dart` | `207E85613E081E368DA4FCEC24D90C4609AB3ADA28F218B32F303FDAAAA4FC54` |
| `test/auth_persistence_test.dart` | `83F8E957130B7F965F73BEEC11C46EEB055F406B68291EDADE8313467DF5EFA2` |

Retained execution window: **2026-12-01 04:09:42–04:09:51 UTC / 11:09:42–11:09:51 +07:00**.

- `focused-tests.stdout-stderr.txt` was inspected: **+48: All tests passed!**, including all five bootstrap-redirect cases and both rejected-bootstrap cases.
- `focused-tests.exit-status.txt`: **exit=0**, recorded as the direct process status without a filtering pipeline.
- Focused command: `flutter test --no-pub --reporter expanded test/api_client_session_test.dart test/api_client_unauthorized_test.dart test/auth_persistence_test.dart`.
- Count: **43 + 2 + 3 = 48**.
- `analyze.stdout-stderr.txt`: **No issues found! (ran in 1.9s)**; `analyze.exit-status.txt`: **exit=0**.

These are verified retained remediation executions for matching current files, not newly executed tests by this reviewer. Current hash comparison does not independently prove every intermediate historical file state; it ties the present review to the retained execution manifest.

### Additional executions, limitations and approval gate

**Additional tests/diagnostics executed in FE-SEC-R.2: NONE.** Source review plus matching hashes, permanent assertions, unfiltered output and direct statuses resolved the scoped uncertainty. No full-suite, browser or live backend rerun was necessary.

The independently corroborated historical native4/4 and Chrome8/8 remain reusable only for unaffected behavior. **They are not tests of the FE-SEC-03.1 snapshot.** Browser redirect enforcement remains supported by the previously inspected http1.6.0 source policy, not a new browser execution. Prior Windows/mobile/UI, natural-expiry, real-backend concurrency, successful financial mutation, financial business403, limited native cookie-jar and TLS/cross-site limitations remain unchanged. Legitimate same-origin redirects are intentionally rejected; non-session injected clients retain their documented legacy behavior.

**Final verdict: PASS (scoped); R-01 fully closed, no mandatory scoped blocker remains. Recommend the local frontend checkpoint for human approval.** Only this review report was appended; no implementation/permanent-test change, backend operation, commit or push was performed. Stop at the human approval gate.



