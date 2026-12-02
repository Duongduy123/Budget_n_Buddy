# Backend agent entry point

## Completed release-candidate assignment (2026-12-02)

Sol integrates the committed Product and Release checkpoints only in BudgetBuddy_Release (feat/release-engineering), owns maintained tests/infrastructure and current candidate documentation, and performs the authorized local candidate checkpoint. Sonnet remains owner of production application source/contracts. Preserve the original/Product worktrees, protected runtimes and both clean demos. Current schema is V20; see [candidate status](../docs/PROJECT_STATUS.md). Public deployment and registry publication remain unauthorized; final closure separately authorizes normal source/tag publication.


Read [root guardrails](../AGENTS.md), [current status](../docs/PROJECT_STATUS.md), then only the relevant links in [the context index](../docs/CONTEXT_INDEX.md).

The unified full-stack Sonnet agent owns `backend/`, backend runtime tooling and canonical domain/API contracts in `../docs/` (formerly Sonnet B; the Sonnet A/B split is retired and survives only in historical reports). Backend changes are made together with their frontend consumers per the [delivery plan](../docs/MVP_FINAL_EXTENSION_PLAN.md), whose two packages are now internal phases. Astra plans across stacks; Sol verification is optional and bounded; the Human Owner decides business scope and accepts delivery.

- Java 17 / Maven / Spring Boot; canonical persistence is PostgreSQL with Flyway. Run Maven from this directory. `run.ps1` and `run.bat` assume this working directory. Do not use the old H2/demo README assumptions.
- Reuse `event/GroupBudgetService`, `TransactionScopeNormalizer`, allocation, debt/payment, lifecycle and alert services. Standalone finance is implemented behind a default-false capability; do not rebuild it or activate it through an unrelated task.
- Every Event creates exactly one independent GroupBudget. No existing-group attachment/detachment or shared Event finance. `group_budget_id` classifies expenses; preserve `transactions.trip_id` as the Event compatibility mirror.
- Preserve exact whole-VND arithmetic, lock order, lease fencing, authorized historical access, request-key fingerprints and payment recovery. Debt repayments and offsets are not expenses. No inference of wallet movement for a wallet-less expense.
- Keep all applied migrations immutable (including V1). Inspect the highest migration before assigning a new version; current source ends at V20. No database operations are authorized by documentation or by test examples.
- Canonical API references: [FE/BE contract](../docs/FRONTEND-BACKEND-CONTRACT.md), [financial actions](../docs/FRONTEND-FINANCIAL-ACTION-CONTRACT.md), [GroupBudget domain](../docs/group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md). Historical review reports remain unchanged.
- Use [runtime ownership instructions](../docs/group-budget/FRONTEND-INTEGRATION-RUNTIME.md) only for a newly authorized isolated handoff. A dated port/image in an old report is not a running resource assignment. The implementing agent owns start/stop/cleanup of the runtime it starts and consumes it for live integration.

Implementation uses focused, risk-based tests, with fresh evidence attributed to the actual source and runtime; no repeated full milestone acceptance. Standalone finance remains default-false in code; it is enabled explicitly per isolated runtime. Wallet Movement History (wallet_movements, cash-flow reconstruction) is Future Development: do not build it.

## Final project closure authorization

The Human Owner authorizes documentation consolidation, a local documentation checkpoint, normal non-destructive GitHub source/tag publication and CI inspection for the accepted candidate. Preserve application/build/test inputs and other worktrees. No public deployment, paid provisioning, registry publication or real provider activation is authorized. Publication stops on actual credential/history hazards; no force push or branch-protection bypass.
