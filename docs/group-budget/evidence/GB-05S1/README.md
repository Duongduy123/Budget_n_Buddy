# GB-05S.1 evidence (remediation candidate)

Baseline `3d7915e` plus the uncommitted GB-05S candidate. Earlier GB-05S evidence (`../GB-05S/`) and the independent review evidence (`../GB-05S-review/`, if present) are preserved unchanged, except that the incorrect `gb04-final.log` reference in `../GB-05S/evidence-metadata.json` was corrected to the real GB-05S log footer (`2026-11-30T17:45:11Z`).

| File | Content |
|---|---|
| `gb05s1-source-hashes.json` | 279-file `backend/src` manifest, SHA256 `38b55b27b97b879eae89c62a11651975bbbcb630732d68625246100b23581bd5`; equal to the copied tested source |
| `inputs.sha256` | Execution-time SHA256 of the build/runner inputs (pom.xml, Dockerfile, .dockerignore, both Compose files, run.sh, smoke.py) and all 279 source files, written by the runner before the image build; re-verified afterwards with 0 mismatches |
| `config-redacted.txt` | Effective merged Compose configuration of the final run (passwords redacted) |
| `image-id.txt` | Built image id `sha256:5cbb54d0a9481b48f3b46070f59959e9a328f532ebf7912204c95ba85b1cd646` |
| `lifecycle.txt` | Attested start / restart (same container id, new start time) / recreate (new id, profile `postgres,release`) / fail-closed container |
| `ownership-before.txt`, `ownership-after.txt` | Resources of the run's project before start (none) and after cleanup (none) |
| `compose-smoke-results.txt` | Fresh smoke: main 31/31, restart 6/6, release 7/7, fail-closed PASS, cleanup verified |
| `runner-failure-injection.txt` | Fake-docker runner tests: 88 passed, 0 failed |
| `collision-probe.txt` | Real disposable collision probe: refused with exit 5, sentinel data `SENTINEL-DATA` intact |
| `evidence-metadata.json`, `reports/TEST-*.xml` | Layer-1 totals (28 tests, 0 failures/errors/skips) and compacted reports (7 suites); build finished `2026-11-30T18:20:51Z` |

Local only (ignored): `backend/target/gb05s1-final.log` (SHA256 `a718746c…2ea7`), `gb05s1-compose-final.log` (SHA256 `e2edc5f0…fa27`), `gb05s1-final-reports/`, `gb05s1-tested-src/`, `gb05s1-tested-pom.xml`, `gb05s1-evidence/`, `gb05s1-run*.log`.
