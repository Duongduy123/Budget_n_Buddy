# Progressive context index

Read only the layer needed for the assigned work. Paths below are monorepo paths; paths inside original reports describe their historical checkout.

| Need | Read |
|---|---|
| Final project closure/publication | [Closure report](PROJECT_CLOSURE_REPORT.md), [official entry point](../README.md) |
| Current integrated release candidate | [Candidate report](RELEASE_CANDIDATE_REPORT.md), exact ancestry, fresh validation, clean demo and limitations |
| Every task | [Root AGENTS](../AGENTS.md), [project context](PROJECT_CONTEXT.md), [status](PROJECT_STATUS.md), then [backend AGENTS](../backend/AGENTS.md) or [frontend AGENTS](../frontend/AGENTS.md) |
| Final extension execution | [MVP final extension plan](MVP_FINAL_EXTENSION_PLAN.md); two packages, decisions, API delta and acceptance |
| Release engineering | [Release report](MVP_RELEASE_ENGINEERING_REPORT.md), [test execution](testing/TEST_EXECUTION_GUIDE.md), [demo accounts](demo/DEMO_ACCOUNTS.md), [deployment](deployment/DEPLOYMENT_GUIDE.md), [CI/CD](deployment/CI_CD_GUIDE.md); final Product integration remains pending |
| Final delivery outcome | [MVP final delivery report](MVP_FINAL_DELIVERY_REPORT.md): implemented scope, live evidence, test results, limitations, Future Development |
| Report preparation (architecture, ERD, rules, workflows, evidence, future work) | [Report-reference entry point](report-reference/README.md): documents 01-19 with status labels and PENDING hardening blocks |
| Product hardening outcome | [MVP product hardening report](MVP_PRODUCT_HARDENING_REPORT.md), [shared interface for Sol](HARDENING_SHARED_INTERFACE.md), [OpenAPI artifacts](api/openapi.yaml) |
| Migration/path provenance | [Monorepo migration report](MONOREPO_MIGRATION_REPORT.md) |
| Group business rules | [Domain contract](group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md), [technical design](group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md), [group alert rules](business-rules/GROUP_BUDGET_ALERT_RULES.md) |
| Existing API and financial semantics | [FE/BE contract](FRONTEND-BACKEND-CONTRACT.md), [financial action contract](FRONTEND-FINANCIAL-ACTION-CONTRACT.md), [timestamp/recovery clarification](group-budget/FDI-CONTRACT-CLARIFICATION-T06-B02.md) |
| Group implementation history, only affected slice | [Original slice plan](group-budget/GROUP_BUDGET_IMPLEMENTATION_PLAN.md); [GB-01](group-budget/GB-01-REVIEW-REPORT.md), [GB-02](group-budget/GB-02-REVIEW-REPORT.md), [GB-03](group-budget/GB-03-REVIEW-REPORT.md), [GB-03R](group-budget/GB-03R-ARCHITECTURE-REVIEW.md), [GB-04](group-budget/GB-04-REVIEW-REPORT.md), [GB-05A](group-budget/GB-05A-REVIEW-REPORT.md), [GB-05S including closure](group-budget/GB-05S-REVIEW-REPORT.md) |
| Runtime ownership | [Canonical runtime instructions](group-budget/FRONTEND-INTEGRATION-RUNTIME.md), [P3-INT-01 historical handoff](group-budget/P3-INT-01-RUNTIME-HANDOFF.md). Obtain a fresh identity for new execution. |
| Frontend behavior/evidence | [P3-INT-01 integration report](../frontend/docs/P3-INT-01-INTEGRATION-REPORT.md), [retained evidence](../frontend/docs/evidence/P3-INT-01/), [final implementation report](../frontend/docs/FRONTEND_FINAL_IMPLEMENTATION_REPORT.md), [earlier delivery plan](../frontend/docs/FRONTEND_FINAL_DELIVERY_PLAN.md) |
| Frontend financial integrity/security, as needed | [FDI decisions](../frontend/docs/FDI-00_DECISION_REGISTER.md), [Batch 03 review](../frontend/docs/FDI-BATCH-03-INDEPENDENT-REVIEW-REPORT.md), [frontend security review](../frontend/docs/FE-SEC-INDEPENDENT-REVIEW-REPORT.md), [API-only cleanup](../frontend/docs/FDI-CLEAN-01-INDEPENDENT-REVIEW-REPORT.md) |
| UI/performance | [Design entry point](../frontend/docs/design/README.md), [page recipes](../frontend/docs/design/PAGE_ATMOSPHERE_RECIPES.md), [rendering rules](../frontend/docs/design/PERFORMANCE_FIRST_VISUAL_RENDERING.md), [P3-FINAL-07](../frontend/docs/tasks/07_performance-regression.md) |
| General backend reference | [Report reference index](report-reference/README.md), [forecast rules](business-rules/FORECAST_ALERT_RULES.md), [daily plan contract](DAILY-PLAN-FRONTEND-CONTRACT.md) only for tasks touching those areas |

`frontend/docs/backend-reference/` contains provenance-preserving snapshots; consult canonical `docs/` before using any copied contract. Earlier `frontend/plans/`, design status notes and root handoffs are historical. Do not mass-load or duplicate them, normalize historical paths, or reinterpret an old acceptance as current runtime evidence.
