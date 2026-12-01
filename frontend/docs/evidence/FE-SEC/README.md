# FE-SEC evidence recovery (for independent review)

Written for Astra. Nothing here was reconstructed or re-executed; every excerpt is copied from a retained session artifact. Times are UTC (local = UTC+7).

## Retained artifacts

| Path (under `docs/evidence/FE-SEC/`) | What it is | Class |
|---|---|---|
| `execution-excerpts.md` | Verbatim command, result time and recorded (filtered) output for 12 executions, copied from the Claude Code session transcript `C:/Users/Duy/.claude/projects/d--HCMUT-K261-dath-cnpm-ass-fe/f49703f1-c28a-43e8-95be-4ebb6c835d9b.jsonl` | **A. Original recovered** |
| `task-outputs/b468lmmqo.output.txt` | Tail of the Chrome-probe web build (`Compiling .claude/auth_probe_main.dart for the Web... 82.2s`, `Built …\probe_web`, exit code 0) | A |
| `task-outputs/bfvi8w3vb.output.txt`, `be7cl4q18.output.txt` | Desktop probe failure: `Unable to find suitable Visual Studio toolchain`, `exit=1` | A |
| `task-outputs/bluozcpf0.output.txt` | Launcher stub of the desktop run (`started`) | A |
| `recovered-sources/auth_probe_main.dart.txt` | Exact source of the deleted temporary probe (`.claude/auth_probe_main.dart`), extracted verbatim from the original tool call; saved as `.txt` so it is not compiled | A (source) |
| `recovered-sources/webprobe.js.txt` | Exact source of the Chrome driver; identical to the file still on disk in the session scratchpad (`…/scratchpad/pp/webprobe.js`) | A (source) |

The transcript also keeps the full conversation, so it remains the primary record. It repeats earlier messages inside later request records, so the same tool call can appear at several line numbers; `execution-excerpts.md` gives the first line.

## Per requested execution

| # | Execution | Result time (UTC) | Exact command / log | Exit status | Source snapshot | Runtime identity |
|---|---|---|---|---|---|---|
| 1 | Focused auth tests **23/23** + analyze | **2026-12-01T03:05:29.517Z** (authoritative). An earlier 23/23 at 03:03:51.273Z ran on a working tree contaminated by an accidental whole-`lib` format and its analyze reported 9 issues; the 03:04:06.095Z command restored those files and analyze was clean | `flutter test test/api_client_session_test.dart test/api_client_unauthorized_test.dart test/auth_persistence_test.dart` (in the 03:05:29 command, after `dart format` and `flutter analyze` of the live probe test). Section "Focused auth tests 23/23…" | **Not captured** (output was piped to `tail`; the status is not flutter's) | HEAD `1e6cc14` plus the uncommitted working tree. **No hash was recorded then.** The transcript shows no write to `lib/core/services/api_client.dart`, `lib/core/constants/api_constants.dart` or `test/api_client_session_test.dart` after 03:03:51Z | n/a (local stub server) |
| 2 | Native Dart live probe, **final corrected 4/4** | **2026-12-01T03:11:45.118Z** | `flutter test test/live/live_auth_probe_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:62546/api` — run inside the same command that applies the probe patch (cached-GET fix + stale-CSRF test) and runs `flutter analyze`. An earlier **3/3** run at 03:10:43.904Z is retained too; its "Bearer GET" line was a cached read and is **flawed** | Not captured (`grep` pipeline) | Probe = `test/live/live_auth_probe_test.dart` as patched by that command; the transcript shows no later write to it | Backend `d4f2b2b8b17278c67c02e9d575343f2757f45409`; `http://127.0.0.1:62546/api`; project `bbit-fe-sec-01`; image `sha256:e2938b4bf3b891d4fac4b06166f8730a858c82453286d4c3c417bd6bc94e3095`, container healthy, `/api/health` 200 and `register` without CSRF 403, recorded at 2026-12-01T03:10:29.918Z (health JSON timestamp `03:10:28.84`) — excerpt "Runtime identity check before the live probes". The backend `HEAD` value `d4f2b2b…` was read earlier from the backend repo (`git rev-parse HEAD`, read-only) and is in the transcript, not in the excerpts |
| 3 | Chrome client-layer probe **8/8** | **2026-12-01T03:14:02.015Z** | Build launch 03:12:27Z: `flutter build web -t .claude/auth_probe_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:62546/api --output <scratchpad>/probe_web` (success, task output retained). Run: `python -m http.server 8765 --bind 127.0.0.1` + `node webprobe.js http://127.0.0.1:8765/` with `puppeteer-core` and the installed Google Chrome (headless). Recorded output includes the 8 `PASS` lines and the request list | Build: 0 (task output). Node run: not captured (the command ended with `echo done`) | Source verbatim in `recovered-sources/`; the transcript shows no edit between its creation (03:11:56Z) and the build | Same runtime as #2; page origin `http://127.0.0.1:8765` |
| 4 | `flutter analyze` | Clean at 03:04:06Z, 03:05:29Z (2.1 s) and the **final 03:11:45Z (11.0 s)**. Earlier clean runs 2026-11-30T18:16:06Z, 18:20:47Z, 18:25:55Z, 18:27:29Z | Part of the commands above (`flutter analyze 2>&1 | tail -2/-4`) | Not captured | As #1 | n/a |
| 5 | Three baseline failures + comparison | With change: **2026-11-30T18:19:04Z** (names) and 18:19:43Z (detail: `GetDashboardSummary` expected >0, got 0; Personal Finance `Bad state: No element`; 1280x800 `50.70` vs `< 50`). Baseline: **18:20:22.587Z**, `git stash push -u -q -- lib/core/services/api_client.dart test/api_client_session_test.dart`, then `flutter test test/unit_test.dart test/persistent_header_test.dart`, then `git stash pop` → `+41 -3`, the same three names | Commands in `execution-excerpts.md` | Not captured | Baseline = HEAD `1e6cc14` with only those two files stashed | n/a |

## Limits the reviewer should know

- **Comparison scope:** the baseline run covered only `unit_test.dart` and `persistent_header_test.dart`, not the whole suite. The with-change listing of the same three failures came from an earlier full-suite run in the same transcript region; its raw output is not retained beyond the filtered lines.
- **Date hypothesis** (month boundary, run on 2026-12-01 local) remains unconfirmed.
- **No source hashes** were recorded at test time. None are claimed here. Current files in the working tree are *current source*, not proof of the historical snapshot.
- Probe temp file: the **desktop** run never started a build, so no application code ran.

## Not recoverable / deleted

- Unfiltered stdout/stderr and exit statuses of all foreground `flutter test`/`flutter analyze` runs (they were piped through `tail`/`grep`/`head`; only the filtered output was kept).
- `../.claude_desktop_probe.log` (raw desktop run log) — **deleted by the implementer** (`rm -f` in the web-build command, 03:12:27Z) before review; only the two monitor lines (error and `exit=1`) survive in `task-outputs/`.
- The built web bundle `probe_web/` and the temporary entry `.claude/auth_probe_main.dart` (deleted; source recovered verbatim as above, the bundle is not recoverable and was not rebuilt).
- Chrome's own console/network capture beyond what `webprobe.js` printed (printed lines and the request path list are in the excerpt).

## Current source inspection (not historical evidence)

Present now in the working tree (branch `refactor/duy/theme`, HEAD `1e6cc14`, uncommitted): `lib/core/services/api_client.dart`, `lib/core/constants/api_constants.dart`, `test/api_client_session_test.dart`, `test/live/live_auth_probe_test.dart`, `docs/FE_SEC_01_IMPLEMENTATION_REPORT.md`, `docs/FE-SEC-02-INTEGRATION-REPORT.md`, `docs/backend-reference/`.

## Implementer-reported without a retained raw artifact

The FE-SEC-01 "10/10" figure and the FE-SEC-01.1 "22/22" and "91/91" counts: 22/22 and 91/91 have transcript excerpts (18:27:29Z and 18:27:43Z); the "10/10" was an earlier intermediate run (18:16:50Z, `+10`) and is not part of this package.

## Clarification (FE-SEC-03)

The original baseline comparison executed **two test files**, not the full Flutter suite (see "Limits"). New, separate evidence for the FE-SEC-03 origin-confinement remediation is in `fe-sec-03/`; nothing above was overwritten or reconstructed.

## Acceptance note (FE-SEC-G)

The final source snapshot is the one hashed in `fe-sec-03.1/source-sha256-at-execution.txt` (48/48, independently verified; see `docs/FE-SEC-INDEPENDENT-REVIEW-REPORT.md`, section 12). The 4/4 and 8/8 live results above belong to an earlier snapshot and were not re-run on it.
