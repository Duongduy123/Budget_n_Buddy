# FE-SEC-03 execution evidence (new; historical evidence untouched)

Run window (UTC): see `run-start-utc.txt` / `run-end-utc.txt`. Environment: Dart 3.13.5, `http` 1.6.0, Windows. No backend, Docker or network service was contacted: tests use `http_testing.MockClient` and in-process `dart:io` servers on loopback.

| File | Content |
|---|---|
| `source-sha256-at-execution.txt` | SHA-256 of the 2 changed production files, the permanent session test and the 2 other focused test files, taken immediately **before** the run; `sha256sum -c` after the run reported all five `OK` (files unchanged during the run) |
| `changed-files.txt` | `git diff --stat` for `lib/` (HEAD `1e6cc14`, uncommitted) and the status of FE-SEC files |
| `focused-tests.stdout-stderr.txt` | Unfiltered stdout+stderr of `flutter test --no-pub --reporter expanded test/api_client_session_test.dart test/api_client_unauthorized_test.dart test/auth_persistence_test.dart` |
| `focused-tests.exit-status.txt` | Direct process exit status of that command (`exit=0`), recorded with `$?` without a pipe |
| `analyze.stdout-stderr.txt`, `analyze.exit-status.txt` | Unfiltered `flutter analyze` (whole project) and its direct exit status (`exit=0`, "No issues found") |

Result: **40/40 tests passed** (35 in `api_client_session_test.dart` including 17 new origin-confinement/redirect tests, plus the 2 + 3 in the other files), analyzer clean.

**Transcript-only (not a retained raw log):** the first redirect experiment, run before the redirect fix, printed `Expected: null  Actual: 'csrf-2-2'` for "redirect 303 on POST" (the API CSRF token reached the redirect target), while 301/302/307/308 on POST and all GET redirects did not leak. That output exists only as filtered text in the session transcript; it is the evidence that the redirect boundary needed the fix.
