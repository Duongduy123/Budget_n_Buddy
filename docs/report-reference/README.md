# Report-reference index

Durable entry point for academic reports, architecture explanations and maintenance. **Report-preparation entry point (2026-12-02): start at [section 0](#0-report-preparation-guide-documents-0119).** The accepted-milestone material in sections 1-4 below dates from **GB-05A (2026-11-30)** and is kept as written: its wording that GB-05S/GB-05B/GB-05C/GB-06 are "pending" predates GB-05S.1 and the MVP-final delivery (standalone GroupBudget is now implemented; the schema is at V20; GB-05B/GB-05C remain not done). This folder consolidates; it does not replace the authoritative documents it links to. Where two sources disagree, the discrepancy is listed in [section 4](#4-documentation-discrepancies-and-gaps), not silently resolved.

The official project entry point is [README](../../README.md); final source-publication status is in [project closure](../PROJECT_CLOSURE_REPORT.md). Read chapters 01 through 19 in table order for the final report.

## Current integrated candidate (2026-12-02)

Current ancestry, acceptance evidence and final demo are in the [release candidate report](../RELEASE_CANDIDATE_REPORT.md). Fresh integrated results: backend 73 classes / 498 tests / 493 passed / five opt-in skips; Flutter 786 passed / four skips / no failures; API 63/63, security 53/53, simulated notifications 61/61; populated V19-to-V20 preservation and local verified-TLS release profile passed. The original header assertion is unchanged and passes. The 17 numeric diagnostic and separate 24/17 compiled-Web subsets pass; full Chrome suite is blocked at DDC loading. Canonical OpenAPI is structurally/deterministically stable; raw YAML object-key ordering varies. Product-tree metrics below retain their historical source; native devices, real providers and public deployment remain unverified.

## 0. Report-preparation guide (documents 01-19)

Written for the final project report. Each document uses one status vocabulary: **Implemented & verified**, **Implemented, not live-verified**, **Simulated provider**, **Known limitation**, **Future Development**. All 19 documents are final as of 2026-12-02 (no placeholder blocks remain); results are labelled by the source tree they were measured on (MVP-final tree, Product tree, Release branch). Approved decisions **D1-A** (gross recorded expense accounting) and **D2-A** (Wallet Movement History deferred) apply throughout.

| # | Report topic | Document | State |
|---|---|---|---|
| 1 | Product overview and MVP scope | [01](01-product-overview-and-mvp-scope.md) | complete |
| 2 | Project directory structure | [02](02-directory-structure.md) | complete |
| 3 | Overall system architecture | [03](03-system-architecture.md) | complete |
| 4 | Backend module architecture | [04](04-backend-module-architecture.md) | complete (V20 included) |
| 5 | Frontend architecture and state management | [05](05-frontend-architecture-and-state.md) | complete (hardening additions in 15) |
| 6 | Database schema and current ERD | [06](06-database-schema-and-erd.md) | complete through V20; V20 applied and verified on a fresh DB |
| 7 | Entity and relationship descriptions | [07](07-entity-and-relationship-descriptions.md) | complete |
| 8 | Core business rules | [08](08-core-business-rules.md) | complete |
| 9 | API design and OpenAPI reference | [09](09-api-design-and-openapi.md) | complete; 99 paths / 144 operations, committed-spec structural match and local release docs denial verified; raw YAML ordering limitation recorded |
| 10 | Authentication, authorization and CSRF | [10](10-authentication-authorization-csrf.md) | complete; fresh integrated security 53/53 and local verified-TLS release cookie/CSRF checks PASS |
| 11 | Expense, wallet, group and debt workflows | [11](11-expense-wallet-group-debt-workflows.md) | complete |
| 12 | Notification and background-worker architecture | [12](12-notification-and-worker-architecture.md) | complete; notification/alert/push-semantics suite 61/61 PASS (simulated transport); real FCM NOT RUN |
| 13 | AI integration and actual capabilities | [13](13-ai-integration.md) | complete (real Gemini not verified) |
| 14 | Cloudinary avatar storage architecture | [14](14-cloudinary-avatar-storage.md) | complete; backend 53/53 (test double) and 7/7 (unconfigured runtime), validator 27/27; real Cloudinary upload NOT RUN |
| 15 | UI design system and performance | [15](15-ui-design-system-and-performance.md) | complete; skeleton kit implemented, request counts measured (cold boot 19 â†’ 14, Activity open 8 â†’ 1), Product pre-closure tests 757/0 failed; integrated tests 786 passed / four skipped / zero failed; latency/frames/startup UNVERIFIED |
| 16 | Mobile platform support | [16](16-mobile-platform-support.md) | complete (source level): Android config fixes validated statically; Android build/device NOT RUN (no SDK); iOS not possible on Windows |
| 17 | Integration and testing evidence | [17](17-integration-and-testing-evidence.md) | complete; results per source tree (MVP-final, Product, Release); real Cloudinary/FCM and hosted CI NOT RUN; local HTTPS release-policy probe PASS |
| 18 | Deployment architecture reference | [18](18-deployment-architecture-reference.md) | complete as a reference to `feat/release-engineering`; no deployment performed, release readiness not established |
| 19 | Future Development | [19](19-future-development.md) | complete |

Cross-cutting sources for the report: [MVP_FINAL_DELIVERY_REPORT.md](../MVP_FINAL_DELIVERY_REPORT.md), [PROJECT_STATUS.md](../PROJECT_STATUS.md), [HARDENING_SHARED_INTERFACE.md](../HARDENING_SHARED_INTERFACE.md); earlier diagrams in `report&diagrams/` (historical PNGs, including `task3_er_diagram.png`, superseded by [06](06-database-schema-and-erd.md)). Release-engineering documents (deployment guide, CI/CD, test catalogue) are referenced by branch path in [18](18-deployment-architecture-reference.md) and [17](17-integration-and-testing-evidence.md).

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
| Schema, locking, lifecycle, API | [GROUP_BUDGET_TECHNICAL_DESIGN.md](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md) | Â§4 schema, Â§6.2 lock order, Â§6.3 archive/workers, Â§8 alerts |
| Milestones and gates | [GROUP_BUDGET_IMPLEMENTATION_PLAN.md](../group-budget/GROUP_BUDGET_IMPLEMENTATION_PLAN.md) | Execution records appended at the end |
| Current handoff | [GB-03-HANDOFF.md](../group-budget/GB-03-HANDOFF.md) | Status banners at top, historical text below |
| Mirror decision | [GB-03R-ARCHITECTURE-REVIEW.md](../group-budget/GB-03R-ARCHITECTURE-REVIEW.md) | Retain `transactions.trip_id` |
| Milestone reports | `GB-01`â€¦`GB-05A` `-IMPLEMENTATION/REMEDIATION/REVIEW/HARDENING-REPORT.md` in [group-budget/](../group-budget/) | Evidence and review verdicts |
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
| GB-05S (independent verdict PARTIAL) | [evidence/GB-05S](../group-budget/evidence/GB-05S/README.md), [report](../group-budget/GB-05S-IMPLEMENTATION-REPORT.md), [review](../group-budget/GB-05S-REVIEW-REPORT.md) | 111/111 Layer 1; Compose smoke 31+6+7 (original runner) |
| GB-05S.1 remediation (independent PASS; accepted) | [evidence/GB-05S1](../group-budget/evidence/GB-05S1/README.md), [report](../group-budget/GB-05S-REMEDIATION-REPORT.md) | 28/28 Layer 1 affected; runner 88/88; fresh smoke 31+6+7 |

Raw logs, tested-source copies and full XML stay under `backend/target/` (git-ignored, machine-local).

## 4. Documentation discrepancies and gaps

| # | Discrepancy / gap | Where | Status |
|---|---|---|---|
| D1 | Contract sections for GB-01 and GB-03 still say "implementation candidate / not accepted" although accepted | [FRONTEND-BACKEND-CONTRACT.md](../FRONTEND-BACKEND-CONTRACT.md) (GB-01, GB-03 headings), [FRONTEND-FINANCIAL-ACTION-CONTRACT.md](../FRONTEND-FINANCIAL-ACTION-CONTRACT.md) (GB-03 heading) | Open; wording refresh recommended with GB-06 |
| D2 | Group alert rules describe spending "attached to the associated trip"; accepted GB-04 aggregates by canonical `group_budget_id` and covers standalone groups | [GROUP_BUDGET_ALERT_RULES.md](../business-rules/GROUP_BUDGET_ALERT_RULES.md) BR-G01 | Open; semantics for Events are identical (Tripâ†”group is 1:1), standalone behavior is in [SD-12](SYSTEM_DESIGN_DECISIONS.md) and the FE/BE contract GB-04 clarification |
| D3 | Technical Design uses "proposed" wording and a V1â€“V15 baseline; V17/V18 are realized | [Technical Design Â§3, Â§4](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md) | Open; final approval record at its end is authoritative |
| D4 | Design says scope drift returns 409 `FINANCIAL_SCOPE_CHANGED`; the guard raises a generic `IllegalStateException` ("participants changed; retry") and the exception advice maps `IllegalStateException` broadly | [TD Â§6.2](../group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md), `payment/FinancialMutationGuard`, `event/GroupBudgetExceptionHandler` | Open; error-contract refinement noted by GB-03 review |
| D5 | Root README describes the Flutter frontend (mock repositories); no backend architecture document existed before this folder | [README.md](../../README.md) | Partly closed by BACKEND_ARCHITECTURE_OVERVIEW |
| D6 | Personal-finance, wallet, AI and push documents were located but not re-read in full; their rules are referenced, not restated | see section 2 | Open |
| D7 | GB-05A hardening report describes a test as covering the "production" constructor; review found the revised assertion targets the six-argument overload, not the eight-argument `@Autowired` constructor | [GB-05A-REVIEW-REPORT Â§4](../group-budget/GB-05A-REVIEW-REPORT.md) | Test renamed and re-described in GB-05S (candidate); the historical GB-05A report text is left unchanged |
| D8 | The uncommitted `SecurityConfig.java` that disabled CSRF was **not** accepted architecture | [GB-05A-REVIEW-REPORT Â§5](../group-budget/GB-05A-REVIEW-REPORT.md) | GB-05S (candidate): working file replaced by the accepted CSRF-enabled version plus release hardening; the original edit is kept as a patch in evidence; earlier test evidence (GB-04, GB-05A) ran with the CSRF-disabled file |
| D9 | No Compose/Dockerfile/`.dockerignore` documentation existed; the base compose file loads `backend/.env` and publishes fixed ports | [GB-05S report Â§3â€“4](../group-budget/GB-05S-IMPLEMENTATION-REPORT.md) | Closed: integration override; runner ownership/cleanup corrected and accepted in [GB-05S.1](../group-budget/GB-05S-REMEDIATION-REPORT.md) |
| D11 | Root `data-schema.txt` (2026-11-06 DBML) and `report&diagrams/task3_er_diagram.png` are early design models without wallets, splits, payments, group/Trip scope columns or avatar metadata | [06](06-database-schema-and-erd.md) | Closed for the report: use 06 (derived from migrations V1..V20); the originals stay as historical files |
| D12 | `BACKEND_ARCHITECTURE_OVERVIEW.md` still says schema V1-V18 and lists GB-06 as pending | [04](04-backend-module-architecture.md) | Open in the overview (kept as accepted-state record); 04 gives the current picture |
| D13 | The AI tool `transfer_wallet` proposes a `TRANSFER_WALLET` action, but `execute-action` implements only `CREATE_TRANSACTION`, `CREATE_EVENT_BUDGET`, `SAVE_PLAN` | [13](13-ai-integration.md) | Open; reported, not changed (source-level finding, not live-verified) |
| D14 | `application.properties` defaults `spring.jpa.hibernate.ddl-auto=update` while Flyway is the schema authority | [06](06-database-schema-and-erd.md) | Mitigated: the default `postgres` profile sets `none`; documented only |
| D10 | The GB-05S report's CSRF/session wording ("stale token returns 403", concurrent runs "refuse", `-p bb-integration` commands, "never exposed" H2 comment) overstated the implementation | [GB-05S-REVIEW-REPORT](../group-budget/GB-05S-REVIEW-REPORT.md) F1/R1/R2 | Corrected in the FE/BE contract and report-reference documents; the historical GB-05S report text is left unchanged and points to the remediation report |
