# GB-03 / GB-03.1 evidence checkpoint

Accepted 2026-11-30 after the independent closure PASS in `../../GB-03-REVIEW-REPORT.md` section 16. Baseline HEAD `90af7f12f695619a3fe3ac4efcc3cc4ef0d1fe5e`; migration V18.

| File | Content | SHA256 |
|---|---|---|
| `gb031-source-hashes.json` | 271-file source/test/resource manifest | `e03e7ac6379b9f90ad3b6d05caf5b5f49e361adce47e652a6e18e7b189fd8ac1` |
| `evidence-metadata.json` | Environment, totals, per-suite counts and hashes | see file |
| `reports/TEST-*.xml` | 15 final surefire reports, compacted | per-suite hashes in metadata |

Result: **77 tests, 0 failures, 0 errors, 0 skips**, BUILD SUCCESS 2026-11-30T12:00:51Z (Docker Java 17 / Maven 3.9.6, isolated PostgreSQL 16.15).

Compaction removed JVM property blocks and captured stdout/stderr (container paths, noisy logs). `original_sha256` in the metadata identifies the full untouched XML files.

Full local-only evidence (git-ignored, not portable): `backend/target/gb031-final-reports/`, `gb031-final.log`, `gb031-tested-src/`, `gb031-source-hashes.json`, plus original GB-03 evidence and `gb03-review/` probes. No secrets are stored in this directory. Preserve the local copies if later forensic comparison is needed.
