# Project status

2026-12-02 (Asia/Saigon). **Current workspace: BudgetBuddy_Release, feat/release-engineering; accepted integrated release candidate; final documentation/source publication authorized.** Current results and source identities: [release candidate report](RELEASE_CANDIDATE_REPORT.md). The former uncommitted-MVP and pre-closure Product reports are historical snapshots.

| Source | SHA |
|---|---|
| Common MVP | `370c6f5c9d98684df69d18c26aed38c8e7fb0483` |
| Release checkpoint | `8c057c421ae7834b3e679a885e1c64fbc2be0161` |
| Product + native secure-storage closure | `edb8cbf1ec7bd89e76e79c7ac74fc8603b6d1cb1` |
| Integration merge | `596a53b37d35239fab6c2064cca1c3d09566d097` |

Backend: 73 classes / 498 tests / 493 passed / five existing opt-in skips / zero failures or errors. Frontend: analysis clean; 786 passed / four skipped / zero failures, with the original header assertion passing. Live API 63/63, security 53/53, simulated notification checks 61/61. V20 and a populated V19 upgrade passed. Canonical OpenAPI is structurally stable; raw YAML key order varies. Local verified-TLS release-profile cookie/CSRF/proxy checks passed.

The 17 compiled-JavaScript numeric checks and separate 24/17 compiled-Web subsets pass. Full Chrome financial suite remains UNVERIFIED after one bounded DDC-loading timeout. Android is blocked by missing SDK; iOS, real device storage, real providers and public deployment are not verified. Focused Product browser status is in the candidate report.

Final clean demo: [UI 5558](http://127.0.0.1:5558), API through the same origin; runtime demo-rc-20261202-01, eight real backend-created fictional accounts ([guide](demo/DEMO_ACCOUNTS.md)). The baseline demo remains untouched in its pre-existing stopped state (historical UI 5557 / API 62284); its original containers and volume are retained. Only the final demo on 5558 is claimed running. No automated mutations target either clean demo.

Sonnet owns production application contracts/source; Sol owns this authorized integration/test/release-candidate assignment; Astra remains architecture coordination; Owner accepts the candidate and authorizes any later deployment. Original and Product working directories are preserved. Only explicitly authorized local checkpoint/integration/candidate commits are in scope; no push or public deployment.

D1-A: gross recorded expense accounting, repayments neither income nor expense. D2-A: Wallet Movement History remains Future Development, alongside shared funds/group wallets/contributions/cross-Event finance and other previously deferred features. No scope expansion.

Historical evidence: [MVP delivery](MVP_FINAL_DELIVERY_REPORT.md), [Product hardening](MVP_PRODUCT_HARDENING_REPORT.md), [accepted Release baseline](MVP_RELEASE_ENGINEERING_REPORT.md). Their counts and runtime identities are not current validation claims.

Current closure: [project closure report](PROJECT_CLOSURE_REPORT.md). Source publication results and exact documentation commit/tag identities are recorded in the final owner handoff; public deployment and real provider activation remain unauthorized.
