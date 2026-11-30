# GB-05S evidence (candidate)

Baseline `3d7915e`. Layer-1 run: 111 tests, 0 failures, 0 errors, 0 skips (isolated PostgreSQL 16, Java 17, Maven 3.9.6).

| File | Content |
|---|---|
| `gb05s-source-hashes.json` | 276-file source manifest, SHA256 `ef045461b77a79d4ad9b81da003c665f71b85d1252199d6a5b805f6f7a45fd72` |
| `evidence-metadata.json`, `reports/TEST-*.xml` | Totals and compacted surefire reports (14 suites) |
| `compose-smoke-results.txt` | Layer-2 Compose smoke PASS/FAIL lines (main 31/31, restart 6/6, release 7/7, fail-closed) |
| `securityconfig-working-tree-csrf-disabled.patch` | Original uncommitted CSRF-disabled SecurityConfig edit (SHA256 `5d8b66cbabf27c84b105e03416f9c82f1e016b4d4b52e5cc547a6043566fca0b`), kept only for recovery; **not** accepted code |

Local only (ignored): `backend/target/gb05s-final.log`, `gb05s-final-reports/`, `gb05s-tested-src/`, `gb05s-negative-control.log`, `gb05s-compose-run1.log`. Image: `sha256:5e50a91aadf78972ebe158dd8039a596e73b336c373074c1cf3b23921525cba0`.
