# GB-04 evidence (candidate)

Baseline `95ff82f`; no new migration (V18). Final affected run: 86 tests, 0 failures, 0 errors, 0 skips (isolated PostgreSQL 16, Java 17, Maven 3.9.6).

| File | Content | SHA256 |
|---|---|---|
| `gb04-source-hashes.json` | 272-file source/test/resource manifest | `27ee1b38d5fb7954ddaeb2beff2ef7ad196122f1a2823d4f63271ad1dc4a8352` |
| `evidence-metadata.json` | Totals and per-suite counts, original and compact XML hashes | see file |
| `reports/TEST-*.xml` | 16 final surefire reports, compacted (JVM properties and captured output removed) | per-suite hashes in metadata |

Full local-only evidence (git-ignored): `backend/target/gb04-final.log`, `gb04-final-reports/`, `gb04-tested-src/`, `gb04-negative-control.log`, `gb04-focused.log`, `gb04-legacy-*.log`. See `../GB-04-IMPLEMENTATION-REPORT.md`.
