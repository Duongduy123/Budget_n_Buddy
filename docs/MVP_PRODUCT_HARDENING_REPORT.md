# MVP product hardening report

2026-12-02 (Asia/Saigon). Assignment MVP-PRODUCT-HARDENING. Workspace `D:/HCMUT/K261/dath-cnpm/ass/BudgetBuddy_Product`, branch `feat/product-hardening`, common MVP checkpoint `370c6f5c9d98684df69d18c26aed38c8e7fb0483`. **The reviewed implementation and the PRODUCT-FINAL-CLOSURE are recorded in one local Product checkpoint commit `feat: complete BudgetBuddy product hardening` on this branch (exact SHA in the handoff message; a commit cannot contain its own SHA). Nothing was pushed or deployed.** Results are labelled **PASS / FAIL / NOT RUN / UNVERIFIED** and attributed to the tree they were measured on. Approved D1-A, D2-A and the Future Development exclusions are unchanged.

**Recommendation:** hand the source snapshot to Sol for integrated acceptance and to the Human Owner for a Product checkpoint decision using the reviewed manifest ([PRODUCT_HARDENING_CHECKPOINT_SCOPE.md](checkpoints/PRODUCT_HARDENING_CHECKPOINT_SCOPE.md)). Not claimed: real Cloudinary upload, real FCM delivery, Android/iOS build or device run, live HTTPS release runtime.

## 1. Phase status

| Phase | Result |
|---|---|
| 1 Endpoint integration, authentication, CSRF | **Done, live-verified** (53/53). Two backend defects and four frontend defects fixed; no endpoint mismatches found |
| 2 Skeleton loading and performance | **Done.** Skeletons on every screen with a real first-load state; cold-boot duplicate reads removed; latency/frame metrics **UNVERIFIED** |
| 3 Notification system | **Done, live-verified** (61/61, simulated push). Real device delivery **NOT RUN** |
| 4 Avatar upload and Cloudinary | **Implemented.** Server and client verified with a test double and without Cloudinary variables; **real Cloudinary upload NOT RUN** (no credentials) |
| 5 OpenAPI / Swagger | **Done, live-verified.** 144 operations, deterministic export, release restriction covered by release tests |
| 6 Mobile compatibility | **Source/config fixes done and statically validated.** Android build and device run **NOT RUN** (no Android SDK); iOS not buildable on Windows |
| 7 Documentation | **Done.** 19 report-reference documents + README entry point |
| 8 Validation | **Done** (section 10) |

## 2. WIP transfer verification (relocation from the frozen original checkout)

Sol's handoff manifest (`docs/checkpoints/PRODUCT_HARDENING_WIP_HANDOFF.md` in the original checkout) listed 57 WIP paths and a tracked patch (SHA-256 `2cdc3f91…641b56`). Performed in the Product worktree only: patch hash verified; `git apply --check` passed; patch applied (22 modified files, +523/−19); 35 untracked files copied after each source hash matched the manifest. **Result:** all 57 paths present; content identical to the stopped state (five files differ only in line endings because the Product worktree has `core.autocrlf=true`); all 97 MVP files that the checkpoint contains were identical to the WIP; the original checkout was byte-identical to its pre-stop snapshot (158 hashed entries) after the transfer. Excluded as designated: the three regenerated Windows plugin files, Sol's checkpoint scope file, build output, runtime locks and credentials. Work resumed from the stopped state (workers were resumed, not restarted). Note: the original checkout still contains earlier copies of some documents; they were left untouched.

## 3. Phase 1 — endpoints, authentication, CSRF

**Method.** Every Flutter API call was traced to controller mappings and DTOs (frontend audit and backend audit independently); Spring Security 6.3 (Boot 3.3.5) configuration, CSRF repository/handler, filter order, session lifecycle and CORS were exercised live.

**Findings and fixes**

| Finding | Fix |
|---|---|
| `GET /v3/api-docs.yaml` returned 401 (matcher covered only `/v3/api-docs/**`) | `SecurityConfig` matcher fixed |
| Framework errors (415 unsupported media type, 405, bad path/parameter, unknown route) were swallowed into opaque 500s | `GlobalExceptionHandler` now returns 415/405/400/404; unexpected errors remain an opaque, logged 500 |
| No multipart client existed | `ApiClient.postMultipart`: API-origin only, no redirects, CSRF header only for a cookie session, one send, no replay, account-generation fence, boundary-only Content-Type, unreadable 2xx = unknown outcome |
| `PUT /auth/users/{id}` sent `avatarUrl` | no longer sent; the backend also ignores it |
| Session restore wiped the stored token on timeout/5xx | only a real 401 clears it |
| Wrong credentials showed a raw exception string | clear Vietnamese messages separating rejected credential / security rejection / network |
| Endpoint audit | **no** wrong endpoint, field or status mismatch found on either side |

**Live verification (fresh runtime `hardening-01`, disposable users): 53/53 PASS.** CSRF required for cookie-session mutations incl. multipart (missing/invalid → 403); valid Bearer exempt; invalid Bearer never falls back to a cookie identity; token rotation after login/register/logout; account-switch isolation; expiry and recovery; credentialed CORS with explicit origins and no wildcard; OpenAPI endpoints. Release profile (Secure cookies, explicit HTTPS origins, docs disabled, unsafe-config refusal) is covered by the existing release tests; a **live release runtime needs HTTPS and was NOT RUN**. CSRF was not disabled and CORS was not widened. Environment/profile guidance (development, isolated integration, production; same-origin preferred): FE/BE contract and report-reference 10.

## 4. Phase 2 — skeleton loading and performance

**Skeletons.** One small kit (`core/widgets/skeleton/skeleton.dart`): one bounded pulse per section, static under reduced motion, muted when offstage, no blur. Applied to first load of Home, Activity, Wallet, Events, group list/detail ledger, Personal Finance (per section), debts and the notifications inbox; geometry mirrors the content. A background refresh keeps loaded data (Activity shows a thin refresh bar); empty and error states are unchanged; Profile has no loading state (session data) and was left alone. Fake `0 ₫` amounts and a `0/8 ví` pill that appeared before first data are replaced by bones. Verified with a deleted scratch widget test (30 s response delay; 390x844, 360x640 at 1.5x text, 1280x800: bones, no amounts, no overflow, static under reduced motion). **The skeleton moment was not eyeballed in a live browser: UNVERIFIED visually.**

**Header test.** The pre-existing 1280x800 `persistent_header_test` failure is fixed in layout code (Home fixed header measured 50.3% of the viewport; `HomeHeroHeader` now uses a 12 dp gap above the hero on viewports shorter than 820 dp; 49.8%); the test file is unchanged.

**Request counts (exact, Chrome network log / recording client; details and method in `docs/evidence/MVP-HARDENING/performance.md`).**

| Journey | Before (checkpoint build) | After |
|---|---|---|
| Cold boot of Home (frontend B harness) | 19 requests | 14 |
| `/trips`, `/notifications`, `/wallets`, `/transactions`, unread-count at boot | 2 each | 1 each |
| Open Activity | 8 | 1 |
| Cold boot on the final integrated build (my independent run) | — | 13 API GETs (+4 CORS preflights), each endpoint once |

Changes behind the numbers: tabs built on first selection; non-forced notification/trip loads join a read in flight; wallet reads coalesce for boot callers only (`loadWallets(coalesce: true)`); independent dashboard/notification reads run concurrently; the month-budget read is shared for a 500 ms burst only in production (`main()` sets it; default is in-flight sharing, so tests stay cold) and is cleared around any budget write. No cache framework, no state-management change; actor isolation and authoritative refresh after mutations preserved.

**Not measured: UNVERIFIED.** UI feedback latency, frame timing, startup time, rebuild counts, layout shift, native-device performance. First-to-last response spans overlapped within noise (machine shared with other work), so **no latency improvement is claimed**.

## 5. Phase 3 — notifications

Reviewed persistence, personal/category/group alerts, payment and offset notifications, workers and leases, push subscriptions and transports, Flutter inbox/controller/routing. **Live PASS 61/61** through the real alert and push workers with simulated transport: personal and category thresholds, group lifetime and group category thresholds (once per breach episode, none on repeat or recovery), debt payment to the right recipients with the receipt id, Vietnamese text, mark-read and unread counts, cross-user denial, account isolation, a closed group target → 404, invalid-device handling per root AGENTS section 2 (UNREGISTERED prunes; 400/401/403 mark failed and keep the subscription; 503/500/429 retry with bounded backoff), no token/credential leakage in logs. Supporting offline suites (scratch copy, disposable DBs): `FcmPushSenderTest` 9, `PushLeasePostgresTest` 5, `alert` package 25 — PASS.

Defects fixed: FCM data payload lacked `paymentId`/`offsetProposalId` (added; `tripId` cannot be added because notifications do not store it); `getUnreadCount` returned a fabricated 0 on a malformed body (now throws; the inbox derives the count from the full list); group-notification routing said "unavailable" before the Event/group lists loaded (loads first, aborts if the account changed); offset notifications went nowhere (open own debts); push clicks now read `paymentId`. Inbox state vs device delivery is separated in the controller and documented. **Not changed:** `GET /push-subscriptions` still echoes the device token to its owner only (Sol's existing test asserts it). **NOT RUN:** real FCM delivery (no credentials/device); the BR-G02 "left member gets no group alert" rule; legacy `localhost:5432`-bound classes. Fail-closed real-FCM policy and simulated mode unchanged; real push setup notes are in `backend/README.md`/FE-BE contract.

## 6. Phase 4 — avatar upload and Cloudinary

**Contract (frozen in `HARDENING_SHARED_INTERFACE.md` §1).** `POST /api/auth/me/avatar` (multipart part `file`: JPEG/PNG/WebP, ≤ 5 MiB, decoded ≤ 4096×4096) and `DELETE /api/auth/me/avatar`; both return the `GET /api/auth/me` user object. Errors: 400 `INVALID_IMAGE`, 413 `IMAGE_TOO_LARGE`, 401/403, 502 `AVATAR_UPLOAD_FAILED` (avatar unchanged), 503 `AVATAR_STORAGE_NOT_CONFIGURED`.

**Server.** Real-byte validation (magic bytes, header dimensions before any decode, subsampled JPEG/PNG decode, structural WebP check, animated WebP rejected; extension/MIME never trusted; no remote URL input). Server-generated asset id `budgetbuddy/avatars/user-<id>-<random>`; HTTPS 256×256 versioned URL; persisted: `users.avatar_url` + new `users.avatar_public_id`. Replacement: upload → short transaction with the user row locked → delete the old asset after commit, only if its id is in the caller's namespace; if persistence fails after upload the new asset is deleted and the old avatar kept; account closure best-effort deletes the asset. `PUT /api/auth/me` ignores `avatarUrl`. Cloudinary SDK `cloudinary-http5` 2.3.2 behind a small `AvatarStorage` interface; analytics suffix disabled. **Flyway V20** (`V20__user_avatar_asset.sql`): column, namespace CHECK, partial unique index; no earlier migration changed.

**Without credentials** the application runs normally and upload returns 503; nothing is fabricated or stored. **Client.** `AvatarSheet` (gallery, camera where supported, unsaved preview, explicit save, remove with confirmation, "Kiểm tra lại" after an unknown outcome), type detected from the bytes, 5 MB check, error messages per status, profile refreshed from the server response and verified to be the signed-in user, `UserAvatar` (https only, decoded at display size, keyed by URL so replacement shows the new image, existing placeholder as fallback) in the profile hero and header button.

**Verification.** Without Cloudinary variables, fresh runtime: **7/7 PASS** (503, nothing fabricated, DELETE idempotent, anonymous 401, `avatarUrl` ignored, healthy, V1..V20). Full contract with a throwaway test double kept outside the repository: **53/53 PASS**; validator corpus **27/27 PASS** (spoofed, truncated, oversize bytes/dimensions, decompression-bomb header, animated WebP); URL/config/namespace guard PASS; 52-test regression subset PASS in a scratch copy. Browser: the avatar sheet renders (gallery/camera/disabled save) in the final web build; the native file chooser was not driven. **NOT RUN: real Cloudinary upload/delete, live delivery URL, real upstream error mapping, browser-driven upload.**

**Setup for the Human Owner.** Create a Cloudinary account; set `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET` as server-side secrets (placeholders only in `backend/.env.example`; never committed); allow outbound HTTPS to Cloudinary; allow request bodies of at least 6 MB at any reverse proxy; smoke-test one real upload; rotate the secret if it was ever pasted anywhere. See `backend/README.md` "Cloudinary setup". Limits: legacy `avatar_url` values keep their URL until replaced; the stored original keeps its metadata (only the delivered derivative is stripped); a failed delete leaves an orphan logged by id; WebP is not fully decoded locally (Cloudinary `allowed_formats` is the second check).

## 7. Phase 5 — OpenAPI / Swagger

springdoc-openapi 2.6.0 (already present) reused. `GET /v3/api-docs` (200), `GET /v3/api-docs.yaml` (200), `/swagger-ui.html` → `/swagger-ui/index.html` (200) on profile `postgres`; disabled under `release` (springdoc properties plus the startup guard). Document: **144 operations, 99 paths, every operation summarised** (54 had none); `bearerAuth`, `sessionCookie` and `csrfToken` schemes; public endpoints marked no-auth; whole-VND integers; status codes; payment idempotency; Event vs GroupBudget; statistics; multipart avatar; relative server `/` so Try-it-out hits the serving origin. Swagger works with a Bearer token and does not disable CSRF. Artifacts: `docs/api/openapi.json`, `docs/api/openapi.yaml`, checker `docs/api/check_openapi.py`. **Defect found and fixed at integration:** tag order depended on `Map.of` iteration (different per JVM start) so exports differed; tags are now sorted, the artifacts were regenerated from the corrected build, and the JSON passes the checker against the committed file and the YAML is **byte-identical after a backend restart**. CI procedure and suggested steps: `HARDENING_SHARED_INTERFACE.md` §3.

## 8. Phase 6 — mobile compatibility

`flutter doctor`: Flutter 3.47.6/Dart 3.13.5, JDK 21 present; **no Android SDK** (no `adb`, emulator, AVD, device), no Visual Studio. **Android build, emulator/device smoke and the mobile journeys: NOT RUN.** iOS: configuration inspected/updated; no build or device test is possible on Windows. Defects fixed in configuration only (no Dart change): release manifest lacked `INTERNET` (release APK could not reach the API); `MainActivity` extended `FlutterActivity` but `local_auth` needs `FlutterFragmentActivity`; added `POST_NOTIFICATIONS`, `RECORD_AUDIO` and the speech `<queries>` entry (no camera/storage permission: `image_picker` uses system intents); cleartext HTTP allowed only in debug/profile and only for `10.0.2.2`/`localhost`/`127.0.0.1` (main/release stay HTTPS-only); release signing reads a git-ignored `android/key.properties` (debug-key fallback for sanity builds only); iOS `Info.plist` gained Vietnamese usage strings, `remote-notification` background mode and the display name. Validation: manifests/plist parse and `flutter analyze` is clean; Gradle itself was not exercised. API base URL is build-time (`--dart-define=API_BASE_URL`); a release build without it falls back to a development address, so **release builds must pass an `https://` URL**. Owner decisions not taken: encrypted native token storage (`flutter_secure_storage`), iOS ATS dev exception, iOS push entitlement/APNs key, Bluetooth permissions for voice entry. Prerequisites for CI: `HARDENING_SHARED_INTERFACE.md` §4.

## 9. Phase 7 — documentation

`docs/report-reference/README.md` is the report-preparation entry point for 19 technical reference documents (01 product overview … 19 Future Development; ERD after V20, backend/frontend architecture, workflows with sequence diagrams, authentication/CSRF, notifications, AI capabilities, avatar storage, UI/performance, mobile, evidence, deployment reference to Sol's release documents by path). Discrepancies found and recorded there: the AI `execute-action` endpoint handles only `CREATE_TRANSACTION`, `CREATE_EVENT_BUDGET` and `SAVE_PLAN` although a tool proposes `TRANSFER_WALLET`; `BACKEND_ARCHITECTURE_OVERVIEW.md` still says the schema ends at V18; `data-schema.txt`/`task3_er_diagram.png` are early models. Canonical contract updates: FE/BE contract (CSRF/session/CORS, avatar, OpenAPI, FCM payload), the shared interface document, `PROJECT_STATUS.md`, `CONTEXT_INDEX.md`.

## 10. Validation matrix (fresh, this session, Product tree)

| Check | Result |
|---|---|
| `flutter analyze` | **PASS** — no issues |
| `flutter test` (full) | **PASS — 757 passed, 4 skipped, 0 failed** (includes the previously failing 1280x800 header test) |
| Release web build against `hardening-01` + browser smoke | **PASS**: login, Home, Profile and the avatar sheet render; cold boot 13 GETs; **NOT RUN:** browser-driven upload, skeleton moment eyeballed, avatar failure paths in the browser |
| Live MVP regression (`docs/evidence/MVP-FINAL/live_journeys.py`) on `hardening-01` | **PASS 63/63** |
| Live security/CSRF/CORS/session (`bea_security_checks.py`) | **PASS 53/53** |
| Live notifications/alerts/push semantics (`bea_notification_checks.py`) | **PASS 61/61** (simulated transport) |
| Avatar without Cloudinary variables (`avatar_checks.py --unconfigured`) | **PASS 7/7** |
| Avatar full contract + validator corpus (test double, not in repo) | **PASS 53/53 and 27/27** (backend worker evidence) |
| OpenAPI endpoints, `check_openapi.py`, restart determinism, Swagger UI | **PASS** (144 operations, 99 paths) |
| Flyway on a fresh database | **PASS** — V1..V20 applied (live runtime) |
| Release-profile tests, push/lease/alert suites (scratch copy, disposable DBs) | **PASS**: release 2+3+3, `FcmPushSenderTest` 9, `PushLeasePostgresTest` 5, `alert` 25 (backend worker evidence) |
| Backend Maven suite run by me on the Product tree | **NOT RUN** this assignment (backend verification was live HTTP against the built runtime plus the workers' scratch-copy runs); the MVP-final consolidated run (170/171, one pre-existing HEAD error) is earlier evidence on a different tree |
| Real Cloudinary, real FCM, Android build/device, iOS, live HTTPS release runtime, wrong-password UI journey in a browser | **NOT RUN** |
| Sol's own suites (Release branch) | Reported by Sol; not re-run or added here |

## 11. Contracts, environment and tests for Sol

Single shared document: [HARDENING_SHARED_INTERFACE.md](HARDENING_SHARED_INTERFACE.md) — avatar endpoint/DTO, environment variables (`CLOUDINARY_*`; Firebase `--dart-define`s for mobile), CSRF behaviour, OpenAPI endpoints and release restriction, **migration V20 (expected migration count 19 → 20 in `FlywayMigrationIntegrationTest` and `scripts/compose-smoke/smoke.py`)**, mobile prerequisites, and the exact list of tests/config Sol must add or adjust (§5): MockMvc error-mapping test, OpenAPI CI step using `check_openapi.py`, `FcmPushSenderTest` payload assertion, `BB_TEST_DB_URL` parametrisation of legacy `localhost:5432` classes, 16 backend avatar cases, frontend multipart/avatar/session/login-error/notification tests, lazy-tab/coalescing/skeleton tests, Android CI job and manifest regression guard. No Sol-owned path (`backend/src/test`, `frontend/test`, `frontend/integration_test`, Dockerfiles, Compose, scripts, workflows) was modified in the Product tree. The earlier requested `request_counts_test.dart` edit became unnecessary (production-only burst window).

## 12. Remaining limitations and blockers

1. Real Cloudinary upload/delete and real FCM delivery need credentials (and a device for push): NOT RUN.
2. No Android SDK on this machine: Android build/runtime NOT RUN; iOS needs macOS/Xcode.
3. UI latency, frame, startup and rebuild performance UNVERIFIED; no latency improvement claimed.
4. Skeleton visuals not eyeballed in a live browser; browser-driven avatar upload not run.
5. Native token storage is now platform secure storage (section 15) but the real Android Keystore / iOS Keychain path is NOT RUN; distributable mobile builds must pass an explicit `https://` `API_BASE_URL` (app fails closed; the CI check is Sol's).
6. Live HTTPS release runtime (Secure cookies, proxy/TLS) NOT RUN; release behaviour covered by release-profile tests only.
7. `GET /push-subscriptions` returns the owner's device token (existing behaviour kept).
8. Backend regression on the Product tree depends on Sol's CI (the older `localhost:5432` classes cannot run elsewhere); BE-A saw unrelated fixture failures in three legacy classes in a scratch environment.
9. V20 upgrade from a populated V19 database was not rehearsed (fresh chain verified).
10. Runtime resources: `bbit-hardening-01` (mine; running at `http://127.0.0.1:54903/api` with standalone finance ON and disposable users; teardown `bash scripts/compose-smoke/runtime.sh down hardening-01` from the Product root). The former leftover `bbit-hard-bea-01` was **removed in the closure** after its ownership record and disposable data were confirmed (section 15). Protected `bbit-mvp-final-01`, Sol's `bbrel-*`/`bbit-demo-release-*` and the `budgetbuddy-*` resources were not touched.
11. Three regenerated Windows plugin files in the Product tree are tooling noise from `flutter pub get`; they are excluded from the manifest.

## 13. Future Development (unchanged, not investigated)

Comprehensive **Wallet Movement History**; **shared GroupFund**; **group wallets**; **member contributions**; **fund allocation and transfer between Events**; advanced Event/standalone forecasting; monthly standalone budgets; allocated-share Personal Budget accounting; attach/detach of existing groups to Events; previously deferred optional features. D1-A (gross recorded expense accounting) and D2-A (Wallet Movement History deferred) are preserved.

## 14. Source manifest

[checkpoints/PRODUCT_HARDENING_CHECKPOINT_SCOPE.md](checkpoints/PRODUCT_HARDENING_CHECKPOINT_SCOPE.md) lists every path proposed for a local Product Hardening checkpoint with raw SHA-256 values, the exclusions, and the review gate. **Proposed only: no staging or commit was performed; approval is the Human Owner's.**

## 15. PRODUCT-FINAL-CLOSURE (bounded application closure)

**Secure native token storage (implemented).** `flutter_secure_storage ^11.2.0` (Android Keystore / iOS Keychain) replaces plaintext SharedPreferences token persistence on native targets; Flutter Web persists no token (HttpOnly cookie + CSRF) and never writes to localStorage; non-sensitive preferences stay in SharedPreferences; the legacy plaintext key is deleted on first restore/login/logout and never migrated (one re-login). Design: `AuthTokenStore` interface with `SecureAuthTokenStore` (native) and `WebAuthTokenStore`, injected into `ApiAuthRepo(tokenStore:)`; the existing revision fence and strictly ordered storage queue are unchanged, so a stale login or restore cannot overwrite or restore another account's credentials; logout, session recovery and account-switch isolation are preserved. Failures are explicit and never fall back to plaintext: write failure keeps an in-memory session only (`tokenPersistenceFailed`), read failure behaves as signed out without clearing the stored token (a defect found by scratch verification: the credential-less 401 used to delete a possibly valid token), delete failure is retried once. Android `allowBackup="false"` was added to avoid restoring ciphertext without its key. No backend change, no refresh token. Platform requirements and limitations: `HARDENING_SHARED_INTERFACE.md` section 7.1.

**Distributable mobile releases need an explicit HTTPS API base URL.** `ApiConstants.releaseConfigurationProblem` + `main()` refuse to start a release-mode native build without an `https://` `API_BASE_URL` (inert error screen, no request). The CI/build check (`--dart-define=API_BASE_URL=https://...` mandatory, reject loopback/LAN/plain HTTP) is Sol's (`HARDENING_SHARED_INTERFACE.md` section 7.2).

**Validation.** `flutter analyze`: no issues. Temporary scratch suite 9/9 PASS (not in `frontend/test`; kept as `docs/evidence/MVP-HARDENING/secure-token/secure_token_store_test.dart.sample`). Full `flutter test` after the change: 8 existing tests fail because they assert plaintext SharedPreferences persistence (`auth_persistence_test.dart` 2, `account_logout_test.dart` 6); the exact conversions are listed in section 7.3 of the shared interface and are Sol's (test files are Sol-owned; none were edited). **NOT RUN:** real Keystore/Keychain, Android/iOS builds.

**Abandoned runtime cleanup.** `bbit-hard-bea-01` was inspected first: ownership record `owner=runtime.sh`, `run_id=hard-bea-01`, created in this assignment, container ID matching the record, one volume/network/image of its own, and only disposable `*.test` users (13, none other). It was removed with `docker compose -p bbit-hard-bea-01 down -v` plus removal of its own image; nothing of that project remains. Untouched: `bbit-hardening-01`, `bbit-mvp-final-01`, Sol's `bbit-demo-release-*`/`bbrel-*`, `budgetbuddy-*`. No broad Docker cleanup. Limitation: its stale ownership record remains in the frozen original checkout's ignored `backend/target/bbit-runs/hard-bea-01/` (the original must not be modified); it is local build state, not tracked.

**Contracts.** The FE/BE contract has a closure addendum (native storage, mobile API configuration); the shared interface section 7 is the single list of dependency, environment, migration and test requirements for Sol.
