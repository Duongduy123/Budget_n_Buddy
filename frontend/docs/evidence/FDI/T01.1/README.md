# FDI-02 / T01.1 execution evidence

Baseline HEAD `b432838a3bd0878292305add572b078bf8c8b2f3` (`baseline-head.txt`). Run window UTC: `run-start-utc.txt` to `run-end-utc.txt`. Windows, Dart 3.13.5. No backend, Docker, browser or network service was used. The earlier T01 evidence in `../T01/` is untouched.

| File | Content |
|---|---|
| `commands.txt` | The two exact commands |
| `source-sha256-at-execution.txt` | SHA-256, taken immediately before the run, of 11 production files, 2 extension files (Buddy action model and card), the test helper, 3 new test files, 5 accepted FE-SEC files and 12 other existing test files (34 entries) |
| `hash-recheck-after-run.txt` | `sha256sum -c` after the run: all `OK`, `mismatches=0` |
| `status-at-run-start.txt`, `status-at-run-end.txt`, `changed-files-diffstat.txt` | Git status and tracked diffstat against HEAD (cumulative T01 + T01.1) |
| `affected-suite.stdout-stderr.txt` / `.exit-status.txt` | Unfiltered output and direct exit status (`exit=0`): **286 passed** |
| `analyze.stdout-stderr.txt` / `.exit-status.txt` | `flutter analyze` (whole project): no issues, `exit=0` |
| `mutation-checks/` | One unfiltered output per mutation (see below) and `summary.txt` |

## Mutation checks (do the regressions detect the unsafe behavior?)

The preceding T01 snapshot was never committed, so it cannot be re-run. Instead each T01.1 guard was reverted one at a time in the final source, the targeted test file was run (unfiltered output in `mutation-checks/Mxx.stdout-stderr.txt`), and the file was restored byte for byte (SHA-256 compared; every file reports `restored sha256 matches original: True`). All 14 mutations made at least one regression fail (M1a, M1b, M1c, M2a, M2b, M2c, M2d, M3a, M3b, M4a, M4b, M5a, M5b; M2b is the controller entry guard, M2c the repository entry guard, each detected by its own test). These runs were made on the same test and source files as the main run (verified by the hash recheck after the mutation runs: no mismatch). The restored source is what the main run's hashes describe.

Not run: full Flutter suite, `persistent_header_test.dart` baseline failures, live Java backend, browser, native desktop.
