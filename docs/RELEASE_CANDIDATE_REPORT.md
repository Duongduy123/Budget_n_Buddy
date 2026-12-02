# Budget&Buddy release candidate

2026-12-02 (Asia/Saigon). Integration workspace: BudgetBuddy_Release, branch feat/release-engineering. **Feasible integrated validation is complete with the explicitly identified harness/platform/provider limitations below; the final checkpoint is prepared for one Human Owner acceptance. No public deployment, registry publication or push.**

## Source and ancestry

| Checkpoint | Exact SHA |
|---|---|
| Common complete MVP | `370c6f5c9d98684df69d18c26aed38c8e7fb0483` |
| Accepted Release Engineering | `8c057c421ae7834b3e679a885e1c64fbc2be0161` |
| Completed Product Hardening + native storage closure | `edb8cbf1ec7bd89e76e79c7ac74fc8603b6d1cb1` |
| Integration merge (parents: Release, Product) | `596a53b37d35239fab6c2064cca1c3d09566d097` |

Product was acquired from its committed branch and merged through Git; no Product/original working files were copied wholesale or changed. The merge was conflict-free. The final candidate commit is titled `chore: prepare BudgetBuddy release candidate`; its exact SHA is recorded in the owner delivery and local final-candidate identity evidence. A commit cannot contain its own SHA. The reviewed scope and validation input hashes accompany this report.

Application source remains the committed Product implementation. Changes after the merge are permanent tests, fixtures, infrastructure and current documentation. Backend-run input hashes/source.patch and the candidate input manifest identify the validated delta. Historical reports retain their original source identities and results.

## Implemented scope

The integrated application includes personal expenses, exact whole-VND wallets/transfers, monthly/category budgets, Events with one independent GroupBudget each, standalone groups, membership import without financial/role copying, equal/manual allocations, debts, idempotent partial/full repayments and receipts, archive/history preservation, notifications, and Personal Finance statistics. D1-A remains gross recorded expenses; repayments are neither ordinary income nor expenses. D2-A remains in force: no Wallet Movement History or cash-flow reconstruction.

Product adds endpoint/error corrections, first-load skeletons and request coalescing, notification routing/payload/unread-count fixes, byte-validated avatar storage behind Cloudinary, V20 metadata, documented OpenAPI, mobile configuration and native secure token storage. Native tokens use Keystore/Keychain through flutter_secure_storage 11.2; Web persists no token and restores through HttpOnly cookies/CSRF. Legacy plaintext is purged, never migrated; failures never fall back to plaintext. Real platform storage is not device-verified here.

## Database and permanent Product regressions

V1 through V19 are unchanged. V20 adds nullable users.avatar_public_id, a namespace CHECK and partial unique index. Startup smoke derives expected migration versions from checked-in files; the Flyway test resolves its expected chain instead of repeating a fixed count.

The bounded populated V19-to-V20 rehearsal migrated exactly one new version. It preserved users and legacy avatar URLs, wallets, Event/group ownership/membership, transactions, shares, complete selected rows/audit timestamps and sequences. New metadata starts NULL; invalid namespaces and duplicate asset identities are rejected. Repeated migration applies nothing. Fresh integrated runtimes/demo report 20 successful migrations, latest version 20.

Permanent tests cover a recording avatar provider double; real PNG/JPEG and structural WebP validation; 5 MiB/4096-pixel boundaries; MIME spoofing/truncation/animation; replacement/removal; old-asset deletion after commit; provider and persistence failure preservation/new-asset cleanup; foreign asset rejection; current-actor authorization; multipart cookie CSRF and account switching; explicit unconfigured 503; OpenAPI structure and client error mapping. Existing release-profile denial tests remain enforced. Frontend tests cover secure persistence and revision ordering, legacy purge/no fallback, failed read/write/delete, Web non-persistence, multipart origin/CSRF/no replay/unknown outcomes, stale responses, unread-count rejection, skeleton state distinctions/coalescing and background refresh.

## Fresh integrated validation

| Check | Actual result | Local evidence under docs/evidence/RELEASE-ENGINEERING/ |
|---|---|---|
| Consolidated backend | **73 classes; 498 tests; 493 passed, five existing opt-in skips; zero failures/errors** | rc-backend-results.json; bbrel-test-20261202062155-bb9cb4/ |
| Product backend regressions | **21 avatar HTTP/DB + 14 validator + one populated upgrade; FCM payload assertion included in the consolidated result** | Matching suite XML in that run |
| Flutter analysis | **PASS**, no issues | rc-flutter-analyze-final.txt |
| Full Flutter regression | **786 passed, four existing skips, zero failures**; original header assertion unchanged and passing | rc-flutter-full.txt |
| MVP API regression | **63/63 PASS** | rc-api-journeys.txt |
| Product security/CSRF/session/CORS | **53/53 PASS** on the new owned runtime | rc-security-live.txt |
| Notifications/real workers, simulated push | **61/61 PASS** | rc-notifications-live.txt |
| Avatar without credentials | **PASS** auth, explicit 503 preservation and removal | rc-avatar-live.txt |
| 17 compiled-JavaScript numeric diagnostic | **17 PASS**; separate from browser suites | rc-numeric-checks.txt |
| Other compiled-Web subsets | **24/24 exact-number and 17/17 transfer PASS**, no foreign requests/page errors | rc-exact-web-checks.txt; rc-transfer-web-checks.txt |
| Full Chrome financial boundary suite | **UNVERIFIED/BLOCKED**: one 240-second existing-tooling attempt stalled at DDC suite loading; only that process tree was stopped | rc-chrome-20261202T062806Z/result.json and chrome.log |
| Focused integrated application browser | **PASS completed focused steps:** visually inspected delayed skeleton, one expense/statistics read-back, actual file chooser/preview, unconfigured 503 preservation, cookie/CSRF after Web restore, expired-session recovery into a different account | rc-browser-results.json; rc-browser/ (all failed harness attempts and targeted resumes retained) |
| Integrated backend/frontend images | **PASS** builds, healthy containers, non-root backend, static/deep-route/API routing | rc-runtime-up.txt; rc-demo-frontend-build.txt; rc-demo-verification.json |
| Local production-like HTTPS | **PASS** verified temporary certificate, Secure/HttpOnly/SameSite cookies, CSRF rejection/success, private DB/backend, 5 MiB plus multipart overhead accepted, larger file 413, docs denied, owned teardown | bbrel-https-20261202063831-c29f57/result.json |
| Native release URL guard | **Four tests PASS**; rejects missing/plain HTTP/local/private/ambiguous inputs | rc-mobile-guard-tests.txt |
| Android/iOS | **BLOCKED locally**: no Android SDK; iOS needs macOS/Xcode. No native artifact/device acceptance claimed | Product toolchain evidence; baseline SDK failure retained |
| GitHub-hosted CI / registry | **NOT RUN**; configuration/local equivalents only | rc-config-check.txt and final configuration check |

Focused fixture-development failures were retained and corrected without weakening assertions. The final full backend/frontend campaigns ran once after fixture preparation; no historical baseline campaign was restarted. Baseline member-import, repayment and archive browser evidence is reused for unchanged areas; the integrated browser campaign targets changed authentication/loading/avatar behavior and one representative financial write.

## OpenAPI and export determinism

Product committed docs/api/openapi.yaml and its checker but omitted openapi.json. JSON was derived solely from that committed YAML; the actual integrated export matches it structurally (99 paths, 144 operations). No API change or speculative specification regeneration occurred. The missing JSON is included in the final candidate.

After one owned backend restart, JSON and YAML structures remained identical, including arrays. Canonical sorted-key JSON exports are deterministic. **Raw YAML map-key ordering varies between JVM starts**; the initial strict byte-comparison failure is retained, not relabelled as a byte-level pass. This is a documentation serialization limitation with no observed contract drift. Release docs restrictions passed in permanent tests and through the private backend of the local HTTPS stack.

## Docker, CI/CD and deployment readiness

Backend: official Maven 3.9.6 wrapper, Java 17 runtime, non-root user, health checks and Flyway. Frontend: pinned Flutter 3.47.6 revision, locked dependencies, Nginx static routing and same-origin /api proxy; image entry bundles revalidate. Proxy request limits allow 5 MiB images plus multipart overhead. Only the actual three CLOUDINARY_* variables reach the backend; no provider credentials enter Flutter arguments.

Production Compose uses private PostgreSQL/backend networking, postgres,release, Secure cookies, explicit HTTPS origin, disabled docs, graceful shutdown and a TLS edge. Local HTTPS used an explicitly trusted temporary certificate with certificate validation enabled; it does not establish public DNS/certificate/provider acceptance. The temporary stack was removed by its unique ownership identity. The accepted baseline backup/restore and failure-injection evidence is reused.

CI uses isolated databases, maintained tests, Product's structural OpenAPI checker, explicit pipefail and retained reports. Browser fixtures use separate owned runtimes. Delivery remains manual, immutable-SHA image tags, optional GHCR publishing behind a protected release Environment. No workflow ran remotely and no registry was modified. See [CI/CD](deployment/CI_CD_GUIDE.md) and [deployment](deployment/DEPLOYMENT_GUIDE.md).

## Clean final demo and preserved baseline

Final integrated demo: **http://127.0.0.1:5558**, same-origin API **http://127.0.0.1:5558/api**, direct API **http://127.0.0.1:51711/api**. Runtime **demo-rc-20261202-01**, separate V20 database/volume. Eight fictional accounts were created through public APIs and their statistics verified by the accepted seeder. No mutation tests targeted this dataset. It remains running for Owner inspection.

[Account credentials, expected balances and walkthroughs](demo/DEMO_ACCOUNTS.md). Backend image: `sha256:0b618a4522d71741eb49099dc56f6afafe67a9901591315b796541a99d9071c7`; frontend image: `sha256:813ecd7ee4670bab8f805ec0be8c15d47caa77882cb6c49b11a07ae8e3b5ecd5`. These were built from the integrated application plus recorded build inputs; they are not falsely labelled as builds of a later documentation-only commit.

The baseline demo **demo-release-20261202-03**, historical UI 5557 / API 62284, remains separate with its original container/volume identities. Its containers and the protected MVP containers were already stopped around 2026-12-02 11:24 Asia/Saigon (04:24 UTC), before this assignment's first checkpoint at 13:04. Their stopped state was preserved; baseline endpoints are not currently available. No fresh baseline DB hash comparison is claimed because that would require starting preserved resources. The final integrated demo on 5558 is running. Original/Product checkouts, mvp-final-01 and all protected budgetbuddy-* resources were preserved. Temporary API, browser and HTTPS stacks are cleaned only by their recorded owners; no shared cleanup or prune.

## Report-reference status

All 19 Product report-reference documents are integrated. Their earlier measurements remain source-labelled; [the report index](report-reference/README.md) points to this candidate for current results and limitations. Current status/context and root/scoped agent guidance identify the integrated Release workspace and V20; the old uncommitted-MVP description is historical, not the current project state.

## Provider and mobile prerequisites

**Cloudinary:** create/select an Owner-controlled cloud; inject CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY and CLOUDINARY_API_SECRET together as server-side secrets; permit outbound HTTPS; retain proxy/multipart limits. Then perform one authorized real upload/replacement/removal and verify the delivered HTTPS derivative and cleanup. With absent credentials the application remains usable and returns documented 503. Never put these values in Flutter or Git.

**FCM:** select BUDGETBUDDY_PUSH_TRANSPORT_MODE=real only with authorized credentials/device. Resolution remains configured file path, JSON/Base64, then ADC; missing/invalid real credentials fail closed. Use a restricted read-only service-account mount and the matching Firebase mobile/Web configuration. Ordinary CI/demo uses simulated transport. **AI:** choose BUDGETBUDDY_AI_MODE explicitly; real mode needs BUDGETBUDDY_AI_GEMINI_API_KEY. Verify providers only with Owner authorization; no real Cloudinary/FCM/AI result is claimed.

**Mobile:** Android SDK/platform/build-tools/licences and compatible JDK/Gradle are required; iOS needs macOS/Xcode/pods and signing. Secure storage requires real Keystore/Keychain/device checks. Use `scripts/release/android_release.py` for distributable Android builds: an explicit public HTTPS /api URL and a private release keystore/key.properties are mandatory; local/private addresses and known debug keys are refused. Ordinary CI debug APKs are explicitly non-distributable. No debug-signed release was distributed. Keystore deletion failure remains the documented Product limitation (two attempts; no plaintext fallback); real device and revocation acceptance is still required.

## Production checklist and Owner acceptance

1. Review the exact final candidate SHA/ancestry and limitations; inspect the clean final demo across all eight accounts. Preserve the baseline demo.
2. Configure real provider and signing secrets outside Git only if those capabilities are selected; complete provider/device checks.
3. Choose server/domain, private DB, explicit HTTPS origin and immutable image digests. Configure the protected GitHub release Environment before any optional publish.
4. Back up the selected populated database and rehearse migration/restore on a representative disposable copy. The local sample upgrade does not replace production-data rehearsal.
5. Validate DNS/public TLS, firewall, proxy/session behavior, health, migrations, monitoring, encrypted off-server backups and rollback/recovery-window reconciliation.
6. Accept this candidate once. Public deployment, registry publication, paid provisioning and remote push require separate explicit authorization; this assignment performs none.

No critical financial, authorization or data-integrity regression was observed in completed checks. Remaining limitations are the blocked full Chrome harness, real providers/platform devices, public deployment environment and raw YAML ordering. UI performance latency/frame/startup claims remain UNVERIFIED. This is a candidate for Owner inspection, not a claim that all deployment targets have been validated.
