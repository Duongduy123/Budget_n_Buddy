# Application corrections requested from Sonnet
The Release worktree owns tests/infrastructure. These findings are reproduced against checkpoint 370c6f5 plus release-only test fixes; production source was not edited.

| Finding | Reproduction / evidence | Requested bounded correction |
|---|---|---|
| Desktop Profile fixed header exceeds existing 50% assertion | frontend/: flutter test --reporter expanded; persistent_header_test measured header proportions 1280x800; fresh 756 passed / 4 skipped / 1 failed, same baseline | Correct actual Profile header/layout proportion while preserving approved design and accessibility; retain the assertion. Coordinate with the active header hardening delta |
| Avatar endpoint absent from common MVP checkpoint | Product Hardening WIP deliberately excluded; avatar tests cannot certify an implementation not yet integrated | Provide completed Product snapshot and provider-test-double contract for upload/remove, invalid/oversize images, storage failure and response auth |
| Final UI mutation acceptance depends on Product completion | Live demo/Web here are the MVP baseline, not the final avatar/security/mobile snapshot | Hand off exact completed source so final browser/payment/import/archive/account/CSRF acceptance targets the integrated tree |

Fixture-only failures are handled in Release tests and recorded in the test report; they are not application defect claims. Historical test totals are not represented as new runs.

Sonnet's completed Product report is now available in BudgetBuddy_Product/docs/MVP_PRODUCT_HARDENING_REPORT.md. It reports the header correction and 757/4/0 native results. Product remains uncommitted; these claims require independent integrated verification. No Product application source was copied into Release.

## Integrated candidate closure (2026-12-02)

The original header assertion now passes unchanged in the integrated 786-pass/four-skip suite. The pending avatar provider-double/CSRF/persistence checks are permanent and pass in the 498-test backend campaign. Browser file selection, preview, explicit unconfigured 503 preservation, Web cookie/CSRF and expired-session/account recovery passed. No production-source correction was needed in this integration. Full Chrome/DDC loading remains blocked; raw OpenAPI YAML key ordering varies, while structure and canonical exports are stable. Current scope and evidence: [candidate report](../RELEASE_CANDIDATE_REPORT.md). Earlier requests above retain their baseline source context.
