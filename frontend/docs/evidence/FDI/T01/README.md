# FDI-02 / T01 execution evidence

Baseline HEAD `b432838a3bd0878292305add572b078bf8c8b2f3` (`baseline-head.txt`). Run window UTC: `run-start-utc.txt` to `run-end-utc.txt`. Environment: Windows, Dart 3.13.5. No backend, Docker, browser or network service was used.

| File | Content |
|---|---|
| `commands.txt` | The three exact commands |
| `source-sha256-at-execution.txt` | SHA-256 (taken immediately before the run) of the 11 changed production files, the 3 new tests, the 5 accepted FE-SEC files and the 13 other test files executed |
| `hash-recheck-after-run.txt` | `sha256sum -c` after the run: all `OK`, `mismatches=0` |
| `status-at-run-start.txt`, `status-at-run-end.txt`, `changed-files-diffstat.txt` | Git status and diffstat (tracked changes only) |
| `affected-suite.stdout-stderr.txt` / `.exit-status.txt` | Unfiltered output and direct exit status (`exit=0`): 251 tests passed |
| `analyze.stdout-stderr.txt` / `.exit-status.txt` | `flutter analyze`: no issues, `exit=0` |
| `persistent-header.stdout-stderr.txt` / `.exit-status.txt` | `exit=1`: 24 passed, 2 failed. The two failures are the pre-existing baseline failures (Personal Finance fixed header; 1280x800 proportions), same names as the recorded FE-SEC/FDI baseline. Date dependence remains an unconfirmed hypothesis. They are reported separately and are not regressions of T01. |

The accepted FE-SEC files (`api_client.dart`, `api_constants.dart`, `api_client_session_test.dart`, `api_client_unauthorized_test.dart`, `auth_persistence_test.dart`) keep the hashes recorded in `docs/evidence/FE-SEC/fe-sec-03.1/`.

Not run: full Flutter suite, live Java backend, browser, native desktop.
