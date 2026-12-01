# FDI-CLEAN-01 execution evidence

Baseline HEAD `b432838a3bd0878292305add572b078bf8c8b2f3`; T01/T01.1 remain uncommitted underneath. No backend, Docker, browser or network service was used.

| File | Content |
|---|---|
| `commands.txt` | The four exact commands |
| `source-sha256-at-execution.txt` | SHA-256 of every changed or new `lib/` and `test/` file present at run time (deleted files are listed in `status-at-run-start.txt`); `hash-recheck-after-run.txt`: `mismatches=0` |
| `affected-suite.*` | 19 test files; **295 passed, exit 0** |
| `baseline-files.*` | `persistent_header_test.dart` + `unit_test.dart`: exit 1, 41 passed / 3 failed; the 3 failures are the known pre-existing baseline names (Personal Finance fixed header, 1280x800 proportions, GetDashboardSummary demo totals) |
| `analyze.*` | `flutter analyze`: no issues, exit 0 |
| `production-scan.*` | grep of `lib/` for mock/demo/simulation terms: 4 lines, all doc comments saying "no silent mock fallback"; its `exit=0` means "matches found", not failure |

Not run: full suite, live backend, browser. T01.1 evidence in `../T01.1/` is untouched (its manifest hashes no longer match the files this task changed; the new manifest supersedes it for the current tree).
