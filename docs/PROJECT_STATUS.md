# Project status

> Release branch update (2026-12-02): the owner-approved common checkpoint is `370c6f5c9d98684df69d18c26aed38c8e7fb0483`. Release engineering is an uncommitted isolated delta; see [its report](MVP_RELEASE_ENGINEERING_REPORT.md) for current tests, clean demo and pending Product integration. The MVP delivery snapshot below is retained historical context.

As of 2026-12-02 (Asia/Saigon). Base HEAD `92b9a444a627f24a7c93cddbe9931485ceae8c90`, branch `integration/monorepo`. **All MVP-FINAL-DELIVERY changes are uncommitted** (no commit, push or deployment was authorized). Outcome, evidence and limitations: [MVP final delivery report](MVP_FINAL_DELIVERY_REPORT.md). **Awaiting Human Owner final acceptance.**

## Roles (current)

Sonnet = unified full-stack implementation; Astra = architecture/cross-stack planning; Sol = optional bounded independent verification; Human Owner = business decisions and final acceptance. Sonnet A / Sonnet B are retired names that remain only in historical reports.

## Approved decisions (2026-12-02)

| Decision | Status |
|---|---|
| D1-A: Personal Budget keeps gross recorded expense accounting; allocated-share accounting not implemented | Implemented/preserved; verified live |
| D2-A: Wallet Movement History entirely deferred (Future Development) | Not designed, not implemented; recorded as Future Development |
| Standalone GroupBudget finance, member import from accessible groups | Implemented and live-verified (see report); public activation not done |

## Status table

| Area | Status and evidence boundary |
|---|---|
| Monorepo import / context consolidation | Done earlier; unchanged. [Migration report](MONOREPO_MIGRATION_REPORT.md) |
| Backend | Implemented: `GET /api/finance/statistics`; Flyway V19 (system category name repair); Vietnamese payment/offset/archive notifications; simulated AI Vietnamese amount parsing; opt-in `BBIT_STANDALONE_FINANCE` runtime option (code default stays OFF). Focused/regression run: 170 of 171 PASS, the one error is pre-existing at HEAD. |
| Frontend | Implemented: standalone group list/detail/membership/limits/expenses/allocation/archive/leave, `groupBudgetId` expense scope, Event member import (multi-group), Personal Finance statistics, label/dark-mode/desktop-width/locale/narrow-screen fixes, request de-duplication. `flutter analyze` clean; 756 PASS / 4 skipped / 1 FAIL (known baseline, also fails at clean HEAD). |
| Live integration (isolated runtime `bbit-mvp-final-01`, standalone finance ON) | 63/63 API journey checks PASS; browser smoke of login, group list/detail, Personal Finance and account switching PASS with real server data. UI-driven member import and UI-driven payment were not exercised (API level only). |
| GB-01..05S / FDI / P3-INT-01 | Previously accepted milestones, not reopened. |
| GB-05B / GB-05C | Restored-data/dependency and scale work remain outside acceptance. |
| Performance (P3-FINAL-07) | Request counts measured (exact, recording client + browser); server read latency measured; **UI frame/feedback latency UNVERIFIED**. No latency PASS claimed. |
| Release readiness | **Not claimed.** TLS/HTTPS deployment, real FCM/AI providers, native platforms, public activation of the standalone flag and Owner acceptance remain. |
| Runtime | `bbit-mvp-final-01` (project `bbit-mvp-final-01`, loopback `http://127.0.0.1:53603/api`) is left running for Owner inspection; teardown: `bash scripts/compose-smoke/runtime.sh down mvp-final-01`. Protected `budgetbuddy-*` containers were not touched. |

## Future Development (not MVP)

Wallet Movement History and cash-flow reporting; shared GroupFund/group wallets/contributions/fund transfers; attach/detach of existing groups to Events; advanced Event/standalone forecasting and monthly standalone budgets; allocated-share Personal Budget accounting; previously deferred optional features. See [plan section 7](MVP_FINAL_EXTENSION_PLAN.md).

Use the [context index](CONTEXT_INDEX.md) to load evidence progressively. Historical reports keep their original source/runtime identities and limitations.

## Product Hardening (branch `feat/product-hardening`, 2026-12-02)

Uncommitted working-tree changes on top of MVP checkpoint `370c6f5`. Outcome, evidence and limitations: [MVP product hardening report](MVP_PRODUCT_HARDENING_REPORT.md); shared contracts for Sol: [HARDENING_SHARED_INTERFACE.md](HARDENING_SHARED_INTERFACE.md); report material: [report-reference](report-reference/README.md); proposed checkpoint manifest: [PRODUCT_HARDENING_CHECKPOINT_SCOPE.md](checkpoints/PRODUCT_HARDENING_CHECKPOINT_SCOPE.md).

| Area | Status |
|---|---|
| Endpoints / auth / CSRF | Verified live 53/53; `/v3/api-docs.yaml` matcher and opaque-500 error mapping fixed; multipart client added |
| Skeletons / performance | Implemented; cold-boot duplicate reads removed (measured); latency/frame metrics UNVERIFIED |
| Notifications | Verified live 61/61 (simulated push); FCM payload now carries `paymentId`/`offsetProposalId`; real FCM delivery NOT RUN |
| Avatar / Cloudinary | Implemented (`POST`/`DELETE /api/auth/me/avatar`, Flyway **V20**); verified without credentials and with a test double; real Cloudinary NOT RUN |
| OpenAPI / Swagger | 144 operations; `docs/api/openapi.json|yaml`; deterministic export; disabled under `release` |
| Mobile | Config fixes statically validated; Android build/device NOT RUN (no SDK); iOS not buildable on Windows |
| Tests (Product tree) | `flutter analyze` clean; before the secure-storage closure `flutter test` was 757 passed / 4 skipped / 0 failed, after it 8 token-persistence tests need conversion (Sol-owned, listed in shared interface 7.3) |
| Native token storage | Closure: platform secure storage (`flutter_secure_storage`); Web persists none; legacy plaintext deleted; real Keystore/Keychain NOT RUN; 8 existing tests need Sol's conversion (shared interface 7.3) |
| Release guard | Release-mode native builds without an `https://` `API_BASE_URL` refuse to start; CI enforcement is Sol's |
| Runtime | `bbit-hardening-01` (mine, running); the former leftover `bbit-hard-bea-01` was removed after an ownership check |

Migrations: V1..V20. Wallet Movement History and the other Future Development items remain out of scope (D1-A, D2-A unchanged).
