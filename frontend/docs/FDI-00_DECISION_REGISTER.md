# FDI-00 — Human decision register

Date: 2026-12-01 (Asia/Saigon). **Recommendations only. No new business decision is approved by this package. All associated implementation contracts are DRAFT — NOT AUTHORIZED.**

## Previously recorded approved constraints

These are sourced from current documentation; they are not new approval grants.

| Decision / source | Existing boundary |
|---|---|
| P3_FINAL_IMPLEMENTATION_HANDOFF.md §1 and 06C checkpoint | UI implementation accepted/locked; preserve named page recipes, financial cards, typography, Login, 430 dp shell, dock, carousel, fixed headers and sticky tabs. Live integration/performance remain pending. |
| Main contract, Exact VND inputs and session decision | Manual amounts are plain digits with surrounding whitespace only; exact client monetary range 0..9007199254740991, positivity by endpoint. Cookie sessions remain after password change by explicit product decision; do not change this in logout remediation. |
| Main/financial contracts, GB-03/GB-04 | GroupBudget owns financial scope; Event IDs remain distinct. Standalone finance public capability OFF; only authorized isolated tests may enable it. |
| Main contract §6, financial Idempotency section | Supported proposed writes require explicit consent; no unsupported TRANSFER_WALLET execution, no auto-write bypass, stable request identity where supported. |
| Design handoff and current assignment | One bounded task followed by independent review and Human Owner approval; no automatic stage progression. |

FE-SEC candidate PASS is not final acceptance: the earlier independent review is PARTIAL; concurrent FE-SEC-03 adds a candidate R-01/R-02 correction and retained focused evidence, awaiting independent closure review. This register does not approve a checkpoint. The origin correction does not resolve cookie-only logout or application cache isolation.

## New decisions

Each recommendation is pending. “Deferral” below describes a possible safe boundary that must be approved and implemented; it does not authorize leaving a misleading affordance active.

### D01 — Historical income or budget comparison

- Findings: FDI-008,017,027; tasks T08/T09.
- Current: current budget, wallet balance or 5,000,000 VND is repeated as historical income.
- Options: (A) remove unsupported income and show authoritative expense metrics; (B) explicitly compare expenses to actual budgets for matching periods; (C) commission authoritative income history.
- Recommendation: A for release; B only where period-specific budget data is available. Never relabel today's balance as historical income.
- Rationale: immediately removes fabricated financial history using existing supported reads.
- FE implication: retain chart surfaces/toggles, change series binding/labels; show unavailable where necessary.
- BE implication: none for A/B with existing supported data; C needs a separately approved source/DTO/history contract.
- Dependencies: T06/T07, timezone/calendar semantics in T08.
- Deferral consequence: accepting the current income chart remains blocked. A smaller release can omit the unsupported series after explicit approval.

### D02 — Savings ownership and persistence

- Finding: FDI-015; T19.
- Current: manually entered target/saved values in account-keyed local preferences; storage errors swallowed.
- Options: (A) label as local/manual planning, expose storage failure; (B) remove savings from release; (C) build backend-synced savings with defined funding semantics.
- Recommendation: A.
- Rationale: preserves the useful design without claiming verified funds or cross-device persistence.
- FE implication: local/manual disclosure, account isolation, failed-storage feedback; never infer saved funds from wallets.
- BE implication: none for A/B; C requires an approved ownership/funding/persistence contract before implementation.
- Dependencies: T01,T02; coordinate Finance page edits with T08/T09.
- Deferral consequence: do not claim synced or financially backed savings. C can safely be deferred if A/B is approved and applied.

### D03 — Temporary OCR image or retained receipt attachment

- Findings: FDI-016,026,031; T19/T17.
- Current: image preview/zoom exists, expense save does not persist image bytes/reference.
- Options: (A) explicitly label temporary parsing aid; (B) omit image affordance outside OCR; (C) persist receipts.
- Recommendation: A for current release.
- Rationale: parsing endpoint is not attachment storage; no canonical upload/reference lifecycle exists here.
- FE implication: disclose lifetime before save; preserve parser review and image quality/error UX.
- BE implication: none for A/B; C needs upload/size/access/retention/deletion/reference contracts. Payment receipts are separate from expense images.
- Dependencies: D07,B04 for draft/provenance behavior; T19 can disclose without waiting for batch support.
- Deferral consequence: persistence can be deferred; silent loss after an apparent attachment save cannot be accepted.

### D04 — Unsupported event description

- Finding: FDI-029; T19.
- Current: text entered in create form is dropped by API serializer.
- Options: (A) remove the unsupported input; (B) explicitly describe it as temporary/non-persisted; (C) add backend persistence.
- Recommendation: A while maintaining the approved form composition as closely as practical.
- Rationale: success must not imply a discarded value was saved.
- FE implication: approved control-level change; no guessed DTO field.
- BE implication: none for A/B; C requires canonical create/update/read field and persistence contract.
- Dependencies: UI owner coordination for add_trip_sheet.dart.
- Deferral consequence: do not accept the current promise; backend description support can be deferred.

### D05 — Template release scope

- Finding: FDI-022; T20.
- Current: API loads and dormant editor exist without reachable runtime selection.
- Options: (A) defer feature and explicitly exclude it from release claims; (B) connect bounded selection/prefill; (C) add full management.
- Recommendation: A; if required, B before considering C.
- Rationale: historical plan treats this as future scope; no financial-safety need to expand it.
- FE implication: scope report records exclusion; any removal of eager loading requires its own authorized diff, not a silent cleanup.
- BE implication: none; existing API supports approved selection/CRUD.
- Dependencies: T01,T02,T06 if enabled; approved entry-point UI.
- Deferral consequence: safe when explicitly excluded and dormant capability is not advertised as accepted. T20 remains unauthorized and can be omitted.

### D06 — Settlement containment versus staged financial integration

- Findings: FDI-004,005,010,032; T10,T12–T14,T21.
- Current: event-list debts inferred from personal expenses; local badge pretends settlement.
- Options: (A) disable simulated action, bind authoritative read-only spending/obligations and defer payments; (B) A plus own-debt/history then payments/routing; (C) B plus offset proposals.
- Recommendation: A immediately, then authorize B/C separately only if required for release.
- Rationale: false success is release-blocking; absence of every backend capability does not force broad frontend expansion.
- FE implication: T10 always removes false completion when approved; T12 former-member own-debt/history, T13 payment/receiving routing, T14 offsets are separate review gates.
- BE implication: existing documented APIs suffice in principle; B03 supplies complete canonical DTO/recovery details and later environment evidence. No legacy /settle.
- Dependencies: T01,T02,T06,T07; B03; D10 recovery boundaries; canonical GroupBudget ownership and distinct Event IDs.
- Deferral consequence: real payments/offsets may be excluded with owner acceptance. Local financial completion and fake debts must not remain.

### D07 — Multiple parsed expense candidates

- Findings: FDI-031,026,016; T17.
- Current: only first parser result reaches form; others disappear silently.
- Options: (A) retain/display all candidates and let users select one at a time; (B) queue sequential review/save with per-row outcomes; (C) single-entry UI with explicit omitted-row warning and retained review data.
- Recommendation: A initially; B only with a separate approved scope for partial outcomes.
- Rationale: eliminates silent loss without implying atomic batch creation or idempotent expense writes.
- FE implication: deliberate candidate selection, preserved locked event/date and source provenance, no automatic posting. Success per row survives later failure.
- BE implication: existing parser arrays suffice; B04 pins provenance. No invented batch endpoint.
- Dependencies: T01,T02,T06,T07, B04; coordinate expense-entry UI.
- Deferral consequence: B can be deferred; silent discarding cannot. Owner may select C as a temporary limitation with visible disclosure.

### D08 — Category budgeting and management breadth

- Finding: FDI-021; T18.
- Current: total-only budget dialogs resubmit prior limits; event per-category methods unused; no category management UI.
- Options: (A) defer editing and disclose read/total-only scope; (B) personal and Event limit editors using existing category reads; (C) B plus category create/update/delete management.
- Recommendation: B only if budgeting configuration is in release scope, otherwise A. Defer C.
- Rationale: separate existing limit mutation integration from unrelated category-management expansion.
- FE implication: personal null/[]/replacement semantics; event per-category partial outcomes; exact amounts and real category IDs; remove deselected values.
- BE implication: none for A/B. Do not impose sum(category limits) ≤ totalLimit as an existing backend guarantee. If desired, obtain a separate product/backend invariant decision.
- Dependencies: T01,T02,T06,T07; approved controls. B's existing contract owns allowed inactive-category retention.
- Deferral consequence: disclose missing configuration; no fabricated limits or claim full category-budget management.

### D09 — External wallet synchronization

- Related baseline limitation: wallets, FDI-030 neighborhood; no separate FDI finding.
- Current: real sync endpoint reports unavailable; UI still offers linking/sync controls.
- Options: (A) disable/label unavailable; (B) hide controls; (C) commission real external integration.
- Recommendation: A within an expressly approved wallet control change.
- Rationale: prevents unsupported success promises without inventing bank connectivity.
- FE implication: honest unavailable state; preserve carousel and wallet metadata behavior.
- BE implication: none for A/B; C is outside FDI remediation and needs independent security/provider/business scope.
- Dependencies: T04 authorization must explicitly include this adjacent UI change.
- Deferral consequence: external sync feature can be deferred; simulated success must never be introduced.

### D10 — Daily-plan and AI operation recovery release boundary

- Findings: FDI-003,010,011,012; T05,T12–T14,T16.
- Current: AI forwards raw types; SAVE_PLAN canonical detail/recovery document absent; own-wallet transfer lacks retained operation.
- Options: (A) disable unsupported/insufficiently specified writes, enable only separately validated consent flows; (B) enable SAVE_PLAN after B01 canonical specification and approved dialog/recovery design; (C) broaden auto-write.
- Recommendation: A now; B only after specification and independent acceptance. Do not approve C as a remediation workaround.
- Rationale: exactly-once behavior is endpoint-specific. CREATE_TRANSACTION/CREATE_EVENT_BUDGET have no generic idempotency guarantee; timeout is uncertain, not failed.
- FE implication: actor-keyed journal before supported transfers, frozen request on uncertainty; SAVE_PLAN CREATE/APPEND/REPLACE/version consent only under canonical spec; preserve SUCCEEDED journals as required. Block new submission until reconciliation for non-idempotent AI writes.
- BE implication: B01/B02/B03 contract delivery, not automatic endpoint modifications; confirm agent-auto-write=false for the confirmation UX deployment.
- Dependencies: T01,T02,T06,T07 and correct endpoint-specific recovery semantics.
- Deferral consequence: SAVE_PLAN and optional financial workflows can stay disabled. Unsupported AI actions and new-key retries cannot be accepted.

## Decision routing and safely deferred work

| Decision | Blocks | Can be deferred after safe approved boundary? |
|---|---|---|
| D01 | T08 chart semantics | New income API yes; false history no |
| D02 | T19 savings branch | Synced savings yes |
| D03 | T19 receipt branch | Persisted image storage yes |
| D04 | T19 description branch | Backend metadata expansion yes |
| D05 | T20 | Entire template feature yes |
| D06 | T12–T14; real-settlement destinations in T21 | Payment/offset feature yes; false settlement removal no |
| D07 | T17 candidate UX | Batch save yes; silent omission no |
| D08 | T18 | Editors/management yes with explicit release limitation |
| D09 | Optional adjacent sync control change in T04 | External integration yes |
| D10 | T16 SAVE_PLAN/enabling writes; recovery design T05/T13/T14 | Unsupported writes stay disabled; safety/recovery cannot be waived for enabled mutations |

Human Owner records selected option, date, release scope and authorized task ID before implementation. Sonnet B owns canonical backend clarification; Sonnet A must stop on missing DTO/enum/rule rather than infer it. No decisions were requested through a separate workflow or approved during FDI-00; this is the reviewable decision package.

