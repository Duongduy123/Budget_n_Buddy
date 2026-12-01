# FE-SEC-03.1 execution evidence (new; earlier evidence untouched)

Environment: Dart 3.13.5, `http` 1.6.0, Windows. Run window (UTC): `run-start-utc.txt` 2026-12-01T04:09:42Z to `run-end-utc.txt` 04:09:51Z. No backend, Docker or external service was contacted: tests use in-process `dart:io` servers on loopback and `MockClient`.

| File | Content |
|---|---|
| `source-sha256-at-execution.txt` | SHA-256 of the 2 production files and 3 focused test files, taken immediately **before** the run; `sha256sum -c` after the run reported no mismatch |
| `changed-files.txt` | `git diff --stat -- lib` against HEAD `1e6cc14` and status of `lib/`, `test/` |
| `focused-tests.stdout-stderr.txt` | Unfiltered output of `flutter test --no-pub --reporter expanded test/api_client_session_test.dart test/api_client_unauthorized_test.dart test/auth_persistence_test.dart` |
| `focused-tests.exit-status.txt` | Direct exit status of that command, recorded with `$?` and no pipe: `exit=0` |
| `analyze.stdout-stderr.txt`, `analyze.exit-status.txt` | Unfiltered `flutter analyze` and its direct exit status: `exit=0`, no issues |

Result: **48/48 passed** = 43 (`api_client_session_test.dart`, 8 more than FE-SEC-03) + 2 + 3.

**Transcript-only (no retained raw log):** a one-off mutation check. With `_fetchCsrf` temporarily switched back to `_client.get(...)`, the 5 new "CSRF bootstrap redirect 30x" tests failed (`+38 -5`) and, after restoring the file (hash `02b5f549fe9cc8a3…`, identical to the hash above), all 43 session tests passed again. This shows the regression detects the original defect; it is not part of the retained run.
