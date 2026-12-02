# Accepted baseline Release Engineering report

This is the accepted baseline at Release checkpoint `8c057c421ae7834b3e679a885e1c64fbc2be0161`. Its results and pending-integration wording below are preserved historical evidence. **Current integrated status: [release candidate report](RELEASE_CANDIDATE_REPORT.md).**

2026-12-02 (Asia/Saigon). **Baseline engineering validated; final Product integration and release acceptance remain pending.** No push, registry publication, public deployment or paid infrastructure operation occurred.

## Source identity and isolation
Common checkpoint: **370c6f5c9d98684df69d18c26aed38c8e7fb0483**, message chore: checkpoint integrated monorepo MVP delivery. Exactly 101 approved files plus the scope manifest were committed, including only the approved partial content of mixed files. The avatar additions to .env.example, AuthService, application.properties and api_constants.dart remained in the original working files.

| Checkout | Branch | State |
|---|---|---|
| Budget_n_Buddy | integration/monorepo | Checkpoint plus preserved unrelated/Product WIP; never reset or stashed |
| BudgetBuddy_Release | feat/release-engineering | Same checkpoint plus this uncommitted test/infrastructure delta |
| BudgetBuddy_Product | feat/product-hardening | Same starting checkpoint; Sonnet's WIP is now present and uncommitted; not imported into Release |

Both assigned worktrees were verified clean at the identical starting SHA, with all 102 approved paths checked. At creation, all 1,380 original files hashed before staging stayed byte-identical. The original three generated Windows file hashes were rechecked at the end and match the approved manifest. Sonnet's exact WIP handoff remains in the original checkout at docs/checkpoints/PRODUCT_HARDENING_WIP_HANDOFF.md (57 paths at handoff, binary tracked patch and partial avatar delta). Sonnet owns its transfer and completion.

Release has **no changes to backend/src/main/, frontend/lib/, application dependencies or historical migrations**. The common MVP code has V1 through V19; Product's avatar V20 is deliberately absent. Current source is identified by the checkpoint plus the release source manifest/diff retained under docs/evidence/RELEASE-ENGINEERING/. Tests against this baseline are not presented as final Product acceptance.

## Delivered implementation
- Runnable unconfigured-storage avatar HTTP contract prepared for the completed Product runtime; provider-double image/upload coverage remains pending integration.
- Official Maven wrapper 3.9.6 (wrapper generator 3.3.4, script-only), used by the backend Docker build and CI.
- Owned PostgreSQL runner with random loopback ports, fresh databases per database class, canonical JVM timezone, collision refusal, ownership-checked cleanup, nonzero failures and unique durable reports.
- Corrected obsolete test fixtures and real Spring/MVC replacement coverage; existing security, whole-money, ownership preflight and archive/history constraints remain enforced.
- Eight-account API-only demo seed, explicit demo selection, fresh-database refusal, server-generated IDs/password hashes, coherent debt/payment/receipt records, and API read-back snapshots.
- Pinned-Flutter frontend Dockerfile, Nginx route/API proxy and cache policy, demo frontend extension with ownership record, private production Compose/Caddy templates, backup script and safe deployment examples.
- Fresh owned browser orchestration and CI for backend, frontend, integration, application browser journeys and original compiled-Web subset checks; manual SHA-tagged delivery image builds, optional GHCR publication behind the release Environment. No remote workflow was run.
- [Test catalog](testing/TEST_CASE_CATALOG.md), [execution guide](testing/TEST_EXECUTION_GUIDE.md), [demo accounts](demo/DEMO_ACCOUNTS.md), [deployment guide](deployment/DEPLOYMENT_GUIDE.md), [CI/CD guide](deployment/CI_CD_GUIDE.md), [application correction handoff](testing/PRODUCTION_DEFECTS.md).

Local toolchains: Flutter 3.47.6 / Dart 3.13.5; host Java 21.0.12; Maven wrapper 3.9.6 for wrapper verification (initial runs used cached Maven 3.10.0). Backend images/runtime use Java 17. CI is configured for Java 17; a GitHub-hosted run is not claimed.

## Actual test and build results
Evidence paths below are relative to docs/evidence/RELEASE-ENGINEERING/. Failed attempts are retained alongside corrected runs.

| Check | Actual result | Evidence |
|---|---|---|
| Backend consolidated fresh executions | **70/70 discovered test classes executed; 461 tests, 0 failures, 0 errors, 5 skipped = 456 passed** | backend-consolidated.json plus per-run results.json/XML/logs; latest matching suite per class, not a sum of stale copied XML |
| Five backend skips | Existing opt-in real Firebase environment checks; BB_LIVE_FIREBASE_VERIFICATION absent intentionally | FirebaseBackendConfigVerificationTest XML; no new skip or deleted assertion |
| Frontend full native regression | **756 passed, 4 skipped, 1 failed**, same measured desktop header-proportion baseline | flutter-test.txt, flutter-exit.txt |
| Final frontend analysis | **PASS**, no issues | flutter-analyze-final3.txt |
| Changed native boundary files | **84 passed** | native-boundary-regression.txt |
| Compiled-JavaScript numeric checks | **17/17 PASS**, limited numeric diagnostic | web_numeric_probe.dart.txt, numeric-probe-* |
| Full Chrome financial boundary suite | **UNVERIFIED**: generic Chrome test loading stalled; no full-suite pass claimed | compiled-web-boundaries*.txt, compiled-web-timeout.txt |
| Other original compiled-Web subset runs | Raw entrypoint outputs retained separately; they do not establish full Chrome suite acceptance | exact-web-build.txt, original-exact-web-run.txt, transfer-web-build.txt, original-transfer-web-run.txt |
| Fresh date-independent API journeys | **63/63 PASS** on separate bbit-test-release-20261202-01; then owned teardown exit 0 | api-journeys-attempt2.txt, api-runtime-identity.txt, api-runtime-teardown.txt |
| Local CI API wrapper | **PASS:** 63 API journeys, 98-path OpenAPI export, owned cleanup exit 0 | test-api-20261202032735-1f9d1e/result.json, journeys.log, openapi.log; ci-api-smoke-local-exit.txt |
| Mobile-sized compiled-app browser | **PASS for exercised scope:** 390x844, Chrome 158.0.8127.38; real login/group creation, expense save, API read-backs, archive with gross preserved, UI logout/account switch to zero-expense account | browser/2026-12-02T03-08-23-830Z/result.json, read-backs, accessibility captures and screenshots |
| Additional baseline financial browser journeys | **PASS for completed steps:** partial and full repayment, receipt-key read-back, multi-source member deduplication/independence, equal shared expense, archive 409 before settlement and 204 after, gross/history preservation | browser-finance-consolidated.json; per-attempt snapshots/read-backs; failed harness attempts retained |
| New browser wrapper failure/cleanup checks | **5 offline tests PASS**, including startup refusal, browser failure, build timeout, cleanup failure and cleanup timeout; no real application rerun | browser-wrapper-offline-final.txt; run_browser_smoke.py prepared for CI, combined wrapper not re-executed locally |
| CSRF/session recovery and avatar UI on completed Product | **PENDING final integrated validation**; baseline security/API regression remains recorded above | Product authentication/avatar source required for final acceptance |
| Backend wrapper Docker build | **PASS** | backend-wrapper-docker-build.txt, backend-wrapper-docker-exit.txt |
| Frontend pinned-Flutter Docker build | **PASS** after retaining tag metadata for the pinned SDK revision | frontend-docker-build-attempt2.txt, frontend-docker-exit2.txt |
| Frontend container routing/proxy | **PASS:** health, Flutter deep-route fallback, no-cache entry bundle and /api/health proxy; temporary container removed | container-check-*.json, container-check.txt |
| Compose/workflow configuration | **PASS:** workflow YAML parses; production DB/backend have no public ports; release profile and demo isolation checks pass | config-validation*.txt/json; not a GitHub-hosted workflow run |
| Backup/restore rehearsal | **PASS:** read-only fictional demo dump restored into a fresh network-isolated PG16; 16 financial/schema tables matched; source unchanged; owned destination removed | restore-rehearsal.txt; bbrel-restore-20261202034423-d6055f/result.json and verified-tables.json |
| Backup helper failure/publication checks | **15 assertions PASS** with fake Docker; no overwrite, empty/failed/invalid archives never published, partial evidence retained. POSIX permissions await Linux CI | backup-helper-checks.txt |
| Existing ownership/refusal/failure harness | **88 passed, 0 failed** (fake Docker only) | ownership-harness.txt, ownership-harness-exit.txt |
| Test-tool dependency audit | Initial outdated test-tool findings corrected; final **0 vulnerabilities** | npm-audit-initial.json, npm-audit-final.json; puppeteer-core 25.19.0/yaml 2.9.1 lock |
| Flutter Web application build | **PASS** | flutter-build-web.txt |
| Android debug build | **BLOCKED: Android SDK missing** | flutter-build-apk.txt; no APK or device acceptance claimed |
| OpenAPI | **98-path baseline specification exported/validated**; release restrictions covered by backend tests | openapi.json/openapi-export.txt; regenerate after Product's avatar merge |

The API campaign covers standalone/Event identity, ownership, equal/manual allocation, exact wallets/debts, D1-A statistics, partial/full repayment, stale versions, same-key recovery/one receipt, archive restrictions/history, multi-source membership deduplication and independence. Its initial Windows Unicode-output interruption was retained; the corrected UTF-8 execution used fresh disposable identities and passed all checks.

## Baseline failure dispositions
| Failure | Classification and correction |
|---|---|
| PaymentFoundationMigrationPostgresTest ownership preflight | Invalid pre-V16 fixture omitted OWNER membership; add valid OWNER/MEMBER rows with joined_at before upgrade. Historical migration and negative preflight checks unchanged |
| BudgetAndTransactionPersistenceIntegrationTest | Incomplete Hibernate metadata omitted TripEntity needed by repository queries; registered entity in test fixture |
| CategoryControllerTest | Fake AuthService had no active user repository; provide an active mock user rather than bypassing authentication |
| TripAndGroupBudgetPersistenceIntegrationTest | Pre-GB metadata lacked name/tag and canonical transaction group mirror; fix fixture while retaining constraints and preservation assertions |
| TripAndGroupBudgetServiceIntegrationTest | Obsolete hand-wiring omitted canonical financial collaborators and asserted physical deletion. Replaced with 19 real Spring tests retaining creation/roles/limits/association/validation and approved archive preservation. Actual injected rollback and mandatory-safety coverage remains in GroupBudgetManagementPostgresTest/RequiredSafetyDependenciesTest, both freshly executed |
| Additional Notification/Trip HTTP failures exposed by broader run | Add required group metadata; replace obsolete standalone Trip controller wiring with 20 authenticated full-context MVC cases, including archive history and correct 409 stale-source detach |
| Hard-coded auth/restart database ports | Bind to the assigned runner database; safety guard still checks exact legacy DB name and live identity |
| Frontend Profile header proportion | **Unresolved application defect/baseline:** 50.33% exceeds the existing 50% assertion at 1280x800. Assertion retained; Sonnet now reports a production layout correction and 757 passing tests; independent integrated verification pending |

No meaningful test was deleted/skipped to obtain a passing headline. The service/MVC fixture replacements are explicit coverage updates for approved archive semantics, not permission to weaken ownership, debt or historical-data invariants.

## Demo and runtime handoff
The initial seed/browser-validation instance demo-release-20261202-01 was used for browser mutation tests and retired with owned cleanup. The -02 seed-only instance was also retired after adding explicit equal-split coverage. A **fresh dedicated demo** demo-release-20261202-03 contains only the verified eight-account seed. See [demo accounts](demo/DEMO_ACCOUNTS.md) for disposable passwords, balances, budgets, obligations, statistics and walkthroughs.

Clean demo API: **http://127.0.0.1:62284/api**. Its loopback frontend is running at **http://127.0.0.1:5557**, managed by scripts/demo/frontend_runtime.py. Static health, API proxy and the non-root backend user were verified in clean-demo-final.json. The seed/read-back evidence is seed-demo-release-20261202-03-20261202T033620Z/. The table describes this clean seed, not earlier browser-mutated data.

Reseeding a populated DB and selecting mvp-final-01 were both refused before financial writes. There is no automatic production seed. Keep the clean demo for owner inspection; teardown only its recorded frontend extension, then runtime.sh down demo-release-20261202-03. Preserve mvp-final-01 and every protected budgetbuddy-* resource.

## CI/CD and deployment prerequisites
Local checks validate the workflow syntax and equivalent test/build commands. **GitHub Actions, GHCR publication, production TLS/proxy/session-cookie behavior, production-host backup/restore and public activation are NOT RUN.** On this baseline the native CI step retains the measured header failure; Sonnet reports its fix in the separate Product tree. There is no continue-on-error or blanket exclusion.

Configure a protected release GitHub Environment with required reviewers/branch rules before optional publishing. Required deployment inputs have no committed real values: PUBLIC_HOST, immutable BACKEND_IMAGE/FRONTEND_IMAGE, POSTGRES_USER/PASSWORD, declared AI/push modes, real AI key where selected, FCM service-account file where real push is selected, and Product's CLOUDINARY_CLOUD_NAME/API_KEY/API_SECRET. Backend provider secrets never enter Flutter build arguments. Do not use base development Compose credentials/ports or demo accounts for release.

Use the private single-server production topology and backup/restore/migration order in the deployment guide. An existing populated database requires a backup and representative migration rehearsal before deployment. Public standalone activation and actual deployment remain owner decisions; this assignment performs neither.

## Remaining work and recommendation
The engineering infrastructure and baseline tests are ready for integrated review. Final release readiness is **not established**.

1. The Owner has authorized Sonnet to resume Product Hardening independently. Wait for its completed source snapshot only for avatar/provider tests and final integrated acceptance. No Product application source was copied into Release; its reported header correction remains independently unverified here.
2. Add/run provider-double avatar coverage and regenerate the final OpenAPI artifact. Reconcile V20 migration expectations, environment variables and mobile settings with actual completed source.
3. Independently verify Sonnet's reported desktop-header correction on the integrated source and run affected checks. The baseline browser import, shared split, repayment and settlement/archive journeys are now verified separately. Re-run only affected journeys against the final integrated source; complete Product-specific CSRF/session recovery and avatar acceptance then.
4. The full Chrome financial boundary suite remains UNVERIFIED; only the 17 compiled-JavaScript numeric checks have the limited PASS stated above. Android artifact/device checks remain blocked by the missing SDK. Actual TLS/provider/deployment checks require the chosen release target.
5. Owner accepts the exact integrated source and retained limitations. No further checkpoint approval gate, commit, push or deployment was inferred from the engineering assignment.

Follow-up preservation: the original clean demo and its account documentation were preserved. The separate demo-browser-release-20261202-01 runtime was removed through owned cleanup after the additional browser journeys. No successful backend/native/API/compiled-JavaScript suite was repeated. CI report pipelines now explicitly enable pipefail.

Temporary approval-review interruption: one command was not executed because workspace credits prevented automatic approval review; after the owner's continue instruction, the same action passed through the normal approval path. No approval mechanism was bypassed.
