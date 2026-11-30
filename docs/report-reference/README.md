# Report-reference index

Durable entry point for academic reports, architecture explanations and maintenance. **Accepted state: through GB-05A (2026-11-30).** GB-05S, GB-05B, GB-05C and GB-06 are **pending, not implemented**. This folder consolidates; it does not replace the authoritative documents it links to. Where two sources disagree, the discrepancy is listed in [section 4](#4-documentation-discrepancies-and-gaps), not silently resolved.

## 1. New consolidated documents

| Document | Purpose |
|---|---|
| [BACKEND_ARCHITECTURE_OVERVIEW.md](BACKEND_ARCHITECTURE_OVERVIEW.md) | Whole-backend structure, data model, cross-cutting mechanisms |
| [BUSINESS_RULES_REGISTER.md](BUSINESS_RULES_REGISTER.md) | Stable rule IDs (`BR-*`) mapped to authoritative sources, status and evidence |
| [SYSTEM_DESIGN_DECISIONS.md](SYSTEM_DESIGN_DECISIONS.md) | Decision records (`SD-*`): problem, solution, rationale, trade-offs, references, evidence |
| [TESTING_AND_VALIDATION.md](TESTING_AND_VALIDATION.md) | Current test architecture, evidence locations, approved three-layer testing policy |

## 2. Existing authoritative documents (reused, not copied)

| Topic | Document | Notes |
|---|---|---|
| Group business rules (GB-01..GB-18) | [GROUP_BUDGET_DOMAIN_CONTRACT.md](../group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md) | Product-owner-approved; changes need PO approval |
| Schema, locking, lifecycle, API | [GROUP_BUDGET_TECHNICAL_DESIGN.md](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md) | §4 schema, §6.2 lock order, §6.3 archive/workers, §8 alerts |
| Milestones and gates | [GROUP_BUDGET_IMPLEMENTATION_PLAN.md](../group-budget/GROUP_BUDGET_IMPLEMENTATION_PLAN.md) | Execution records appended at the end |
| Current handoff | [GB-03-HANDOFF.md](../group-budget/GB-03-HANDOFF.md) | Status banners at top, historical text below |
| Mirror decision | [GB-03R-ARCHITECTURE-REVIEW.md](../group-budget/GB-03R-ARCHITECTURE-REVIEW.md) | Retain `transactions.trip_id` |
| Milestone reports | `GB-01`…`GB-05A` `-IMPLEMENTATION/REMEDIATION/REVIEW/HARDENING-REPORT.md` in [group-budget/](../group-budget/) | Evidence and review verdicts |
| FE/BE API contract | [FRONTEND-BACKEND-CONTRACT.md](../FRONTEND-BACKEND-CONTRACT.md) | Vietnamese; auth, budgets, events, wallets, AI, notifications |
| Financial action contract | [FRONTEND-FINANCIAL-ACTION-CONTRACT.md](../FRONTEND-FINANCIAL-ACTION-CONTRACT.md) | Idempotency table, transfers, offsets |
| Group alert rules | [GROUP_BUDGET_ALERT_RULES.md](../business-rules/GROUP_BUDGET_ALERT_RULES.md) | BR-G01..G10 |
| Personal forecast alert rules | [FORECAST_ALERT_RULES.md](../business-rules/FORECAST_ALERT_RULES.md) | Personal budgets, unchanged |
| Worker lease decision | [ALERT_WORKER_LEASE_OWNERSHIP_DECISION.md](../../ALERT_WORKER_LEASE_OWNERSHIP_DECISION.md) | ADR, Slice 4D |
| Phase closures | [checkpoints/](../checkpoints/) | PHASE_4F_CLOSURE, PHASE_4_FINAL_CLOSURE, SLICE_4E_FCM_ACCEPTANCE |
| Money, transfers, payments | [MONEY-AND-TRANSFER-REVIEW-2026-11-29.md](../MONEY-AND-TRANSFER-REVIEW-2026-11-29.md), [PAYMENTS-SOFT-DELETE-PROGRESS.md](../PAYMENTS-SOFT-DELETE-PROGRESS.md) | Pre-GroupBudget foundations (not re-read in full for this index) |
| AI parsing, daily plan | [AI-ACTION-PARSER-FIXES-2026-11-29.md](../AI-ACTION-PARSER-FIXES-2026-11-29.md), [DAILY-PLAN-FRONTEND-CONTRACT.md](../DAILY-PLAN-FRONTEND-CONTRACT.md) | Not re-verified here |
| Engineering guardrails | [AGENTS.md](../../AGENTS.md) | Worker fencing, push error semantics, credentials, `.env`, Flyway rules |
| Project / backend README | [README.md](../../README.md) (Flutter frontend description), [backend/README.md](../../backend/README.md) | Backend README is short; see overview |

## 3. Evidence index

| Milestone | Location | Result |
|---|---|---|
| GB-03 / 03.1 | [evidence/GB-03](../group-budget/evidence/GB-03/README.md) | 77/77 |
| GB-04 | [evidence/GB-04](../group-budget/evidence/GB-04/README.md) | 86/86 |
| GB-05A | [evidence/GB-05A-review](../group-budget/evidence/GB-05A-review/verification.json) | 151/151, 273-file manifest |

Raw logs, tested-source copies and full XML stay under `backend/target/` (git-ignored, machine-local).

## 4. Documentation discrepancies and gaps

| # | Discrepancy / gap | Where | Status |
|---|---|---|---|
| D1 | Contract sections for GB-01 and GB-03 still say "implementation candidate / not accepted" although accepted | [FRONTEND-BACKEND-CONTRACT.md](../FRONTEND-BACKEND-CONTRACT.md) (GB-01, GB-03 headings), [FRONTEND-FINANCIAL-ACTION-CONTRACT.md](../FRONTEND-FINANCIAL-ACTION-CONTRACT.md) (GB-03 heading) | Open; wording refresh recommended with GB-06 |
| D2 | Group alert rules describe spending "attached to the associated trip"; accepted GB-04 aggregates by canonical `group_budget_id` and covers standalone groups | [GROUP_BUDGET_ALERT_RULES.md](../business-rules/GROUP_BUDGET_ALERT_RULES.md) BR-G01 | Open; semantics for Events are identical (Trip↔group is 1:1), standalone behavior is in [SD-12](SYSTEM_DESIGN_DECISIONS.md) and the FE/BE contract GB-04 clarification |
| D3 | Technical Design uses "proposed" wording and a V1–V15 baseline; V17/V18 are realized | [Technical Design §3, §4](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md) | Open; final approval record at its end is authoritative |
| D4 | Design says scope drift returns 409 `FINANCIAL_SCOPE_CHANGED`; the guard raises a generic `IllegalStateException` ("participants changed; retry") and the exception advice maps `IllegalStateException` broadly | [TD §6.2](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md), `payment/FinancialMutationGuard`, `event/GroupBudgetExceptionHandler` | Open; error-contract refinement noted by GB-03 review |
| D5 | Root README describes the Flutter frontend (mock repositories); no backend architecture document existed before this folder | [README.md](../../README.md) | Partly closed by BACKEND_ARCHITECTURE_OVERVIEW |
| D6 | Personal-finance, wallet, AI and push documents were located but not re-read in full; their rules are referenced, not restated | see section 2 | Open |
| D7 | GB-05A hardening report describes a test as covering the "production" constructor; review found the revised assertion targets the six-argument overload, not the eight-argument `@Autowired` constructor | [GB-05A-REVIEW-REPORT §4](../group-budget/GB-05A-REVIEW-REPORT.md) | P2 follow-up (see TESTING_AND_VALIDATION §6) |
| D8 | Pre-existing, uncommitted `SecurityConfig.java` disables CSRF; it is **not** accepted architecture | [GB-05A-REVIEW-REPORT §5](../group-budget/GB-05A-REVIEW-REPORT.md) | Release blocker, GB-05S |
