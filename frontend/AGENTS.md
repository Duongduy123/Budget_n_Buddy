# Frontend agent entry point

## Completed release-candidate assignment (2026-12-02)

Sol integrates the committed Product and Release checkpoints only in BudgetBuddy_Release (feat/release-engineering), owns maintained tests/infrastructure and current candidate documentation, and performs the authorized local candidate checkpoint. Sonnet remains owner of production application source/contracts. Preserve the original/Product worktrees, protected runtimes and both clean demos. Current schema is V20; see [candidate status](../docs/PROJECT_STATUS.md). Public deployment and registry publication remain unauthorized; final closure separately authorizes normal source/tag publication.


`frontend/` is the only active Flutter source. Read [root guardrails](../AGENTS.md), [current status](../docs/PROJECT_STATUS.md), and the relevant portion of [the delivery plan](../docs/MVP_FINAL_EXTENSION_PLAN.md). The unified full-stack Sonnet agent owns this subtree together with the backend and contracts (formerly Sonnet A/B, retired and kept only in historical reports); Astra coordinates planning; Sol is optional bounded verification; the Human Owner accepts delivery.

- Run Flutter commands from this directory. Keep imported Git history and original reports/evidence intact. Do not edit ignored platform-generated paths to make old absolute paths portable; regenerate with the local SDK only during an authorized build.
- API/domain authority is `../docs/`, especially the [FE/BE contract](../docs/FRONTEND-BACKEND-CONTRACT.md) and [financial contract](../docs/FRONTEND-FINANCIAL-ACTION-CONTRACT.md). `docs/backend-reference/` is a historical snapshot. Older `plans/` and handoffs record earlier checkpoints, not current completion status.
- Load [design entry point](docs/design/README.md), the relevant page recipe, and [P3-INT-01 report](docs/P3-INT-01-INTEGRATION-REPORT.md) only when needed. Preserve its six integration corrections and accepted visual design; no broad redesign.
- Reuse Event workspace presentation, expense/split forms, category limits and payment/receipt flows. Standalone groups get their own model and routes: never create synthetic Trips, conflate Event/group IDs, or classify expenses from `tripId` alone.
- Preserve exact JSON/money validation, actor-scoped caches and pending operations, stale-response fencing, CSRF/session/redirect handling, unknown-write outcomes and same-key recovery. Missing authoritative data is unavailable, never fabricated zero or success.
- Member import selects identities from accessible groups and invokes existing member APIs. No role/financial copying, synchronization or generic import engine.
- Use the isolated runtime started for the current assignment and its `API_BASE_URL`. Keep browser/API hostname consistent for cookies. Do not start/stop/reconfigure backend or Docker resources. The legacy `test_e2e_smoke.ps1` mutates financial data and predates current auth/lifecycle contracts; it is not relocation validation.

Work runs focused tests and measured P3-FINAL-07 checks; report unmeasured performance and unexecuted platforms honestly. Do not add UI placeholders for deferred Wallet Movement History.

## Final project closure authorization

The Human Owner authorizes documentation consolidation, a local documentation checkpoint, normal non-destructive GitHub source/tag publication and CI inspection for the accepted candidate. Preserve application/build/test inputs and other worktrees. No public deployment, paid provisioning, registry publication or real provider activation is authorized. Publication stops on actual credential/history hazards; no force push or branch-protection bypass.
