# 17 — Integration and testing evidence references

**Scope:** where the evidence for each claim lives, what passed, failed or was not run, and on which source tree. Existing test-architecture text: [TESTING_AND_VALIDATION.md](TESTING_AND_VALIDATION.md). State: 2026-12-02. **Three source identities appear below and must not be mixed:** (A) the MVP-final tree (`integration/monorepo` at `92b9a44` + uncommitted work, `bbit-mvp-final-01`); (B) the **Product** tree = checkpoint `370c6f5` + hardening work, uncommitted (runtime `hardening-01`); (C) the **Release** branch `feat/release-engineering` = checkpoint `370c6f5` + test/infrastructure delta, without Product's V20 and hardening code.

## 1. Evidence index

| Evidence | Location | Result |
|---|---|---|
| Milestone reviews GB-01..GB-05S.1, FDI/FE-SEC/P3-INT-01 | `docs/group-budget/*`, `frontend/docs/*` | scoped PASS (historical; see [README](README.md) section 3) |
| MVP-final delivery report (tree A) | [MVP_FINAL_DELIVERY_REPORT.md](../MVP_FINAL_DELIVERY_REPORT.md); `docs/evidence/MVP-FINAL/live_journeys.py` | 63/63 live API journeys; browser smoke PASS |
| Hardening: security/CSRF/CORS/session | `docs/evidence/MVP-HARDENING/bea_security_checks.py`, `bea_security_checks.final.txt` | **53/53 PASS** (tree B, runtime `hardening-01`) |
| Hardening: notifications/alerts/push semantics | `bea_notification_checks.py`, `bea_notification_checks.run2.txt` | **61/61 PASS** (real workers, simulated transport) |
| Hardening: avatar | `docs/evidence/MVP-HARDENING/avatar/` | unconfigured runtime **7/7**; full contract with a throwaway test double **53/53**; validator corpus **27/27**; URL/config guard PASS offline |
| Hardening: OpenAPI | `docs/api/openapi.json|yaml`, `docs/api/check_openapi.py` | 99 paths / 144 operations; generated, deterministic, checker OK |
| Hardening: performance | `docs/evidence/MVP-HARDENING/performance.md` | request counts exact; latency UNVERIFIED ([15](15-ui-design-system-and-performance.md)) |
| MVP regression on the hardened tree | runtime `hardening-01` | **63/63 PASS** |
| Release-engineering test catalogue, runs and report (tree C; read-only reference) | branch `feat/release-engineering`: `docs/MVP_RELEASE_ENGINEERING_REPORT.md`, `docs/testing/TEST_CASE_CATALOG.md`, `TEST_EXECUTION_GUIDE.md`, `docs/evidence/RELEASE-ENGINEERING/` | see section 3 |
| Contracts used as oracles | [FRONTEND-BACKEND-CONTRACT.md](../FRONTEND-BACKEND-CONTRACT.md), [FRONTEND-FINANCIAL-ACTION-CONTRACT.md](../FRONTEND-FINANCIAL-ACTION-CONTRACT.md) | canonical |

## 2. Product tree (B): fresh results, 2026-12-02

| Check | Result |
|---|---|
| Frontend `flutter analyze` | **PASS**, no issues |
| Frontend full `flutter test` | **757 passed, 4 skipped, 0 failed** (the header-proportion failure of earlier checkpoints is fixed by a lib-only layout change; the test file is untouched) |
| Backend live suites on `hardening-01` | MVP regression 63/63; security 53/53; notifications 61/61; avatar unconfigured 7/7; avatar contract 53/53 + validator 27/27 (test double); OpenAPI export deterministic |
| Existing backend tests exercised by the hardening workers | release-profile tests pass (`ReleaseProfileSecurityPostgresTest` 2, `ReleaseProfileStartupTest` 3, `ReleaseSecurityPostgresTest` 3, on a scratch copy of the tree); `FcmPushSenderTest` 9/9; lease tests (`PushLeasePostgresTest` 5, `alert.GroupAlertLifecyclePostgresTest` 9, rest of `alert` 16) 30/30 |
| Browser smoke (release web build on `hardening-01`, independent check) | PASS: login, Home, Profile with the avatar sheet rendering; cold boot 13 API GET requests |
| Full backend suite on the Product tree | **NOT RUN** as one campaign (the testing track runs it after integrating its additions) |
| Real Cloudinary upload; real FCM delivery; live `release` runtime (HTTPS); Android/iOS build or device; browser avatar upload (native file chooser not driven); skeleton moment in a live browser; latency/frame/startup/rebuild metrics | **NOT RUN / UNVERIFIED** |

## 3. Release-engineering results (tree C; the testing track's own report, quoted, not re-run)

From `docs/MVP_RELEASE_ENGINEERING_REPORT.md` on `feat/release-engineering`, measured on the checkpoint without Product's hardening code:

| Item | Result there |
|---|---|
| Backend consolidated run | 70/70 test classes executed; **461 tests, 0 failures, 0 errors, 5 skipped** |
| Frontend | 756 passed, 4 skipped, **1 failed** (the header-proportion test, since fixed in tree B); `flutter analyze` PASS |
| Compiled-Web financial boundary scripts | 24/24 and 17/17 PASS |
| API journeys | 63/63 PASS on a separate runtime; owned teardown exit 0 |
| Mobile-sized browser smoke | PASS for the exercised scope (login, group creation, expense save with read-backs, archive, logout/account switch) at 390x844 |
| Docker builds, container routing, compose/workflow validation, ownership harness | PASS (88/88 harness with a fake Docker) |
| Android debug build | **BLOCKED: Android SDK missing** |
| GitHub Actions run, GHCR publication, production TLS/proxy/session cookie behaviour, backup/restore on populated data, public activation | **NOT RUN** |

Test-case catalogue open items there: avatar cases need the Product implementation (AV-01); final OpenAPI regeneration (API-01); final UI-driven multi-group import/payment/archive journeys on the integrated snapshot (UI-02). Those are **PENDING on the testing track**, not claimed here.

## 4. Test layers (summary)

| Layer | Tooling | Notes |
|---|---|---|
| Backend | JUnit + Spring; PostgreSQL-backed `*PostgresTest` classes need a disposable database (`BB_TEST_DB_URL`) and `-Duser.timezone=Asia/Ho_Chi_Minh` on this machine | legacy classes hard-code `localhost:5432`; the testing track parametrises them |
| Frontend | `flutter test`, widget and fake-repository tests, recording-client request-count harness | tests are owned by the testing track |
| Isolated runtime and smoke | `scripts/compose-smoke/run.sh`, `runtime.sh`, `smoke.py` | per-run id, lock, dedicated DB/volume, owned teardown |
| Live API/browser journeys | Python scripts and browser runs under `docs/evidence/*` | disposable users; database read-backs inside the run's own container; no automatic retry of uncertain financial writes |

## 5. Tests the testing track still has to add or adjust

Listed in [HARDENING_SHARED_INTERFACE.md](../HARDENING_SHARED_INTERFACE.md) section 5: migration-count expectation 19 → 20 (`FlywayMigrationIntegrationTest`, `smoke.py`); avatar backend tests (with an `AvatarStorage` test double); OpenAPI smoke and CI step; error-status mapping test (415/405/400/404); FCM payload test (`paymentId`, `offsetProposalId`); `ApiClient.postMultipart`, avatar repository, session-restore, login-error and notification-repository tests; optional header-avatar geometry test; mobile manifest and `API_BASE_URL` guard tests and an Android CI job; skeleton no-fake-amount test; parametrising the `localhost:5432` legacy classes. `request_counts_test.dart` needs no change.

Rule used throughout: **PASS / FAIL / NOT RUN / UNVERIFIED** are never mixed; simulated provider runs are labelled simulated; results from different source trees are never added together.
