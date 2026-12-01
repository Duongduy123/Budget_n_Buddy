# FDI-BATCH-02.1 execution evidence

Baseline HEAD `361ce1f`; the working tree holds Batch 02 and Batch 02.1 changes together (both uncommitted). No backend, Docker or network service was used (Flutter stubs; headless Chrome loaded only a local static build).

| File | Content |
|---|---|
| `commands.txt` | The three exact commands |
| `source-sha256-at-execution.txt` | SHA-256 of every changed or new `lib/` and `test/` file (29) taken immediately before the run; `hash-recheck-after-run.txt`: `mismatches=0` |
| `status-at-run-*.txt`, `changed-files-diffstat.txt` | Git status and tracked diffstat against `361ce1f` (cumulative: Batch 02 + 02.1) |
| `affected-suite.*` | 23 test files: **408 passed, exit 0** |
| `baseline-files.*` | `persistent_header_test.dart` + `unit_test.dart`: exit 1, 41 passed / 3 failed (the known baseline names) |
| `analyze.*` | `flutter analyze`: no issues, exit 0 |
| `mutation-checks/` | 13 mutations (F1-F7, T1-T3): one correction reverted at a time, the closure regression file fails (`exit=1`), file restored byte for byte. These ran before final whitespace formatting of two files (formatting only; no logic change) |
| `web-compiled-probe-source.dart.txt`, `web-compiled-probe-driver.js.txt`, `web-compiled-probe.stdout.txt`, `web-compiled-probe.exit-status.txt` | **Compiled Flutter Web evidence** (dart2js build of a temporary entry, loaded in headless Chrome by the same puppeteer driver used for FE-SEC; zero backend requests; the temporary entry file was deleted after the build, a copy of its source is kept here). Distinct from the native tests and from the reviewer's Node diagnostic |

The reviewer's earlier diagnostics (`../BATCH-02/review-*`) are untouched.

Not run: full suite, live backend, browser run of the application itself.
