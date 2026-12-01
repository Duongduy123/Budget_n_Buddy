# FDI-BATCH-03 (T03 + T04 + T05) execution evidence

Baseline HEAD `6571d3b` (accepted Batch 02 checkpoint; parent `361ce1f`). The working tree holds only Batch 03 changes (uncommitted). No backend, Docker or live service was used; backend guarantees are source-based (clarification T06-B02).

| File | Content |
|---|---|
| `commands.txt` | Exact native commands and the exact Web build, host and runner commands |
| `source-sha256-at-execution.txt` | SHA-256 of all 22 changed or new `lib/`/`test/` files taken before the run; `hash-recheck-after-run.txt`: `mismatches=0` |
| `status-at-run-*.txt`, `changed-files-diffstat.txt` | Git status and tracked diffstat against `6571d3b` |
| `affected-suite.*` | 18 test files, **425 passed, exit 0**: new `financial_mutation_safety_test` (33), Batch 02 boundary suites, T01 account-lifecycle suites, FE-SEC tests, wallet/trip/event/widget suites |
| `baseline-unit.*` | `unit_test.dart`: 17 passed, 1 failed (the known pre-existing `GetDashboardSummary ... demo user` baseline failure), exit 1 |
| `analyze.*` | `flutter analyze`: no issues, exit 0 |
| `web-build.*`, `web-build-identity-sha256.txt`, `web-run.*` | Compiled Flutter Web check of the transfer-operation persistence boundary (`test/web/transfer_operation_web_entry.dart`, real localStorage-backed store, max-safe amount round trip): 9/9 PASS, `foreignRequests=[]`, `pageErrors=[]`, `RUNNER VERDICT: PASS`, exit 0 |
| `mutation-checks/` | 12 mutations (T05a-h, T04a-b, T03a-b), each reverting one guard; the safety regression file then fails (`exit=1`) and the file is restored byte for byte. `summary.txt` keeps a first T05f run (`exit=0`, NOT detected) that exposed a test which never loaded the account; the test was corrected and T05f then failed as required (second line). T05a-e ran before that one-line test correction, which does not affect them |

Reused unchanged: Batch 02 evidence for `ExactJson`/`ApiClient`/`ApiFields` (those sources are untouched; their compiled-Web 24/24 run is not repeated).

Not run: full suite, live backend, a browser run of the application itself.
