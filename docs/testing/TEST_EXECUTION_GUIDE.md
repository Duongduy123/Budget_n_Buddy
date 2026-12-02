# Test execution
Run from the Release worktree root. Baseline checkpoint is 370c6f5c9d98684df69d18c26aed38c8e7fb0483; release infrastructure is an uncommitted delta. Final acceptance waits for Sonnet's completed Product Hardening snapshot.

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
Use the API URL of the newly assigned runtime; 62284 identifies only this retained demo. Chrome financial tests have native-unsafe literals corrected to exactly representable values above the safe boundary. Raw JSON token rejection remains unchanged. The full native suite's measured desktop header-proportion assertion remains a failure; it is not skipped or relaxed.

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

After Product integration, an owned test runtime with Cloudinary credentials absent can run python scripts/release/avatar_http_contract.py --run-id test-UNIQUE. This checks auth, explicit 503 failure preservation and idempotent removal without a provider call. It is intentionally not run against the baseline lacking avatar endpoints. Valid/invalid/oversize images and configured-provider failures additionally require AvatarStorage test doubles in the completed Product source.

For the read-only fictional-demo backup/restore rehearsal: `python scripts/release/rehearse_restore.py --demo-run-id demo-UNIQUE`. It accepts only the known eight fictional demo accounts, dumps without application writes, compares 16 financial/schema tables in a fresh network-isolated PG16 container, and removes only that owned destination. Archives stay under ignored backend/target/release-backups/. Run `bash scripts/release/testing/test-backup.sh` for offline backup failure/publication checks.

For all baseline financial UI cases with one fresh owned runtime, pinned Flutter on PATH (or `FLUTTER_CMD`), and installed Node tooling, use `python scripts/release/run_browser_smoke.py`. It starts/sets up a separate `demo-browser-*` runtime, builds `frontend/build/web-browser-finance` for the assigned API, runs `financial-journeys.mjs both`, retains evidence, and tears down only its runtime. Chrome is required (`CHROME_EXECUTABLE` overrides its path). The wrapper is prepared for CI; its five failure paths were verified offline and the actual browser scenarios were run individually to avoid repeating successful checks.

For a controlled existing browser-test fixture, `financial-journeys.mjs` accepts `payment`, `full`, `import`, `settlement`, or `both`. `full` resumes an outstanding repayment without repeating the successful partial-payment step. Both browser mutation scripts refuse the owner-inspection `demo-release-*` runtime prefix. They do not run against the retained clean demo.
