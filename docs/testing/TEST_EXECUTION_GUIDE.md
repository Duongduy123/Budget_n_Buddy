# Test execution
Run from the Release worktree root. The committed Product and Release checkpoints are integrated at 596a53b37d35239fab6c2064cca1c3d09566d097; exact final candidate and fresh results are in [the candidate report](../RELEASE_CANDIDATE_REPORT.md). Run tests only against new owned resources, never either clean demo.

## Backend
Java 17 and Maven 3.9.6 wrapper (preferred); Docker with PostgreSQL 16 image. Set MAVEN_CMD to an absolute Maven executable when it is not on PATH. The current machine has Maven 3.10.0 in its wrapper cache; the Release delta now provides the official Maven 3.9.6 wrapper (the common checkpoint itself had none).
```sh
python scripts/release/backend_tests.py --suite unit
python scripts/release/backend_tests.py --suite postgres
python scripts/release/backend_tests.py --suite legacy
# Or all; exact-class reruns use --tests ClassOne,ClassTwo.
```
The runner creates its own bbrel-test-* container, random loopback port, and disposable databases. It refuses collisions, scopes cleanup by its ownership label, and retains reports under docs/evidence/RELEASE-ENGINEERING/<run>/. Each PostgreSQL class receives fresh databases; historical-schema classes retain their own schema isolation. Legacy bootstrap migrates only the safe budgetbuddy_testdb database and keeps parsed-name/live-identity guards. Never point these tests at developer databases. The PostgreSQL password in the runner is deliberately disposable.

All failures return nonzero. Prior run folders are retained. The runner now copies only reports written by the current invocation. Older retained run folders may contain stale XML from earlier classes; use results.json plus the matching requested suite when consolidating those historical folders. Startup/bootstrap failures are reported separately. JVM timezone is Asia/Ho_Chi_Minh, database TZ is UTC.

## Frontend
```sh
cd frontend
flutter pub get --enforce-lockfile
flutter analyze
flutter test --reporter expanded
flutter build web --release --no-web-resources-cdn --dart-define=API_BASE_URL=http://127.0.0.1:62284/api
```
Use the API URL of the newly assigned runtime; 62284 identifies only this retained demo. Chrome financial tests have native-unsafe literals corrected to exactly representable values above the safe boundary. Raw JSON token rejection remains unchanged. The original desktop header assertion is unchanged and passes on the integrated application. Full integrated native results are 786 passed / four existing skips / zero failures.

## Owned API/browser validation
Runtime ownership is defined by scripts/compose-smoke/runtime.sh. Use unique test-* and demo-* IDs, never mvp-final-01.
```sh
BBIT_STANDALONE_FINANCE=true bash scripts/compose-smoke/runtime.sh up test-release-UNIQUE
# Follow printed URL; script performs financial writes on the assigned disposable runtime:
python scripts/release/api_journeys.py <api-url> <compose-project>
python scripts/release/export_openapi.py <origin-without-api> <output.json>
bash scripts/compose-smoke/runtime.sh down test-release-UNIQUE
```
The retained historical script stays unchanged; scripts/release/api_journeys.py adapts it to the current Asia/Ho_Chi_Minh month and refuses unowned/protected targets. For one-command fresh API acceptance, including OpenAPI export and owned cleanup, run `python scripts/release/run_api_smoke.py`.

Browser tools require Node 22+ and `npm ci --prefix scripts/browser`. Create and seed a separate disposable `demo-browser-*` browser-validation runtime with the browser origin allowed; the browser script creates financial records. Build Web for that runtime's printed API URL, then set `BB_BROWSER_RUN_ID=demo-browser-UNIQUE` and run `node scripts/browser/demo-smoke.mjs`. `BB_BROWSER_PORT` defaults to 5556; use that allowed CORS origin when starting the runtime. `CHROME_EXECUTABLE` overrides the Chrome path. The script validates the live container ID/project and matching compiled API URL before making changes. Do not use the clean owner-inspection demo for mutation tests. Browser evidence is stored in timestamped folders; earlier failed attempts remain separate.

Use the [case catalog](TEST_CASE_CATALOG.md) and [release report](../MVP_RELEASE_ENGINEERING_REPORT.md) for actual results and limitations. Do not interpret a local PASS as GitHub-hosted CI or public-release acceptance.

The original compiled-Web subset commands are available for targeted diagnostics; they do not establish full Chrome financial-suite acceptance:
```sh
# From frontend/ after pub get:
flutter build web --release --no-pub --no-web-resources-cdn -t test/web/exact_number_web_entry.dart --output build/web-exact
flutter build web --release --no-pub --no-web-resources-cdn -t test/web/transfer_operation_web_entry.dart --output build/web-transfer
# From the repository root, after npm ci --prefix scripts/browser:
node scripts/browser/run-boundaries.mjs exact
node scripts/browser/run-boundaries.mjs transfer
```
Set `CHROME_PATH` for these original runners when Chrome is not in their default location. The 17 compiled-JavaScript numeric checks passed. The full Chrome financial boundary suite remains UNVERIFIED because the generic Chrome test load stalled. Keep raw subset outputs separate from that acceptance result; no successful checks were repeated for this follow-up.

An owned test runtime with Cloudinary credentials absent can run python scripts/release/avatar_http_contract.py --run-id test-UNIQUE. This checks auth, explicit 503 failure preservation and idempotent removal without a provider call. Permanent AvatarPostgresTest/AvatarImageValidatorTest now verify the configured provider-double, validation, cleanup, CSRF and account contracts without real credentials; the live script verifies the absent-provider 503 path.

For the read-only fictional-demo backup/restore rehearsal: `python scripts/release/rehearse_restore.py --demo-run-id demo-UNIQUE`. It accepts only the known eight fictional demo accounts, dumps without application writes, compares 16 financial/schema tables in a fresh network-isolated PG16 container, and removes only that owned destination. Archives stay under ignored backend/target/release-backups/. Run `bash scripts/release/testing/test-backup.sh` for offline backup failure/publication checks.

For all baseline financial UI cases with one fresh owned runtime, pinned Flutter on PATH (or `FLUTTER_CMD`), and installed Node tooling, use `python scripts/release/run_browser_smoke.py`. It starts/sets up a separate `demo-browser-*` runtime, builds `frontend/build/web-browser-finance` for the assigned API, runs `financial-journeys.mjs both`, retains evidence, and tears down only its runtime. Chrome is required (`CHROME_EXECUTABLE` overrides its path). The wrapper is prepared for CI; its five failure paths were verified offline and the actual browser scenarios were run individually to avoid repeating successful checks.

For a controlled existing browser-test fixture, `financial-journeys.mjs` accepts `payment`, `full`, `import`, `settlement`, or `both`. `full` resumes an outstanding repayment without repeating the successful partial-payment step. Both browser mutation scripts refuse the owner-inspection `demo-release-*` runtime prefix. They do not run against the retained clean demo.

## Integrated candidate checks

Use the existing commands above for the maintained backend/native suites. The backend runner discovers the new avatar/upgrade classes automatically. Product-specific Flutter tests are auth_persistence_test.dart, account_logout_test.dart, secure_token_store_test.dart, product_transport_test.dart and product_loading_test.dart. No old assertion was relaxed.

- `python docs/api/check_openapi.py docs/api/openapi.json` validates Product's committed artifact. `export_openapi.py <origin> <output.json>` now also compares structurally against it and writes sorted-key JSON.
- `python scripts/release/check_openapi_runtime.py --run-id test-rc-UNIQUE` compares exports across one restart of only that assigned backend. Node tooling is required for YAML parsing. Raw YAML object-key ordering is reported separately from structural/canonical determinism.
- `python scripts/release/chrome_boundaries.py` makes one 240-second bounded attempt of the three original full Chrome boundary files. The integrated local attempt remains BLOCKED at DDC loading; it is not a suite PASS. The original compiled-Web subset commands and 17-check Dart-to-JavaScript diagnostic remain separate results.
- Set `BB_BROWSER_CASES=product`, then run `python scripts/release/run_browser_smoke.py` for a fresh owned fixture, explicit API build, Product skeleton/financial/avatar/session/account checks and owned teardown. It never selects the clean final or baseline demo. `BB_RC_BROWSER_FROM` is only a local failed-harness resume control; the wrapper clears it so CI always runs the complete Product case.
- `python scripts/release/product_live_checks.py --run-id test-rc-UNIQUE --suite security` (or notifications) runs Product's committed live checks after ownership verification. Session expiry simulation touches only this disposable test database. Avatar calls use `avatar_http_contract.py` with provider variables absent.
- `https_probe.py --backend-image <local-integrated-image> --frontend-image <local-integrated-image>` creates its own private production-profile stack and explicitly trusted temporary certificate, checks actual TLS/cookie/CSRF/multipart/proxy behavior, then removes only that owned stack. Requires existing OpenSSL, Node tools, Docker/Compose and the built images. It never deploys publicly.

Current final demo inspection is read-only in this campaign. Do not use its runtime ID as a test target. Android remains blocked locally; four URL-guard tests are executable without a native SDK, while a distributable build additionally requires private release signing and the SDK.
