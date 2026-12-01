# FDI-BATCH-02.2 execution evidence

Baseline HEAD `361ce1f`; the working tree holds Batches 02, 02.1 and 02.2 together (uncommitted). No backend, Docker or live network service was used. Reviewer artifacts (`../BATCH-02/review-*`, the independent review report) were not modified.

| File | Content |
|---|---|
| `commands.txt` | Exact native commands and the exact Web build, host and runner commands |
| `source-sha256-at-execution.txt` | SHA-256 of every changed or new `lib/` and `test/` file (including the Web entry and runner), taken immediately before the run; `hash-recheck-after-run.txt`: `mismatches=0` |
| `status-at-run-*.txt`, `changed-files-diffstat.txt` | Git status and tracked diffstat against `361ce1f` (cumulative) |
| `affected-suite.*` | 24 test files, **447 passed, exit 0**; includes the accepted FE-SEC tests (`api_client_session`, `api_client_unauthorized`, `auth_persistence`) run against the modified `ApiClient`, and the T01 account-isolation suites |
| `baseline-files.*` | `persistent_header_test.dart` + `unit_test.dart`: exit 1, 41 passed / 3 failed (the known baseline names) |
| `analyze.*` | `flutter analyze`: no issues, exit 0 |
| `api_client-transport-diff.patch.txt` | The complete transport change (`git diff` of `lib/core/services/api_client.dart` against the accepted baseline) |
| `web-build.*`, `web-build-identity-sha256.txt`, `web-host-versions.txt` | Compiled Web build (`--no-web-resources-cdn`, so the page needs no CDN): output, exit status, SHA-256 of the built `main.dart.js` plus entry and runner sources, node/flutter versions |
| `web-run.*` | Headless Chrome run of the compiled entry: all 24 `[web-test] PASS` lines, `SUMMARY pass=24 fail=0`, `RESULT OK`, `foreignRequests=[]`, `pageErrors=[]`, `RUNNER VERDICT: PASS`, direct exit status 0 |
| `mutation-checks/` | 13 mutations (R1a-e, R2a-b, R4a-c, R7, R6n native; R6web compiled Web): each reverts one correction in the final source, the regression fails (`exit=1`), file restored byte for byte. `R6web.stdout-stderr.txt` shows the compiled-Web runner failing (7 checks, exit 1) when the boundary uses plain `jsonDecode` |

The Web runner fails on: any FAIL line, a PASS count different from the expected 24, a missing `RESULT OK`/summary, a page error, any request not served by the local static host, or a timeout (exit 2). A process exit of 0 is only meaningful together with the retained console lines.

Not run: full suite, live backend, a browser run of the application itself.
