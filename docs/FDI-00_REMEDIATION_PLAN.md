# FDI-00 — Frontend remediation plan

> **Update 2026-12-01:** this package now lives in `docs/` (it was at the repository root when written). FE-SEC is independently accepted at `b432838a3bd0878292305add572b078bf8c8b2f3`; statements below that FE-SEC R-01 closure is pending are historical. The original text is otherwise unchanged.

Date: 2026-12-01 (Asia/Saigon). **PLANNING ONLY. All implementation tasks are DRAFT — NOT AUTHORIZED.**

## Executive summary

Accounted for **32/32 findings: 32 still valid at source level, 0 already resolved, 0 requiring baseline revalidation**. Runtime consequences remain unverified. A valid finding may describe an integration gap rather than a mandatory release feature. Owner choices and missing canonical specifications block selected implementations, not the recognition of those gaps.

Recommend account isolation first, then exact money and strict response boundaries, identity/payload corrections, authoritative financial state, and approved feature slices. There are **22 proposed bounded tasks: 21 implementation tasks and one final QA task**. Each needs separate Human Owner authorization and independent review. This package neither dispatches agents nor authorizes implementation, tests, live access, commits or promotion.

## 1. Baseline and delta reconciliation

- Branch: `refactor/duy/theme`; HEAD: `1e6cc149013e854716e925494ea315273800520a`.
- Starting tracked working delta: `lib/core/constants/api_constants.dart`, `lib/core/services/api_client.dart`; 223 insertions / 61 deletions against HEAD. These were existing FE-SEC work, included in the audit hashes. Concurrent FE-SEC-03 later changes the delta to 260 insertions / 61 deletions; see §9.
- Observed untracked paths before planning: `.claude/`, `FRONTEND_DATA_INTEGRITY_AUDIT.md`, `docs/FE-SEC-02-INTEGRATION-REPORT.md`, `docs/FE-SEC-INDEPENDENT-REVIEW-REPORT.md`, `docs/FE_SEC_01_IMPLEMENTATION_REPORT.md`, `docs/FRONTEND_DATA_INTEGRITY_AUDIT.md`, `docs/backend-reference/`, `docs/evidence/`, `test/api_client_session_test.dart`, `test/live/`.
- Git warns that the sandbox cannot read the global ignore file. Status is observed output, not certification of global-ignore behavior.
- No frontend-path ancestor or local AGENTS.md was found in the paths checked. No backend checkout inspection was necessary.
- The two audit copies are byte-identical: SHA-256 `2D725570FF12F5976F08816159147C96C8851E4C32588451615228C9CEEF2C4B`. Root audit is the planning baseline; do not edit either copy.
- At planning start, audit hash comparison found **all 123 lib Dart files, pubspec.yaml, and both primary contracts matching**. The runtime handoff differs from its audit snapshot, as anticipated. At final reconciliation, only api_client.dart among these source files has changed concurrently: 122 lib files, pubspec.yaml and both primary contracts still match. Targeted shared-transport revalidation is recorded in §9; no full audit repetition was needed.
- Additional documents now present include the independent FE-SEC review and duplicate audit/evidence. Review their implications; do not infer source fixes from new reports.
- Captured a separate in-memory inventory of 370 existing files under lib/test/docs/.claude/.agents/plans plus pubspec files and root audit before creating this package. Final comparison is recorded below. No snapshot file was written.

### Evidence reconciliation

| Reference | Current meaning for FDI planning |
|---|---|
| Root audit §§A, C, F and hash appendix | Source-confirmed baseline; proposed reproductions were NOT RUN. Preserve evidence for unchanged findings. |
| FE_SEC_01_IMPLEMENTATION_REPORT.md §§2–8 | Retain no replay, auth generations, cookie/token association, production client wiring. Early counts/live-pending text are historical. |
| FE-SEC-02-INTEGRATION-REPORT.md §§4–7 | Reports corrected native 4/4 and Chrome client-layer 8/8 against an isolated Java runtime; these are inherited report claims, not executions in FDI-00. Invalid financial payload rejection does not prove valid financial mutations. |
| FE-SEC-INDEPENDENT-REVIEW-REPORT.md, verdict and R-01 | Historical independent verdict PARTIAL found off-origin CSRF leakage. Concurrent FE-SEC-03 now adds an origin guard and redirect confinement, with retained focused logs; independent closure review is still pending. No checkpoint approval is inferred. This is an external prerequisite, not a 33rd FDI finding. |
| ApiAuthRepo.logout and ApiClient._send targeted read | Cookie-only logout remains bearer-gated. HTTP generation protection does not clear app controllers. FDI-006/007/024 remain valid. |
| P3_FINAL_IMPLEMENTATION_HANDOFF.md §§1–3; P3_FINAL_06C_REPORT.md checkpoint/06C.1 | UI implementation accepted/locked, including headers/navigation. Historical mock-browser/widget claims do not prove live integration. Performance P3-FINAL-07 remains not started. |
| backend-reference runtime handoff and README | Dated deployment references, not proof a service is currently available. FE-SEC-03 changes README to explicitly historical runtime identity (R-02 candidate correction). Do not probe or reuse a port without fresh runtime ownership approval. |

## 2. Complete finding traceability

Status V = still valid, SOURCE_VERIFIED by preserved unchanged audit evidence; runtime unverified. Owner is the single accountable disposition owner; dependency contributors do not change that ownership. T numbers refer to the task-contract document. OWNER_DECISION means approval is pending, not a decision made here.

| Finding ID | Severity | Current Status | Disposition | Root Cause | Owner | Dependency | Target Milestone |
|---|---|---|---|---|---|---|---|
| FDI-001 | P0 | V | FIX_NOW | Fabricated account ID; canonical membership not reloaded | Sonnet A | T01 before live mutations; T03 | FDI-01 |
| FDI-002 | P0 | V | FIX_NOW | Lossy transfer text sanitation | Sonnet A | T02 | FDI-01 |
| FDI-003 | P0 | V | FIX_AFTER_DEPENDENCY | No operation key/body retention or recovery | Sonnet A | T01,T02,T06; B02; T05 | FDI-01 |
| FDI-004 | P1 | V | FIX_AFTER_DEPENDENCY | Personal ledger/equal share treated as event debt | Sonnet A | T01,T06,T07; T10 | FDI-04 |
| FDI-005 | P1 | V | FIX_NOW | Local toggle claims settlement | Sonnet A | T10 removes false claim; D06 gates real flow | FDI-04 early containment |
| FDI-006 | P1 | V | FIX_NOW | Buddy memory/disk async ownership not fenced | Sonnet A | T01 | FDI-02 first |
| FDI-007 | P1 | V | FIX_NOW | App-lifetime caches and unordered loads | Sonnet A | T01 | FDI-02 first |
| FDI-008 | P1 | V | OWNER_DECISION | Current budget/balance invented as income history | Human Owner | D01; T08 | FDI-03 |
| FDI-009 | P1 | V | FIX_AFTER_DEPENDENCY | Participant/split consent absent | Sonnet A | T01,T02,T06,T07,T10; T11 | FDI-04 |
| FDI-010 | P1 | V | OWNER_DECISION | Debt/payment/receipt/offset frontend absent | Human Owner | D06,D10; B03; T12–T14 | FDI-04 |
| FDI-011 | P1 | V | FIX_AFTER_DEPENDENCY | Raw AI proposals bypass typed consent/recovery | Sonnet A | T01,T02,T06,T07; D10,B01; T16 | FDI-05 |
| FDI-012 | P2 | V | FIX_AFTER_DEPENDENCY | Buddy action result not reconciled with providers | Sonnet A | T07,T16 | FDI-05 |
| FDI-013 | P2 | V | FIX_NOW | Required response fields silently default/coerce | Sonnet A | T06 uses T02 money rules | FDI-03 early prerequisite |
| FDI-014 | P2 | V | FIX_AFTER_DEPENDENCY | Delete refresh misses refunded wallet | Sonnet A | T01,T06; T07 | FDI-03 |
| FDI-015 | P2 | V | OWNER_DECISION | Manual local savings presented without clear ownership | Human Owner | D02; T19 | FDI-06 |
| FDI-016 | P2 | V | OWNER_DECISION | Temporary OCR bytes look like retained attachment | Human Owner | D03; T19 | FDI-06 |
| FDI-017 | P2 | V | FIX_NOW | Inclusive midnight bucket end drops final-day rows | Sonnet A | T08; calendar semantics check | FDI-03 |
| FDI-018 | P2 | V | FIX_AFTER_DEPENDENCY | Load failures rendered as authoritative empty/zero | Sonnet A | T01,T06,T07,T10 where event header affected; T09 | FDI-03 |
| FDI-019 | P2 | V | FIX_AFTER_DEPENDENCY | Load-once history depends on foreground push | Sonnet A | T01,T09; T21 | FDI-06 |
| FDI-020 | P2 | V | FIX_NOW | Hidden budget/group defaults; destroyed units | Sonnet A | T02; T15 | FDI-05 |
| FDI-021 | P2 | V | OWNER_DECISION | Category-limit mutation UI missing | Human Owner | D08; T01,T02,T06,T07; T18 | FDI-04 |
| FDI-022 | P2 | V | OWNER_DECISION | Dormant template APIs mistaken for reachable feature | Human Owner | D05; T20 optional | FDI-06 |
| FDI-023 | P3 | V | FIX_NOW | Missing recommendation rating replaced with 4.5 | Sonnet A | T15 | FDI-05 |
| FDI-024 | P1 | V | FIX_NOW | Bearer existence used as cookie-session proxy | Sonnet A | FE-SEC R-01 coordination; T01 | FDI-02 first |
| FDI-025 | P2 | V | FIX_AFTER_DEPENDENCY | Confirmed write and failed GET share failure result | Sonnet A | T01,T06; T07 | FDI-03 |
| FDI-026 | P2 | V | BACKEND_DEPENDENCY | Input provenance dropped; enum semantics not pinned | Sonnet B | B04 canonical mapping; T17 | FDI-05 |
| FDI-027 | P2 | V | FIX_AFTER_DEPENDENCY | Filtered/all-time numerator versus monthly denominator | Sonnet A | T06,T07; T08 | FDI-03 |
| FDI-028 | P1 | V | FIX_NOW | Missing exact JS-safe VND validation | Sonnet A | T02; T06 response enforcement | FDI-01 |
| FDI-029 | P2 | V | OWNER_DECISION | Unsupported description silently discarded | Human Owner | D04; T19 | FDI-04 |
| FDI-030 | P1 | V | FIX_AFTER_DEPENDENCY | Create serializer reused for metadata PUT | Sonnet A | T02,T06; T04 | FDI-01 |
| FDI-031 | P2 | V | OWNER_DECISION | Array parser result collapsed to first draft | Human Owner | D07,B04; T17 | FDI-05 |
| FDI-032 | P2 | V | FIX_AFTER_DEPENDENCY | Notification target arguments ignored | Sonnet A | T01,T09,T10; D06 for recovery destinations; T21 | FDI-06 |

No finding is marked DEFER before scope approval. Human Owner can approve deferral of optional capabilities; the associated misleading success/data behavior still requires correction or disabling before release.

## 3. Root causes and minimal boundaries

| Shared cause | Findings | Consolidated correction |
|---|---|---|
| Exact value and payload boundaries | 002,020,028,030,009,026 | Small reusable whole-VND validation in current layers; endpoint-specific payloads and provenance; no finance framework. |
| Unvalidated authoritative responses | 013,028,018,023 | Explicit required/optional fields; reject invalid money/IDs/dates/shapes, nullable ratings; surface data errors. |
| Account state lifetime | 006,007,024 | Existing controller reset/switch plus actor/generation/revision checks, captured persistence keys and correct remote logout. |
| Mutation versus subsequent reads | 012,014,025,007 | Preserve confirmed result, invalidate affected current controllers, discard older GETs; retry reads separately. |
| Incorrect financial semantics | 004,008,017,027 | Event-wide authoritative spending/debts, truthful charts and matching calendar/scope. |
| Operation uncertainty and consent | 003,005,009,010,011 | Per-operation immutable request identity, type-specific review, endpoint-specific reconciliation. No universal retry. |
| Honest feature/data availability | 015,016,018,019,021,022,029,031,032 | Owner-scoped UI integration/disclosure, real destinations, refresh and visible unavailable states. |

Preserve integer ID namespaces end-to-end. Event/Trip aliases refer to one resource; GroupBudget IDs are separate. GroupBudget is the canonical allocation/debt/offset scope per the GB-03 revision; use confirmed Event↔group association, never numeric substitution. Standalone finance capability stays OFF.

## 4. Milestones, dependencies and effort

Effort is relative implementation/review breadth, not a time estimate. Every node includes bounded independent review. No dependency completion automatically authorizes the next task.

| Proposed milestone | Tasks | Relative effort | Gate / execution boundary |
|---|---|---|---|
| FDI-02 Account & Session Isolation | T01 | Large | First. Coordinate FE-SEC R-01 separately; no shared-client overwrites. |
| FDI-01 Financial Safety | T02,T03,T04,T05 | Medium each; milestone Large | T02 after T01; T06 before T04/T05; T03 needs no invented API. |
| FDI-03 Authoritative Data & State | T06,T07,T08,T09 | Medium each; milestone Large | Move T06 early after T02. T08 needs D01; event-state part of T09 after T10. |
| FDI-04 Event Financial Integration | T10,T11,T12,T13,T14,T18; T19 event metadata portion | T10/T11/T12 Medium; T13/T14 Large; T18 Medium | T10 early removes false settlement; D06 gates T12–T14; D08 gates T18. |
| FDI-05 Buddy AI & Expense Integration | T15,T16,T17 | T15 Small; T16 Large; T17 Medium | Unsupported-write containment in T16 early. SAVE_PLAN blocked by B01/D10; T17 by B04/D07. |
| FDI-06 Remaining Integration | T19,T20,T21 | Small/Medium/Medium | D02–D05 for disclosures/templates; T20 optional. T21 uses approved recovery destinations only. |
| FDI-07 Final QA | T22 | Large | Only accepted, approved release slices; unresolved blockers prevent release. |

Recommended task order: **T01 → T02 → T06 → T03 → T04 → T05 → T07 → T10 → T16 containment → T08/T09 → T11 → approved T12 → T13 → T14 → T15 → remaining authorized T16 → T17/T18/T19/T21 → optional T20 → T22**. Slash-separated nodes indicate independent scheduling choices, not authorization for concurrent edits. T15 may move earlier once T02 is accepted. Review T16 containment separately before enabling any write; its blocked SAVE_PLAN scope stays disabled.

Release-blocking false claims in T08/T10/T16 must be contained before financial feature acceptance; they must not wait for optional feature build-out. Decisions enabling a smaller release must explicitly disable the affected unsafe action or misleading display. There is no requirement to build all backend capabilities.

## 5. Backend dependency assessment

Paths below are relative to /api. M = FRONTEND-BACKEND-CONTRACT.md; F = FRONTEND-FINANCIAL-ACTION-CONTRACT.md, both under docs/backend-reference. “Documented” means contract/source-baseline support, **not current runtime readiness**.

| Finding ID | Required Behavior | Existing Endpoint/Contract | Backend Readiness | Sonnet B Action | Blocking Status |
|---|---|---|---|---|---|
| 001 | Real account membership and canonical reload | POST /trips/{id}/members userId/email; F membership | Documented; FE misuse | None; preserve legacy alias error behavior | FE correction unblocked |
| 002,028 | Exact safe whole-VND values | M Exact VND inputs and session decision | Documented backend integer rules | No endpoint changes | FE correction unblocked |
| 003 | Own-wallet keyed retry | POST /wallets/transfer; F Idempotency, Transfer capabilities | Optional key supported; no member receipt lookup | B02 confirm retention/replay semantics if not fully specified | Baseline exact-key safety supported; recovery beyond it blocked pending B02 |
| 004,005 | Spending distinct from remaining debt; no simulated completion | M §4, GB-03; event transactions/member summaries/debts; group summary | Documented | No new API; verify deployment in later approved integration | T10 unblocked |
| 006,007,024 | App isolation and both logout modes | M §2, §8, GB-05S.1; POST /auth/logout | Documented; transport review PARTIAL | No backend changes; FE-SEC owner closes R-01 | T01 coordination gate |
| 008,017,027 | Honest analytics and aligned periods | GET /transactions/analytics, /summary; GET /budgets/month; M §§3,5 | Expense metrics documented; no historical income contract supplied | Only if D01 chooses real inflow: supply authoritative series contract | Remove false series unblocked after decision |
| 009 | Explicit subset/manual allocation | POST /transactions split inputs; F expense selection | Documented; FE omits fields | None | FE work after shared prerequisites |
| 010 | Own debts, history, payment, routing, proposals | GET /debts/mine, /wallet-transfers, /debts/{id}/payments; F debt/payment/offset sections; M GB-03 | Existing supported contracts; optional FE feature breadth | B03 pin complete DTO/receipt/error/recovery examples, canonical group routes and former-member access | Full T12–T14 gated by D06/B03; disabling false settlement not blocked |
| 011,012 | Supported typed AI writes and reconciliation | POST /ai/buddy/execute-action; M §6, Parser and plan recovery revision | CREATE_TRANSACTION/CREATE_EVENT_BUDGET no generic idempotency; SAVE_PLAN spec linked but absent | B01 supply DAILY-PLAN-FRONTEND-CONTRACT.md; verify auto-write false and enabled types | Disable unsafe proposals now; SAVE_PLAN blocked |
| 013,018 | Required schema and explicit unknown/error | M §§1,5,8; endpoint DTOs | Baseline enough for documented fields | Clarify only ambiguous required/optional fields; no generic schema expansion | Known field validation unblocked |
| 014,025 | Confirm write then refresh | DELETE /transactions/{id}; budget POST/PUT; M §8, F cancellation | Documented | None | FE work unblocked |
| 015 | Local manual savings or synced ownership | No savings endpoint in supplied contracts | Synced feature absent | Only on D02 sync choice: design/pin separately | Disclosure can proceed after D02 |
| 016 | Temporary image or persisted attachment | /expenses/parse-image is parsing; mutation DTO has no attachment reference | Persisted attachment contract absent | Only on D03 persistence choice: storage/upload/access/lifecycle contract | Temporary-use disclosure after D03; no guessed upload |
| 019,032 | Fresh inbox and target authorization | /notifications, /notifications/unread-count; M §7; existing target resources | Documented; group-only route may be unavailable in FE | No API change; clarify unsupported target only if needed | T21 supported targets unblocked |
| 020,023 | Valid budget/count, honest rating | /ai/buddy/chat, /recommend-activities; M §6 | Documented | No new API | FE correction unblocked |
| 021 | Category limits and category management scope | M §§3,4,5: personal replacement vs event per-category requests | Existing APIs | None unless D08 adds an invariant not enforced by backend | Scope decision, not backend defect |
| 022 | Reachable template draft selection | /templates; M §5 | Documented | None | D05 release choice |
| 026,031 | Source provenance and review all candidates | TransactionDto inputSource; parser arrays; M §6 | Array supported; enum semantics not fully pinned | B04 provide allowed enum values/mapping, edited-draft semantics | Provenance gated; multi-candidate UX by D07 |
| 029 | Honest description persistence expectations | Event create/update DTOs omit description | Unsupported field | Only on D04 persist choice: agreed DTO/storage contract | FE disclosure/remove after D04 |
| 030 | Metadata-only PUT; opening balance create only | PUT /wallets/{id}; F lifecycle | Documented; FE misuse | None | T04 unblocked after common validation |
| Adjacent limitation | Honest unavailable external sync | /wallets/{id}/sync; M §5 | Explicitly unavailable | No sync work unless separately approved D09 | No fake success; not a new FDI finding |

### Missing specifications and requests to Sonnet B

- **B01:** Supply versioned daily-plan canonical wire/recovery specification: modes, day/timezone, items, versions, keys, lookup, journal retention including SUCCEEDED, conflict handling. Do not infer absent detail/receipt paths. Also pin supported execute-action payload/result/resource fields and the deployment auto-write setting.
- **B02:** Supply referenced MONEY-AND-TRANSFER-REVIEW-2026-11-29.md and confirm own-wallet replay duration, key conflict and response semantics, restart/multi-tab reconciliation limits. The transfer section's “current UI” describes a sibling/reference implementation, not this fe checkout; source takes precedence.
- **B03:** Existing member-payment contracts already specify receipt lookup and actor-key journals. Obtain canonical complete receipt/DTO examples and recovery retention/errors needed to implement adapters, including GroupBudget revisions and former-member proposal access. No standalone receipt/recovery specification is present in this snapshot; do not invent one. Do not request changes merely to reimplement documented endpoints.
- **B04:** Pin inputSource enum and reviewed/edited draft mapping from canonical DTO/source. Parser arrays already exist; do not request a batch creation API just to review several drafts.
- Attachment persistence and synced savings specs are missing **only if chosen**. They are not automatic backend assignments. Current supplied Event DTO does not support description.

## 6. UI conflict and execution boundaries

| File/Module | Current UI Work | Remediation Requirement | Conflict Risk | Recommended Execution Boundary |
|---|---|---|---|---|
| app.dart; auth/Buddy/shared controllers | 06C routing, shell registry; FE-SEC auth wiring nearby | T01 lifecycle; T16,T21 routing/action refresh | High | Rebase task allowlist to accepted HEAD; coordinate auth/client owner; preserve registry/navigation. |
| api_client.dart; api_constants.dart; session tests | Dirty FE-SEC-03 candidate; independent closure pending | T01 logout integration; future route constants | High | FE-SEC owner obtains independent R-01 closure; T01 normally changes repo/controller, not transport. Any client edit needs revised allowlist/review. |
| wallets_page.dart; api_wallet_repo.dart; wallet entity | Accepted Aurora Aqua / carousel | T02,T04,T05 exact validation/metadata/recovery | High | Serialize wallet tasks; change form controls/data only; keep geometry/carousel/material. |
| dashboard_page.dart; personal_finance_page.dart; finance_chart_panel.dart | Accepted fixed headers, chart cards and period toggles | T08,T09,T19 truthful series/states/local labels | High | Data binding/labels only; D01 approves semantics; preserve header and chart containers. |
| trips_page.dart; trip_detail_page.dart; workspace controller | Accepted Golden Horizon/Journey, pinned tabs, event lock | T03,T10–T14,T18,T19 | High | Early T10 removes false success without workspace redesign; enable deeper flows only after approved destinations/consent controls. |
| record_expense_page.dart; transaction model/repo | Accepted unified four-option entry, locked event | T02,T11,T17,T19 | High | One owner/task at a time; keep event lock and selected date; explicit approval for added participant/candidate controls. |
| transactions_page.dart; budget controller/pages | Accepted Aqua Pearl sticky filters, budget dialogs | T07–T09,T18 | Medium/High | Keep filter/scroll behavior; separate official monthly progress from filtered subtotal. |
| buddy widgets/controller/models | Current chat/action cards and recommendations | T01,T15,T16 | High | Clear stale actions first; supported-action validation before enabling writes; retain typography/card surfaces. |
| notifications controller/sheet; push service | Shared header actions and push lifecycle | T09,T21 | Medium/High | Preserve HeaderActions and push token ownership safeguards; consume real targets without group/event substitution. |
| Shared tokens/material/layout/Login | Locked design, existing rendering improvements | No redesign required | High if touched | Outside task allowlists; no runtime blur, idle tickers, dependency or rendering-framework change. |

The accepted UI baseline is available in the handoff; check for new concurrent edits at each authorization. Controller/repository-only slices can proceed after owner approval and source freshness checks. Shared form, route, auth and notification slices require explicit coordination. If a file moves while a task runs, stop/reconcile that delta; never restore or overwrite another agent's changes.

## 7. Acceptance and independent review

Evidence levels:

- **SOURCE_VERIFIED:** reviewed source/data path supports a stated property; no claim of executed behavior.
- **TEST_VERIFIED:** focused tests executed with retained raw output and assertions on payloads/state/results.
- **RUNTIME_VERIFIED:** behavior demonstrated against an expressly assigned isolated backend, recording commit/image/config, actor identities (redacted), request sequence and authoritative before/after state.

A code change alone never closes a finding. Record per-finding source evidence plus necessary focused tests, and runtime evidence where financial/session integration requires it. Inherited unaffected evidence can be reused only with file hashes, matching conditions and limits recorded. FDI-00 ran **no tests or services**.

Release blockers:

| Check | Evidence required before accepting affected release behavior |
|---|---|
| Wrong-account membership (001) | Exact email/real ID request; mismatch/closed-user rejection; canonical reload; isolated intended membership verification. |
| Incorrect amounts (002,020,028,030) | Strict input/payload/adapter tests including JS-safe boundaries; metadata balance absent; authorized web/backend boundary checks. |
| Duplicate transfer after uncertainty (003) | Persist-before-send key/body; restart and competing-tab scenarios; isolated dropped-response test proves one debit/credit. No wrong receipt endpoint. |
| Cross-account exposure (006,007,024) | Deferred A requests/storage completion after B login, empty/error B views, disk-key isolation; cookie-only and bearer logout runtime verification. |
| Fabricated history (008) | Approved metric semantics; absent budget/inflow never yields invented income; period-specific data fixtures. |
| False settlement (004,005,010) | No local completion badge; optional real settlement only after receipt/debt confirmation and recovery tests. |
| Unsupported AI writes (011) | Unknown/TRANSFER_WALLET/SET_BUDGET disabled; exact consent, success:false handling, uncertain result and no auto-write workaround. |
| Malformed responses (013,018,028) | Missing/fractional/overflow IDs or money, invalid dates, non-list 2xx and incomplete write results cannot become fabricated business success. |
| Approved visual behavior | Equivalent-data screenshot/widget comparison at 360×800,390×844,430×932, desktop shell, dark mode and enlarged text; preserve navigation, carousel, sticky tabs, form context. |

Runtime financial tests require disposable isolated accounts/data and explicit environment ownership approval. Never use real financial records. No financial POST is retried to repair a failed GET. 401, CSRF 403, business 403 and 409 keep distinct handling; no automatic new-key replay.

After every task and milestone, Sol reviews only its approved diff, exact file inventory, linked findings and fresh targeted evidence. Human Owner accepts or requests remediation; no automatic next task, checkpoint, commit or promotion. T22 composes accepted slice evidence and explicitly records NOT RUN/UNVERIFIED/owner-approved exclusions. Independent FE-SEC-03 closure review remains a release prerequisite for the shared transport; performance acceptance remains separately pending.

## 8. Risks and unresolved limits

- Backend contracts are snapshots; endpoint existence does not establish current deployment readiness.
- Shared response validation can expose previously hidden errors; pair with explicit unavailable states, preserve legitimate null/zero semantics and do not silently drop rows.
- Non-idempotent expense/event/member creation cannot gain exactly-once guarantees from button disabling or a client journal. Ambiguous results require reconciliation.
- Integer-safe validation must run before lossy conversions, including decoded responses on web; source inspection alone cannot certify browser precision behavior.
- Personal budgets have no optimistic version/ETag guarantee. Do not promise cross-tab lost-update prevention.
- Full event-financial, savings, receipt and template capabilities are not automatically approved release scope.
- No visual or runtime acceptance was performed for this planning package; historic test counts are not new evidence.

## 9. Planning package verification

Coverage checks found 32 unique traceability rows, 32 finding-to-task rows, 22 task contracts, all 22 marked DRAFT — NOT AUTHORIZED, and ten new decision entries. Every contract has all 13 required sections. Primary dispositions: 11 FIX_NOW, 12 FIX_AFTER_DEPENDENCY, eight OWNER_DECISION, one BACKEND_DEPENDENCY. No implementation/test/service command was executed by this planning task.

At 10:47 +07:00, comparison of the 370-file planning-start inventory found **six concurrently changed files, ten added files, zero removed files**:

- Changed: lib/core/services/api_client.dart; test/api_client_session_test.dart; docs/FE_SEC_01_IMPLEMENTATION_REPORT.md; docs/FE-SEC-02-INTEGRATION-REPORT.md; docs/backend-reference/README.md; docs/evidence/FE-SEC/README.md.
- Added: docs/FE-SEC-03-REMEDIATION-REPORT.md and nine files under docs/evidence/FE-SEC/fe-sec-03/: README.md, source-sha256-at-execution.txt, run-start-utc.txt, run-end-utc.txt, focused-tests.stdout-stderr.txt, focused-tests.exit-status.txt, changed-files.txt, analyze.stdout-stderr.txt, analyze.exit-status.txt.

These concurrent changes were not written by FDI-00 and were preserved. The source candidate adds exact origin matching/rejection before CSRF/headers and a no-redirect send path for session-managed requests. Source still retains credential generations and no financial replay loop. Targeted revalidation confirms FDI-006/007/024 remain: app/controller lifecycle and bearer-gated ApiAuthRepo.logout are unchanged. FDI-003/011 uncertainty remains because origin confinement adds no wallet operation journal or AI consent/recovery. Response fallbacks and default repository wiring are also unchanged (FDI-013/028). All other finding locations remain audit-hash-identical.

Current SHA-256: api_client.dart `B085E68D47E096BB3A3996F9CE831477765859194CD5C40296124D8D29FA4DCA`; session test `34BCB25D555FD087CF0F5C11B19BC03615B97CC6C9D8E7C8F3D08330361CAB31`. Both match the new retained execution-hash manifest. Read retained focused log ending '+40: All tests passed!' and exit=0, plus analyzer 'No issues found!' and exit=0. These are inspected external execution records, **not new runs or independent FE-SEC closure approval**. New live/browser execution is not asserted; historical FE-SEC-02 runtime evidence predates the transport change.

Branch/HEAD remain unchanged. Only FDI-00_REMEDIATION_PLAN.md, FDI-00_DECISION_REGISTER.md and FDI-00_SONNET_A_TASK_CONTRACTS.md were written by this task. Source, tests, existing reports, index, dependencies, database and services were not modified by this task. Concurrent source changes mean a blanket 'workspace source unchanged' assertion would be false. Stop here for Human Owner review.

## Tracking update (2026-12-01)

- **T01 (FDI-006, FDI-007, FDI-024): ACCEPTED** with T01.1 (R1-R5) and FDI-CLEAN-01 (runtime mocks removed; R1-M resolved by removal). Local checkpoint commit follows `b432838`; reports in `docs/FDI-02-T01*-REPORT.md` and `docs/FDI-CLEAN-01-*`.
- Next in order: T02 then T06 (FDI-BATCH-02), pending independent acceptance.

- **Batch 02 (T02 exact whole-VND input, T06 strict response validation): ACCEPTED, PASS (scoped)** (`docs/FDI-BATCH-02-INDEPENDENT-REVIEW-REPORT.md`, final section R.4). FDI-002/013/028 closed; R1-R7 closed. Limitations: exact-token handling only on opted-in financial calls; transfer recovery (T05) and reconciliation (T07) pending; Flutter Web evidence is a stub-transport compiled probe, not a live round trip. Next: T03, T04, T05 (Batch 03).

- **FRONTEND-FINAL-DELIVERY (P1-P5): OFFLINE MVP IMPLEMENTATION COMPLETE, NOT independently accepted** (`docs/FRONTEND_FINAL_IMPLEMENTATION_REPORT.md`, 32-FDI disposition matrix in its section 5). Native 660 passed with 2 documented baseline failures (identical at HEAD in a clean worktree); compiled Web 17/17; `flutter analyze` clean. **Live integration: NOT RUN. Release readiness: NOT CLAIMED.** FDI-010 is a partial MVP subset (offsets deferred). Deferred: offsets, templates, SAVE_PLAN, bank sync, standalone GroupBudget UI, historical income, image attachment storage, synced savings, Event description. Pre-checkpoint check: no unsafe unknown-write acknowledgement or category-limit retry found; no code change.
