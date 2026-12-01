# FDI-BATCH-02 (T02 + T06) execution evidence

Baseline HEAD `361ce1f` (accepted local checkpoint; parent `b432838`). The working tree contains only this batch's changes (uncommitted). No backend, Docker, browser or network service was used.

| File | Content |
|---|---|
| `commands.txt` | The three exact commands |
| `source-sha256-at-execution.txt` | SHA-256 (taken immediately before the run) of every changed or new `lib/` and `test/` file (23); `hash-recheck-after-run.txt`: `mismatches=0` |
| `status-at-run-start.txt`, `status-at-run-end.txt`, `changed-files-diffstat.txt` | Git status and tracked diffstat against `361ce1f` |
| `affected-suite.*` | 22 test files: **378 passed, exit 0** (includes the T01/T01.1/CLEAN-01 account-isolation suites and the FE-SEC tests) |
| `baseline-files.*` | `persistent_header_test.dart` + `unit_test.dart`: exit 1, 41 passed / 3 failed; the 3 failures are the known pre-existing baseline names |
| `analyze.*` | `flutter analyze`: no issues, exit 0 |
| `mutation-checks/` | 14 mutations (M1-M14): each reverts one guard in the final source; the targeted test file then fails (`exit=1`, unfiltered output kept); each file is restored byte for byte (`restored sha256 matches original: True`) |

Note: the two new `lib/core/utils` files and the new test files were formatted (whitespace only) after the mutation runs and before the main run; the main-run manifest describes the final bytes. Not run: full suite, live backend, browser.
