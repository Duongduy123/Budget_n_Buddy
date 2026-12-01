# FDI-00 — Sonnet A task contracts

Date: 2026-12-01 (Asia/Saigon). **Every contract below is DRAFT — NOT AUTHORIZED.** This is a planning handover, not an execution instruction.


> **Update 2026-12-01 (T01 authorization):** these files now live in `docs/` (links corrected from the former repository-root paths). FE-SEC is independently accepted and committed at `b432838a3bd0878292305add572b078bf8c8b2f3`, so the FE-SEC-03 "closure pending" wording below is historical. T01 was authorized with decisions D1-D4 recorded in `FDI-02-T01-IMPLEMENTATION-REPORT.md`; the T01 text itself is left as originally drafted.

## Dispatch and review rules

Human Owner must approve one named task, its current exact file allowlist and any required decisions before Sonnet A starts. Freeze fresh HEAD/dirty diff and coordinate concurrent file ownership at that point; preserve all pre-existing work. Expected file scopes below are bounded modules, not permission to edit every file in a feature. Add only focused test files for changed behavior. A missing canonical field/enum/endpoint, changed shared source or unmet dependency is a stop-and-report condition. No backend work is assigned to Sonnet A.

Each task is independently reviewable but requires its listed dependencies. References M and F mean [main contract](backend-reference/FRONTEND-BACKEND-CONTRACT.md) and [financial contract](backend-reference/FRONTEND-FINANCIAL-ACTION-CONTRACT.md); audit finding headings are exact references in [audit](FRONTEND_DATA_INTEGRITY_AUDIT.md). Decision IDs refer to [decision register](FDI-00_DECISION_REGISTER.md). Backend clarification IDs refer to remediation plan §5. Do not treat reference-implementation “current UI” text as this checkout's source.

Recommended first Sonnet A task: **T01 — Account-scoped state, Buddy persistence and cookie/bearer logout**, after owner approval and explicit FE-SEC file coordination. Concurrent FE-SEC-03 has added candidate origin/redirect confinement; its independent closure review remains a separately owned prerequisite. R-01 references below mean that closure/coordination gate, not an instruction to duplicate its fix. No transport acceptance or checkpoint is inferred. Full execution order/effort is in remediation plan §4.

## Finding-to-task mapping

| Finding | Primary task(s) | Notes |
|---|---|---|
| FDI-001 | T03 | Real identity |
| FDI-002 | T02 | T05 consumes validator |
| FDI-003 | T05 | Own-wallet recovery only |
| FDI-004 | T10 | Authoritative read binding |
| FDI-005 | T10 | Remove local success before optional payments |
| FDI-006 | T01 | Buddy actor lifecycle |
| FDI-007 | T01 | Shared cache lifecycle |
| FDI-008 | T08 | D01 |
| FDI-009 | T11 | Explicit allocations |
| FDI-010 | T12,T13,T14 | D06 staged scope; read/payment/offset reviews |
| FDI-011 | T16 | Containment first; SAVE_PLAN gated |
| FDI-012 | T16 | Reuse T07 refresh rules |
| FDI-013 | T06 | Required response fields |
| FDI-014 | T07 | Refunded wallet refresh |
| FDI-015 | T19 | D02 local branch only |
| FDI-016 | T19 | D03 temporary branch only |
| FDI-017 | T08 | Half-open dates |
| FDI-018 | T09 | T10 authoritative event source |
| FDI-019 | T21 | History refresh |
| FDI-020 | T15 | Shorthand distinct from manual |
| FDI-021 | T18 | D08 |
| FDI-022 | T20 | D05 optional |
| FDI-023 | T15 | Unknown rating |
| FDI-024 | T01 | Cookie and bearer logout |
| FDI-025 | T07 | Write/read outcome split |
| FDI-026 | T17 | B04 |
| FDI-027 | T08 | Matching scope |
| FDI-028 | T02,T06 | Input then response coverage |
| FDI-029 | T19 | D04 unsupported-field branch |
| FDI-030 | T04 | Metadata payload |
| FDI-031 | T17 | D07 |
| FDI-032 | T21 | Authorized target |

T22 reviews all 32 dispositions for the approved release. Optional omitted features require explicit owner-approved exclusions and safe UI behavior; omission is not automatic finding closure.

## T01 — Account-scoped state, Buddy persistence and cookie/bearer logout

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-02. Relative effort: Large.

### TASK

T01: Account-scoped state, Buddy persistence and cookie/bearer logout. Findings: FDI-006, FDI-007, FDI-024.

### GOAL

Switching or ending an account session immediately removes its visible state and prevents its pending work from reaching another account.

### WHY

HTTP credential generations do not reset app-lifetime providers or bind asynchronous disk saves to their original owner. Logout currently skips the server when only a cookie exists.

### REFERENCES

Audit §C FDI-006/007/024; main contract §2, §8, GB-05S.1; FE-SEC-INDEPENDENT-REVIEW-REPORT.md verdict/R-01 and state-transition table; P3_FINAL_IMPLEMENTATION_HANDOFF.md §1.

### SCOPE

lib/app.dart auth listener; lib/data/repos/api_auth_repo.dart logout; lib/features/auth/presentation/controllers/auth_controller.dart; existing Buddy, wallet, dashboard, budget, transaction, template controllers; trip/event-workspace/category/notification controller lifecycle integration only where session clear requires it. Add reset/switch and captured actor/session/revision guards to existing controllers. Capture Buddy owner/key before awaits; isolate pending actions/journals by actor; remove fallback user 1. Attempt remote logout while applicable credentials remain usable, then complete local cleanup even on failure; expose remote uncertainty.

### NON-GOALS

No auth redesign, password-session policy change, new state framework, token storage migration, push ownership bypass or general ApiClient refactor. R-01 correction belongs to its separately authorized FE-SEC owner.

### DEPENDENCIES

Human Owner authorization and exact fresh file allowlist; coordinate FE-SEC R-01 closure/review before transport acceptance or live financial testing. Pure controller work may be reviewed before R-01 closes.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

A→logout→B shows no A data while B loads/fails. Deferred A GET/chat/disk completion cannot update B memory, send A history as B, or write A messages under B's key. Latest same-session load wins and older pre-mutation reads cannot overwrite new state. Null actor cannot load/save under user 1/0. Cookie-only and bearer logout attempt the existing endpoint once while credentials remain; local clear completes on timeout, with remote revocation unverified rather than claimed.

### FOCUSED TEST PLAN

Unit: captured actor/cache-key/null-actor cases. API: cookie-only and bearer logout request-count/CSRF/timeout fixtures, preserved existing unauthorized/session assertions. Controller: held A futures completed after B login; B load failure; same-session out-of-order GET and write races for every affected provider. Widget: B tabs/chat contain none of A's records during loading/error. Isolated integration: later authorized cookie-only restore→logout→reload /auth/me plus bearer invalidation; no live test in this task without explicit environment grant.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve Login, shell registry, accepted header/dock routes and all page recipes. Only lifecycle/loading/error messages may change under the authorized task.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T02 — Exact whole-VND validation at client input boundaries

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-01. Relative effort: Medium.

### TASK

T02: Exact whole-VND validation at client input boundaries. Findings: FDI-002, FDI-028.

### GOAL

User-entered amounts reach requests unchanged as exact approved whole-VND values, or submission is rejected.

### WHY

Character stripping rewrites invalid transfer input; positivity alone does not protect Flutter Web integer precision.

### REFERENCES

Audit §C FDI-002/028; main contract Exact VND inputs and session decision; financial contract Nguyên tắc chung and Transfer capabilities and exact amounts.

### SCOPE

A small helper within lib/core/utils/ (proposed vnd_amount.dart), wallet forms, record_expense_page.dart, existing budget input/controller paths and financial repository submission boundaries; focused tests. Validate digit text before numeric conversion, then safe bound; wire common validation without changing entity architecture. T06 applies the same rules to responses; T15 handles conversational shorthand separately.

### NON-GOALS

No decimal-money library, currency conversion, blanket ID/chart-axis conversion changes, new parser framework, redesign or shorthand in manual fields.

### DEPENDENCIES

Accepted T01 before financial feature acceptance; owner authorization; endpoint-specific positive/zero/null rules from existing contracts.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Whitespace-wrapped plain digits are allowed within range. Manual -1,+1,1.5,1e3,40k,1,000,1.000,empty and arbitrary characters cannot become another amount/default. Test 9007199254740991 accepted where endpoint permits, next two integer strings rejected before rounding. Zero accepted only for documented zero-permitted fields such as a split/opening balance, not positive transfers/expense/limits. No double conversion or .toInt truncation used to establish monetary validity.

### FOCUSED TEST PLAN

Unit: exact input matrix including leading zeros, safe maximum, maximum+1/+2, endpoint zero/null cases. API: capture actual JSON integer amount and unchanged source/destination IDs; invalid inputs send zero requests. Controller: invalid amounts never mutate state. Widget: wallet/expense/budget form errors retain text and prevent submit. Integration: no backend run necessary for parser proof; later T22 authorized web/API boundary evidence required.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Keep wallet carousel, finance materials, form composition and typography; localized validation only.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T03 — Real event member identity and canonical membership

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-01. Relative effort: Medium.

### TASK

T03: Real event member identity and canonical membership. Findings: FDI-001.

### GOAL

Add the intended existing account through the documented email or real-ID contract, and display canonical membership.

### WHY

Clock-generated IDs can target a different account while local display text hides the mismatch.

### REFERENCES

Audit §C FDI-001; financial contract Ngân sách, category limits, thành viên và vòng đời; main contract §4 and Membership ownership JSON.

### SCOPE

lib/features/trips/presentation/widgets/add_trip_member_dialog.dart; trip_detail_page.dart add-member callback; trip_controller.dart; lib/domain/repos/trip_repo.dart and lib/data/repos/api_trip_repo.dart only as needed to carry documented email/ID and reload canonical members. Use entered exact email or an actual selected API account ID; never manufacture an identity.

### NON-GOALS

No user directory/search feature, endpoint invention, ownership-rule change, fake display-name confirmation or retryable creation framework.

### DEPENDENCIES

T01 accepted; fresh UI coordination for dialog/detail; current add-member email/ID contract. Exact response fields remain as supplied; do not apply GroupBudget-specific error codes blindly to legacy aliases.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Email-only add sends entered email without a generated userId. If both fields exist they must identify the same account. Invalid/not-found/closed/mismatched account errors do not append a local member. Success triggers canonical member reload and preserves role/owner agreement. Lost response is uncertain: no blind repeat POST. Entered name cannot stand in for confirmed account identity.

### FOCUSED TEST PLAN

Unit: input resolution and payload omission rules. API: exact email/real-ID body, mismatch/error/timeout. Controller: canonical reload replaces optimistic local display; failed reload preserves confirmed mutation separately. Widget: no simulated-ID behavior; validation/error and intended-account confirmation. Integration: authorized disposable known-account membership verification and wrong-account negative case only in a later assigned environment.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve Golden Journey member list, owner badge, management menu and dialog material; adjust identity fields/messages only.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T04 — Metadata-only wallet updates

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-01. Relative effort: Medium.

### TASK

T04: Metadata-only wallet updates. Findings: FDI-030; FDI-028 input integration only.

### GOAL

Renaming or choosing a default wallet updates metadata without attempting to alter backend-owned balances.

### WHY

A create serializer includes balance in every PUT; the edit form exposes an unsupported balance edit.

### REFERENCES

Audit §C FDI-030/028; financial contract lifecycle paragraph PUT wallet metadata; main contract §5. Adjacent sync limitation uses decision D09.

### SCOPE

lib/data/repos/api_wallet_repo.dart update/create serialization, lib/domain/entities/wallet.dart only if needed, wallet_controller.dart, wallets_page.dart create/edit/default controls. Separate endpoint payload construction: opening balance only on creation; metadata PUT omits balance. D09 unavailable-sync control change only if expressly included in authorization.

### NON-GOALS

No balance adjustment endpoint, external bank integration, ownership changes, carousel rewrite or generic entity serializer migration.

### DEPENDENCIES

T01,T02,T06; explicit scope for optional D09 control disclosure; FE UI owner coordination.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Metadata/default PUT contains no balance key, including null or zero. Create opening balance follows its documented rules. Existing wallet balance is read-only in edit. Failure does not fabricate success; successful response/reload is canonical. Unsupported sync never claims success if D09 branch is authorized.

### FOCUSED TEST PLAN

Unit: create versus update serialization. API: exact key sets for rename/default/create and backend 400/403/409. Controller: canonical returned metadata, unchanged local balance until authoritative response. Widget: balance editing absent/readonly on update but available on create, default-wallet selection preserved. Integration: isolated metadata PUT and GET can be covered in T22; no live transfer required for this slice.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve Aurora Aqua cards, wallet carousel geometry/gestures and accepted dialog style.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T05 — Own-wallet transfer operation identity and uncertain-result recovery

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-01. Relative effort: Medium.

### TASK

T05: Own-wallet transfer operation identity and uncertain-result recovery. Findings: FDI-003; FDI-002/028 consumption.

### GOAL

One confirmed own-wallet transfer retains one actor-owned key and immutable payload through timeouts, restart and explicit retry.

### WHY

Without retained operation identity, a lost response can produce duplicate financial movement.

### REFERENCES

Audit §C FDI-003; main contract §5 own-wallet transfer; financial contract Idempotency: phạm vi hiện có, journal paragraphs, Transfer capabilities; B02 clarification.

### SCOPE

Wallets transfer dialog, wallet_controller.dart, lib/domain/repos/wallet_repo.dart and lib/data/repos/api_wallet_repo.dart; small actor-keyed local operation record within current architecture and focused tests. Persist type/URL/key/body/source/destination labels/time before send. Reconcile per endpoint; response is WalletDto list. Keep each tab's operation separate.

### NON-GOALS

No /wallet-transfers receipt lookup for /wallets/transfer; no global automatic replay, server idempotency change, external transfer, member payment or shared recovery platform.

### DEPENDENCIES

T01,T02,T06; B02 supplies any missing replay retention/recovery semantics before enabling restart recovery; D10 recovery boundary approval. Stop at missing guarantees rather than infer an endpoint.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Same request retries with identical idempotencyKey/fromWalletId/toWalletId/amount; no new key on timeout, 401,403 or lookup absence. Failed journal persistence prevents send. Pending request inputs cannot change; new operations get new keys only after user review. Confirmed result and refresh failure are distinct. A's pending operation is never replayed/displayed as B. Multi-tab records cannot delete one another. No claim of permanent exactly-once beyond documented replay guarantees.

### FOCUSED TEST PLAN

Unit: operation identity/fingerprint and local record transitions. API: held/lost-response then identical retry, conflict with changed body, WalletDto-list shape and exact counts. Controller: restart with pending operation, account switch, storage failure, overlapping submissions and competing-tab records. Widget: honest uncertain state, frozen confirmation, explicit recovery and read-refresh retry. Integration: later isolated drop-response test must show exactly one balance movement; retain backend before/after and request evidence.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve transfer source/destination controls, carousel and financial card materials; authorized recovery controls only.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T06 — Strict authoritative response validation

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-03 moved early. Relative effort: Medium.

### TASK

T06: Strict authoritative response validation. Findings: FDI-013; FDI-028 response enforcement.

### GOAL

Malformed successful API responses become explicit data errors instead of invented money, identity, date or empty success.

### WHY

Fallback zero/user 1/category 1/today and numeric truncation disguise schema defects as business records.

### REFERENCES

Audit §C FDI-013/028; main contract §§1,5,8 and Exact VND inputs and session decision.

### SCOPE

Affected lib/data/repos/api_transaction_repo.dart, api_wallet_repo.dart, api_budget_repo.dart, api_template_repo.dart, api_auth_repo.dart, api_trip_repo.dart; corresponding transaction/wallet/budget/template/trip entities only at documented response boundaries. Use current errors and small validation helpers. Preserve legitimate optional/null fields; do not silently skip malformed financial rows.

### NON-GOALS

No generated client/schema framework, blanket response normalization, guessed required fields, mock-data changes, UI redesign or broad unrelated adapter rewrite.

### DEPENDENCIES

T01,T02; pin ambiguous DTO required/optional fields with Sonnet B before enforcing those fields. Known contract requirements need no backend modification.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Missing required money/identity/date, fractional or unsafe money/IDs, invalid date and non-list 2xx fail visibly. Integer IDs remain actual API IDs. Valid zero/nullable limit/optional description fields retain meaning. A malformed profile 2xx cannot return submitted User as confirmed. A committed write with malformed response is not automatically replayed; classify result/reconcile rather than invent success or definite failure.

### FOCUSED TEST PLAN

Unit: per-DTO valid/optional/null and malformed field matrices; max-safe monetary cases before conversion. API: malformed list/summary/profile/write bodies including non-JSON and valid 204 only where contracted. Controller: data error does not replace prior account's state with fabricated records or count as successful mutation. Widget: use existing error branch; full cross-screen state work belongs T09. Integration: none required to reject fixtures; later isolated contract round trips in T22.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

No changes to render primitives or approved layouts; data errors use existing presentation mechanisms until T09.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T07 — Confirmed mutation results and bounded financial refresh

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-03. Relative effort: Medium.

### TASK

T07: Confirmed mutation results and bounded financial refresh. Findings: FDI-014, FDI-025; shared prerequisite for FDI-012.

### GOAL

Keep successful writes confirmed while refreshing affected current-account data; failed reads offer read-only retry.

### WHY

Budget refresh failures are reported as save failures, and deleting an expense leaves refunded wallets stale.

### REFERENCES

Audit §C FDI-014/025/012; main contract §8 refresh table; financial contract expense cancellation and confirmed-write/failed-refresh rules.

### SCOPE

BudgetController.saveBudget and its budgets/Finance dialog callers; TransactionController deletion and transactions_page.dart callback; existing wallet/dashboard/budget/event-workspace refresh call sites as affected. Use a small result distinction/invalidation in existing controllers, not a new event bus. Document refresh targets for T16 reuse.

### NON-GOALS

No backend refunds performed locally, generic retry engine, blanket reload every provider, transaction batching, notification pipeline rewrite or new state framework.

### DEPENDENCIES

T01,T06; consume exact-money rules T02.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Budget POST/PUT success followed by GET failure remains saved with read-only retry and visible stale/error state. Expense DELETE success reloads actor-visible wallets and affected dashboard/budget/event/debt views where present. Pre-write GET cannot overwrite new state. Repeated DELETE 404 does not fabricate a second refund. Failure/uncertainty before confirmed write remains distinct from refresh failure.

### FOCUSED TEST PLAN

Unit: result/freshness distinctions. API: 2xx write→failed GET sequence and delete/refund refresh request set. Controller: authoritative saved object retained, stale GET discarded, retry triggers no write. Widget: saved-but-refresh-unavailable visible; form context kept on actual failure. Integration: isolated wallet-funded deletion/refund verification later in T22, no real user records.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve dialogs, Activity filters/sticky strip and Finance layout; only status/validation behavior changes.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T08 — Truthful charts and matching financial periods

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-03. Relative effort: Medium.

### TASK

T08: Truthful charts and matching financial periods. Findings: FDI-008, FDI-017, FDI-027.

### GOAL

Charts show approved authoritative metrics and Activity budget utilization compares matching calendar and financial scope.

### WHY

Synthetic income and midnight-inclusive buckets misrepresent finances; filtered all-time totals are compared to one month.

### REFERENCES

Audit §C FDI-008/017/027; main contract §§3,5; D01; P3_FINAL_IMPLEMENTATION_HANDOFF.md §1 and PERFORMANCE_FIRST_VISUAL_RENDERING.md rendering/verification sections.

### SCOPE

lib/domain/usecases/dashboard_usecases.dart; dashboard_page.dart; personal_finance_page.dart; transactions_page.dart summary; finance_chart_panel.dart and existing analytics repo/usecase binding only if selected by D01. Use half-open calendar intervals clipped at next month; define contract-compatible LocalDateTime interpretation before conversion.

### NON-GOALS

No invented inflow API, history from today's balance/limit, payment-as-expense, timezone normalization without contract, chart renderer replacement or design/performance refactor.

### DEPENDENCIES

T01,T06,T07; D01 approval. Escalate genuinely unspecified timezone semantics to contract owner before changing interpretation.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

No budget/no inflow yields no invented 5,000,000 or balance-based income. Budget comparison uses real matching periods and correct labels if chosen. Days 7/14/21/28/month-end noon and next-month midnight land in exactly one bucket; weekly sum equals monthly same-scope total. All-time/search/category filtered subtotal never claims official monthly utilization.

### FOCUSED TEST PLAN

Unit: boundary timestamps, leap/short/five-bucket months, month transition and scope equivalence. API: analytics/budget queries use documented actor/month/months fields; no income field invention. Controller: period/filter changes do not reuse incompatible totals. Widget: truthful labels/empty/error and filter-independent official progress; preserve toggles. Integration: no mutation needed; isolated analytics round trip only if selected in later T22.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Keep chart cards/materials, circular markers, Month/Week controls, persistent headers and page recipes; approved series/label changes only.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T09 — Financial loading, error, empty and stale states

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-03. Relative effort: Medium.

### TASK

T09: Financial loading, error, empty and stale states. Findings: FDI-018; presentation support for FDI-013.

### GOAL

Unavailable financial data cannot appear as confirmed zero, empty history or a complete partial ledger.

### WHY

Several pages render null/retained state without checking provider loading/errors.

### REFERENCES

Audit §C FDI-018/013; main contract §§5,8; P3_FINAL_06C_REPORT.md layout/fallback/sticky tabs.

### SCOPE

transactions_page.dart, personal_finance_page.dart, notifications_sheet.dart, trips_page.dart and trip_detail_page.dart financial header; existing provider status fields and small shared error widgets if needed. Distinguish first-load/loading, confirmed empty, failure and same-account stale refresh.

### NON-GOALS

No fabricated fallback lists, silent malformed-row filtering, global component redesign, replacement of the accepted persistent-page layout or changing genuine zero values.

### DEPENDENCIES

T01,T06,T07; event header branch depends T10 authoritative data. Review unaffected Home hero error handling rather than rewrite it.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Initial GET failure shows retry/error without authoritative zero/empty claim. Refresh failure either withholds amounts or labels same-account data stale. Unknown event-wide ledger never substitutes actor-only expenses as complete. Retry issues reads only. Auth switch clears stale financial views immediately.

### FOCUSED TEST PLAN

Unit: only newly introduced state transitions if needed. API: reuse T06 fixture evidence; no duplicate adapter tests. Controller: failure versus confirmed empty and refresh-stale state. Widget: loading/error/empty/stale per affected screen, retry action, retained navigation/scroll and text enlargement. Integration: not necessary for deterministic presentation fixtures; no service launch.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve card dimensions where possible, typography, dark-mode contrasts, headers/tabs and dock; state controls within authorized task only.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T10 — Authoritative event spending/debt reads and removal of simulated settlement

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-04 early containment. Relative effort: Medium.

### TASK

T10: Authoritative event spending/debt reads and removal of simulated settlement. Findings: FDI-004, FDI-005.

### GOAL

Event cards use authorized event/group data and no client toggle claims an obligation was settled.

### WHY

Personal expenses/current member counts do not determine group spending or remaining obligations.

### REFERENCES

Audit §C FDI-004/005; main contract §4, GB-03 canonical financial scope and clarification; financial contract own-debt section; P3_FINAL_IMPLEMENTATION_HANDOFF.md locked money semantics.

### SCOPE

trips_page.dart financial cards/settlement rows, TripController/EventWorkspaceController and existing trip repository read interface/adapter, trip_detail_page.dart only for read-source alignment. Bind total spending and outstanding values distinctly; authorized group summary uses confirmed groupBudgetId association, Event aliases real eventId. Remove local settled Set success; disable unavailable financial action pending D06.

### NON-GOALS

No /settle revival, debt from fairShare/netBalance, one personal ledger treated as group-wide, payment/offset implementation, standalone public finance activation or broad-read access for former members.

### DEPENDENCIES

T01,T06,T07; D06 needed only for enabling real settlement, not for removing simulated success. Confirm DTO mapping if an authoritative field is absent.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Another member's expense appears in authorized event total; manual split/payment/offset affect obligations correctly without changing spending. Unknown/error values remain unknown. No tap can display completion without backend confirmation. Former member is directed to own-debt recovery when available or access-limited state, never cached broad ledger. Tracking-only null limit remains null.

### FOCUSED TEST PLAN

Unit: spending/share/debt binding with distinct values, null limit. API: correct event/group namespace and authorized read paths; 403/404/phase-disabled. Controller: independent sources and stale-load fencing. Widget: no simulated completion, honest unavailable action and no personal-ledger fallback; preserve event card interaction. Integration: later isolated other-member expense/manual split/payment/offset comparison if those features are in approved release scope.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve Golden Horizon list cards, Golden Journey detail header/tabs, owner badge, covers and fixed Add Expense action.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T11 — Explicit event expense participant and allocation consent

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-04. Relative effort: Medium.

### TASK

T11: Explicit event expense participant and allocation consent. Findings: FDI-009.

### GOAL

An event expense creates only the reviewed participant obligations with exact equal/manual allocation inputs.

### WHY

Omitted participant fields silently charge all active members using defaults.

### REFERENCES

Audit §C FDI-009; financial contract Chi tiêu: lựa chọn nhiều thành viên và hủy; main contract GB-02.1 response/mutation distinction; UI handoff Unified expense entry.

### SCOPE

record_expense_page.dart, transaction entity/draft, TransactionController.addTransaction, transaction repo interface/API adapter; authorized member reads via existing trip repo. Carry participantUserIds, splitMode and splitAmounts in the documented request structure; preserve locked event context. Responses do not include these mutation-only fields: do not require them in TransactionDto reads.

### NON-GOALS

No independent debt-creation requests, automatic all-member consent, same-name identity matching, attaching to a rejected scope as personal, broader transaction edit/attach feature or backend split algorithm rewrite.

### DEPENDENCIES

T01,T02,T06,T07,T10; approved participant control design within existing form. Use only active authorized member IDs.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Subset is explicit, nonempty, unique and currently valid. EQUAL sends no manual amounts; MANUAL includes exactly selected participants, nonnegative exact shares summing to exact expense amount. Deselection removes hidden amounts. Membership change/409 requires refreshed review; no silent resplit. Save sends one atomic transaction with real event scope and allocation; locked event and chosen date cannot be overridden by AI draft.

### FOCUSED TEST PLAN

Unit: split sums, duplicate/empty/deselected/zero-share/safe-bound cases. API: exact one-request payload for subset EQUAL/MANUAL, no stray fields/IDs. Controller: stale member list blocks submit until review; no duplicate create after timeout. Widget: explicit participant/mode confirmation, retained locked context and selected date, error preservation. Integration: isolated 2-of-3 allocation and manual remainder/permission rejection in later authorized run.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Keep unified four-option entry, disabled locked event controls, form surfaces and fixed event CTA; add consent controls only as approved.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T12 — Own-debt, payment receipt and former-member history reads

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-04. Relative effort: Medium.

### TASK

T12: Own-debt, payment receipt and former-member history reads. Findings: FDI-010 read/recovery access slice.

### GOAL

An approved read-only debt/history destination remains usable for the actor after leaving an event.

### WHY

Active event navigation alone cannot recover former-member obligations or receipts.

### REFERENCES

Audit §C FDI-010; financial contract Công nợ cá nhân, kể cả đã rời nhóm; main contract §4, §7 and GB-03; B03.

### SCOPE

Bounded debt/history models, domain repository and API adapter under existing domain/data conventions; a read-only destination in trips/financial presentation and lib/app.dart routes. Use /debts/mine, /wallet-transfers and /debts/{id}/payments; canonical group-scoped reads only with authorized association. Plan exact new filenames in authorization; no changes outside these modules.

### NON-GOALS

No payment or offset submit, group metadata exposure after leave/archive, treating latest 100 receipts as complete wealth/history, new backend endpoint or mandatory standalone groups UI.

### DEPENDENCIES

D06 approves this feature; T01,T06,T07,T09,T10; B03 complete required response/receipt examples. Owner approves route/entry control before implementation.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Actor can see own payable/receivable and permitted historical receipts independently of active events. Debt/group/event IDs remain distinct. Archived/forbidden broad views do not leak cache; unavailable history is explicit. Receipt display is read-only; response absence is not proof an uncertain operation failed. Latest-100 limit disclosed when applicable.

### FOCUSED TEST PLAN

Unit: own-party filters/status mapping and required receipt fields. API: documented mine/history endpoints and 403/404/empty limits. Controller: account switch while history loads; no broad cache reuse. Widget: former-member access, read-only receipt and honest history/error states. Integration: later isolated leave/archive→own history access with unrelated-actor denial.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Use existing material/typography/navigation conventions; approved new read-only entry only, no event redesign.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T13 — Member transfers, debt payments and receiving-wallet consent

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-04. Relative effort: Large.

### TASK

T13: Member transfers, debt payments and receiving-wallet consent. Findings: FDI-010 payment/routing slice.

### GOAL

Execute an explicitly reviewed member transfer or debt payment with canonical destination/version/key, then display authoritative receipt.

### WHY

Own-wallet transfer cannot settle debt; recipient routing and debt versions protect financial consent.

### REFERENCES

Financial contract Chuyển cho người khác và trả nợ, Chọn ví nhận cho khoản nợ, Idempotency; main contract GB-03; audit FDI-010; B03 and D10.

### SCOPE

Extend T12 bounded payment repository/models/destination to recipient lookup, debt receiving-wallet read/update, POST /wallet-transfers and /debts/{id}/payments, receipt lookup by request key; actor-keyed immutable per-operation journals before send. Source wallets are actor-owned; recipient destination from backend. Creditors alone can change debt receiving wallet using expectedVersion.

### NON-GOALS

No recipient balance read without authorization, direct transfer treated as debt settlement, own-wallet receipt lookup reuse, automatic destination substitution, generic payment framework, foreign-wallet selector or owner override.

### DEPENDENCIES

D06 payment scope and D10 recovery approval; T01,T02,T04,T06,T07,T09,T12; B03 canonical DTO/recovery/retention; fresh isolated environment authorization separate from source work.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Confirm actual source/destination/user/amount/version from frozen payload. Direct transfer omits debt-only expectedDebtVersion. Debt payment follows max three successful payments, third clears remaining debt. Routing X→Y→X invalidates stale consent. 409 refetches and asks review; uncertain retry keeps identical key/body. Lookup 404 does not prove failure. Journal persistence failure blocks send; account switch cannot replay. Success survives refresh failure, receipt immutable; only authorized wallet data refreshed.

### FOCUSED TEST PLAN

Unit: request fingerprint/versions/payment bounds and journal records. API: URL-encoded recipient, routing GET/PUT, payment key/body, receipt lookup and 409/timeout/success:false if contracted. Controller: restart, two pending operations, destination changes, receipt found/not-found and failed refresh. Widget: stable confirmation separate from status, no false success or editable pending request. Integration: isolated dropped-response exactly-one debit/credit/debt update, third-payment and unrelated-actor negative checks with raw evidence.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Approved payment/confirmation controls use current materials; preserve surrounding wallet and event navigation and typography.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T14 — Offset preview, proposal consent and recovery

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-04. Relative effort: Large.

### TASK

T14: Offset preview, proposal consent and recovery. Findings: FDI-010 offset slice.

### GOAL

Create and resolve only the backend-previewed debt offset plan under the correct actor and canonical group scope.

### WHY

Offsets require versioned multi-debt consent and do not move wallet money.

### REFERENCES

Financial contract Bù trừ và đồng thuận nhiều khoản nợ and Idempotency; main contract GB-03/GB-03.1; B03; audit FDI-010.

### SCOPE

Extend T12 debt models/repository/presentation with canonical group preview/list/create routes and global proposal accept/reject/cancel. Store exact expectedPlan with stable operation key before submit; former-member own-party recovery from known authorized scope. Use Event alias only where explicitly contracted; never convert ID numerically.

### NON-GOALS

No auto-allocation/reordering of expectedPlan, owner override, wallet movement, spending decrease, global mine-proposals endpoint invention, group public activation or all-or-nothing claim for unrelated proposals.

### DEPENDENCIES

D06 offset scope,D10; T01,T02,T06,T07,T09,T12; B03 complete preview/proposal/terminal schemas and former-member access. T13 need not run first if independently approved; shared files must be coordinated.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Preview shows both directions and every allocation/version. Submit preserves full expectedPlan/key. 409/STALE needs new preview and consent; cannot silently replace plan. Only counterparty accept/reject and proposer cancel; repeat same terminal action follows contract. Offset changes debts/proposals, not wallet balances or expense totals/payment count. Former member sees only permitted own-party data.

### FOCUSED TEST PLAN

Unit: immutable preview snapshot and role/action availability. API: exact preview/create/resolve routes, payload and stable-key retry; stale/conflict/denied. Controller: pending/restart/account-switch and read refresh after terminal state. Widget: detailed allocations/consent versus separate status and stale prompt. Integration: isolated reciprocal debts/offset, stale version, unauthorized actor, unchanged wallets and no duplicate resolution effects.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve event financial cards; new scoped preview/proposal controls require approved placement/materials.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T15 — Honest Buddy budgets, group size and recommendation ratings

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-05. Relative effort: Small.

### TASK

T15: Honest Buddy budgets, group size and recommendation ratings. Findings: FDI-020, FDI-023.

### GOAL

Recommendations use the user's validated planning inputs and never invent a missing rating.

### WHY

Lossy shorthand parsing/default literals change budgets, while absent ratings become 4.5.

### REFERENCES

Audit §C FDI-020/023; main contract §6 and Exact VND inputs and session decision.

### SCOPE

buddy_controller.dart planning-input parsing, buddy_chat_page.dart planner fields, buddy_chat_message.dart BuddyPlaceCardData, buddy_place_card.dart. Use deterministic supported conversational shorthand distinct from strict manual amount fields; make absent rating nullable/unavailable.

### NON-GOALS

No AI provider change, new financial write, inferred real rating/provenance, hidden fallback budget/group size or expanding accepted shorthand without tests.

### DEPENDENCIES

T01,T02; owner authorization. Visible editable defaults are allowed only if user-reviewed, never substituted on parse failure.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

'2 triệu' means 2000000 where supported; '40.5k' means 40500 integral VND; ambiguous/invalid/out-of-range input prompts clarification and does not advance/send. Group size must be a valid positive count under documented constraints, never fallback 4. Missing rating displays none/unavailable, supplied valid rating preserved. Cost estimates stay labeled estimates.

### FOCUSED TEST PLAN

Unit: supported units, ambiguous text, invalid/unsafe/non-integral results and rating absent/present. API: captured dailyBudget/budget/groupSize match reviewed values; invalid sends no request. Controller: failed parse holds conversation step and input. Widget: clarification, group-size errors, rating unavailable and estimate labels. Integration: unnecessary for deterministic parsing/display.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve Buddy card/chip composition, fonts and estimate styling; only honest labels/validation change.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T16 — Supported AI action consent, uncertain outcomes and financial reconciliation

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-05 early containment plus gated enablement. Relative effort: Large.

### TASK

T16: Supported AI action consent, uncertain outcomes and financial reconciliation. Findings: FDI-011, FDI-012.

### GOAL

Only contract-supported, fully reviewed AI actions can execute; confirmed writes reconcile real resources, uncertainty never becomes a new automatic write.

### WHY

Raw action maps use one expense button without type-specific checks or plan consent; success updates chat only.

### REFERENCES

Audit §C FDI-011/012; main contract §6, §8, Parser and plan recovery revision, Exact VND inputs and session decision; financial Idempotency; D10/B01.

### SCOPE

Buddy action model/controller/card and api_buddy_repo.dart; narrow existing-controller refresh wiring in app.dart. First independently reviewable containment: disable unknown/unsupported/incompletely specified types and distinguish error/uncertain/success. Enable only canonical CREATE_TRANSACTION/CREATE_EVENT_BUDGET validated DTOs when complete. SAVE_PLAN remains disabled until B01 and separate approved plan consent/recovery sub-scope.

### NON-GOALS

No TRANSFER_WALLET/SET_BUDGET workaround, auto-write toggle, generic map forwarding, automatic retry non-idempotent expense/event create, guessed daily-plan endpoints/enums or new agent orchestration architecture.

### DEPENDENCIES

T01,T02,T06,T07; D10; B01 supported payload/result and deployment auto-write=false confirmation. SAVE_PLAN requires missing canonical document and explicit owner authorization for CREATE/APPEND/REPLACE/version/receipt lifecycle; stop rather than implement those details from summary alone.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Unsupported/malformed action cannot submit. Confirmation shows exact action-specific fields/real IDs and amount. HTTP 200 success:false stays unexecuted with visible error. Success requires contracted resource result and authorized fetch; refresh failure preserves success but marks financial data stale. Timeout on non-idempotent write freezes uncertainty pending reconciliation. SAVE_PLAN key/body/version/mode consent and retained SUCCEEDED journals follow B01 only if enabled. Old-account action cannot execute under new actor.

### FOCUSED TEST PLAN

Unit: supported-type/required-field/exact-money matrix. API: exact typed payload, unknown sends zero, success:false/malformed success/resource lookup/timeout. Controller: held old-account result, confirmed action refresh target set, failed refresh does not re-execute; pending recovery per action type. Widget: type-specific reviewed fields, disabled unsupported cards, ignored false result fixed, stable status. Integration: only after assigned isolated environment; verify actual created resource and no duplicate under response loss, or keep feature disabled/unverified.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve chat/action card materials and typography; consent/status controls within authorized design; no technical agent trace in product flow.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T17 — Expense source provenance and explicit parsed-candidate review

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-05. Relative effort: Medium.

### TASK

T17: Expense source provenance and explicit parsed-candidate review. Findings: FDI-026, FDI-031.

### GOAL

Keep every parsed candidate visible/recoverable and carry approved actual input provenance through reviewed expense creation.

### WHY

The launcher drops all but candidates.first and sourceMode disappears before API serialization.

### REFERENCES

Audit §C FDI-026/031; main contract §6 parser arrays/validation; B04 canonical inputSource mapping; D07; UI handoff Unified expense entry.

### SCOPE

record_expense_page.dart launcher/draft, TransactionController, transaction entity/repo interface/API adapter; api_ai_parser_service.dart only to preserve contract results. Retain all candidates for approved selection/sequential review; send only explicit user-reviewed entries with B04 enum mapping.

### NON-GOALS

No guessed enum values, origin inferred from note text, automatic batch write, new batch endpoint, atomic multi-request promise, attachment upload or AI overriding locked event/date.

### DEPENDENCIES

T01,T02,T06,T07; B04 mapping; D07 candidate UX approval. D03 controls any attachment promise. Missing mapping blocks provenance implementation, not a license to fabricate.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Two valid parser rows both remain reviewable or explicitly reported under approved temporary limitation. Only selected/reviewed row saves; later failure never reposts confirmed rows. Cancel/skip has explicit outcome. Source mode maps to canonical enum including edited drafts as specified. Selected date/category/amount and locked event survive review; parse errors do not become empty success.

### FOCUSED TEST PLAN

Unit: candidate retention/selection and approved enum mapping per manual/text/voice/image. API: exact inputSource and reviewed integer fields; parser whole-array failure honored; no unselected-row request. Controller: per-row outcomes/account switch/uncertain save without whole-batch retry. Widget: two-row selection, cancel/skip, locked event and source display. Integration: later isolated one expense per approved source mode returned with canonical inputSource.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve four-option selector, form design, locked event controls and image preview; approved candidate-selection controls only.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T18 — Approved personal/Event category-limit editing

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-04. Relative effort: Medium.

### TASK

T18: Approved personal/Event category-limit editing. Findings: FDI-021.

### GOAL

If approved for release, users configure real category limits with correct endpoint semantics and honest partial outcomes.

### WHY

Existing dialogs edit only totals and unused event limit methods never receive user configuration.

### REFERENCES

Audit §C FDI-021; main contract §3 null/[]/replacement table, §4 category limits; financial lifecycle; D08.

### SCOPE

budgets_page.dart and personal_finance_page.dart budget dialogs; trip_detail_page.dart authorized limit editor; BudgetController/TripController and existing budget/trip repo methods; category reads only. Show full retained replacement list before personal save; per-category Event requests track individual outcomes.

### NON-GOALS

No category CRUD unless separately approved, new sum-limits invariant, transaction-wide claim for multiple Event requests, new framework or modification of ownership rules.

### DEPENDENCIES

D08 explicit editor scope; T01,T02,T06,T07; current category availability and owner checks. If D08 defers, do not execute this feature task.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Personal omit/null retains, [] clears, nonempty replaces. Removed categories have no residual amount; duplicate/foreign/new-inactive category invalid. Existing inactive retention follows contract. Event per-category requests expose partial success/failure and reload canonical state. Positive exact limits; tracking-only Event total remains nullable; no assertion sum≤total is backend-enforced.

### FOCUSED TEST PLAN

Unit: full replacement construction, deselection/duplicates/null/empty. API: personal versus individual event payload/method tests. Controller: partial Event failures preserve successes and retry only intended operations; ownership/409 errors. Widget: complete retained list and visible per-item results, role-restricted controls. Integration: later isolated personal replacement and mixed Event outcome if editor enabled.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve existing budget cards/dialog materials and Event management menu; approved added controls only.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T19 — Approved honest disclosures for local savings, temporary images and unsupported event description

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-06 plus event metadata. Relative effort: Small.

### TASK

T19: Approved honest disclosures for local savings, temporary images and unsupported event description. Findings: FDI-015, FDI-016, FDI-029.

### GOAL

The release makes truthful ownership/lifetime/persistence promises without inventing backend capabilities.

### WHY

Three UI surfaces imply persistence or authoritative funds that their current data flow does not provide.

### REFERENCES

Audit §C FDI-015/016/029; D02,D03,D04; main contract §6 parser versus transaction DTO; P3 UI handoff §1.

### SCOPE

personal_finance_page.dart savings labels/local persistence feedback; record_expense_page.dart receipt lifetime disclosure; add_trip_sheet.dart unsupported description control and corresponding display assumptions. This contract covers only recommended local/temporary/remove-or-label branches approved by owner.

### NON-GOALS

No backend savings, image storage/upload, Event DTO extension, automatic savings from wallet balance or general cleanup. If owner chooses backend persistence, stop and replace this contract with approved canonical scope rather than extending it.

### DEPENDENCIES

D02,D03,D04 selected options; T01,T02 where local amounts/account keys apply. Coordinate Finance/expense/event forms with T08/T09/T11/T17 to avoid overlap.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

Savings explicitly manual/local and not verified funds; storage failure visible without claiming persistence. Temporary OCR image lifetime disclosed before save; success makes no receipt-retention claim. Event description input removed or unmistakably unsupported per D04; no submitted description silently lost behind persisted-success promise. Do not add guessed JSON fields.

### FOCUSED TEST PLAN

Unit: local persistence error propagation if new logic. API: existing expense/event payload remains contract-valid with no attachment/description invention. Controller: account-key/async handling reused from T01 where relevant. Widget: disclosures appear before user saves; local write failure and approved description behavior; screenshot comparisons of changed control areas. Integration: none for disclosure-only choices.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve Finance/savings card materials, image preview layout and add-event sheet style; owner-approved control/label changes only.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T20 — Optional reachable template selection and reviewed prefill

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-06 optional. Relative effort: Medium.

### TASK

T20: Optional reachable template selection and reviewed prefill. Findings: FDI-022.

### GOAL

Only if in approved release scope, templates become reachable drafts that users validate before any expense write.

### WHY

Repository wiring and dormant editor do not establish a usable runtime feature.

### REFERENCES

Audit §C FDI-022; main contract §5 category/template rules; D05; unified expense entry UI handoff.

### SCOPE

TemplateController and existing API/domain template repo/models; existing add_custom_template_sheet.dart only if management explicitly approved; a single approved entry/selection control in current expense flow. Preserve category IDs, validate availability, prefill reviewed draft rather than submit.

### NON-GOALS

No automatic expense creation, mandatory template management, resurrecting dormant legacy entry flows, same-name category fallback or prototype/demo-data production fallback.

### DEPENDENCIES

D05 explicit selection versus management scope; T01,T02,T06,T09; approved UI entry point. If deferred, record exclusion and do not implement.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

User can reach approved template list and select actual template. Missing/inactive category prompts valid selection; no category 1/first-item fallback. Suggested amount remains editable and exact. Selection alone issues no financial POST. Errors are not empty success; ownership/system-template restrictions honored if management authorized.

### FOCUSED TEST PLAN

Unit: draft mapping and category validity. API: /templates payload/ownership errors only for approved operations. Controller: account-scoped list refresh and stale responses. Widget: navigate real entry→select→review→cancel/save, no write on selection. Integration: unnecessary until approved scope calls for isolated template CRUD round trip.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve existing four-option entry design; approved additional launcher/selection uses same materials and typography.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T21 — Fresh notification history and authorized destination binding

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-06. Relative effort: Medium.

### TASK

T21: Fresh notification history and authorized destination binding. Findings: FDI-019, FDI-032.

### GOAL

Opening/refreshing notifications reconciles persisted history and takes users to the actual supported authorized target.

### WHY

Load-once cache misses offline notifications and route builders discard supplied budget/event IDs.

### REFERENCES

Audit §C FDI-019/032; main contract §7, §8, GB-03/GB-04 notification scope; P3_FINAL_06C_REPORT.md Resolved navigation.

### SCOPE

notification_controller.dart load/force-refresh, notifications_sheet.dart, lib/app.dart route argument consumption, home_shell.dart only for supported budget destination, push_notification_service.dart click handling only, existing relevant budget/trip destination loading. Dedupe by persisted notification ID; fetch target with current authorization.

### NON-GOALS

No FCM transport/SW redesign, disabled HTTP409 token ownership, deleting device token as proof remote revocation, numeric group→event conversion, broad standalone-group module or invented navigation destination.

### DEPENDENCIES

T01,T09,T10; D06/T12 only for any newly enabled recovery destination. Unsupported group-only destination uses explicit unavailable/generic fallback, not a guessed Event route.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

After first load, sheet open/explicit refresh issues bounded fresh history/unread reads and merges duplicates. Failed refresh visible, not confirmed empty. Two event notifications fetch their actual distinct Event IDs; personal-budget target selects the approved budget scope. Group-only/archived/unauthorized target shows honest fallback/access state; no stale broad data. Notification click never repeats financial operation.

### FOCUSED TEST PLAN

Unit: target parsing/distinct namespace and persisted-ID dedupe. API: forced GET/count and authorized resource fetch; no financial write. Controller: concurrent refresh/actor switch/failed refresh. Widget: notification created after initial load appears, real destinations/fallbacks and shared header navigation preserved. Integration: isolated targeted history/click behavior later; real FCM delivery remains separate manual/device acceptance.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Preserve bell/avatar HeaderActions, unread indicator materials, sheet styling and accepted navigation stack behavior.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.

## T22 — Final bounded integration QA and acceptance package

**DRAFT — NOT AUTHORIZED.** Milestone: FDI-07. Relative effort: Large.

### TASK

T22: Final bounded integration QA and acceptance package. Findings: FDI-001 through FDI-032, approved release scope only.

### GOAL

Produce independently assessable closure evidence and explicit unresolved limitations for the owner-approved release.

### WHY

Changed code, historic test counts and mock UI screenshots do not prove financial/session runtime correctness.

### REFERENCES

FDI-00_REMEDIATION_PLAN.md §7 release gates; all accepted task reports; original audit §C; both canonical contracts and approved decisions; FE-SEC independent review.

### SCOPE

Documentation/evidence and focused checks for approved task deltas only; exact evidence/report paths and test selection set at authorization. No source edits in QA; defects return as separate bounded remediation tasks. Compare current HEAD/dirty delta and hashes with accepted task evidence.

### NON-GOALS

No silent source repair, broad test replay by habit, real-record mutation, service launch without explicit assigned runtime, new release feature, commit/promotion or sweeping visual redesign.

### DEPENDENCIES

Every included task independently accepted; D01–D10 selected or explicitly deferred with safe boundaries; B01–B04 supplied wherever enabled flows need them; FE-SEC R-01 closure accepted; isolated runtime owner grant and UI/performance acceptance evidence appropriate to release.

### NON-NEGOTIABLE CONSTRAINTS

Use current Provider/controller/repository architecture; keep integer IDs end-to-end and distinct Event/GroupBudget namespaces. Exact whole-VND money must remain within 0..9007199254740991 with endpoint-specific positive/zero/null rules. Backend records are authoritative. No fabricated production business data, unsafe fallback identity, false financial success, ownership/authentication/capability bypass or standalone finance activation. Preserve accepted FE-SEC safeguards: one-send/no automatic replay, credential generations, CSRF/cookie association, HTTP409 push ownership and existing logout cleanup order. No new dependencies or unrelated refactor.

### ACCEPTANCE CRITERIA

All 32 rows have final accepted closure/evidence or explicit owner-approved safe exclusion; unresolved release blockers prevent PASS. Each enabled financial flow has source + focused automated evidence and required isolated runtime proof. No wrong identity/amount, duplicate transfer, cross-account data, fabricated income, false settlement, unsupported AI write or malformed-response success. Exclusions and NOT RUN/UNVERIFIED remain explicit; independent Sol review and Human Owner final acceptance required.

### FOCUSED TEST PLAN

Unit/API/controller/widget: reuse accepted unaffected raw evidence, execute only focused regression justified by shared deltas; assert behavior/payload/state, not counts alone. Integration: authorized isolated membership, exact money/web boundary, dropped-response transfers, cookie/bearer logout and approved debt/AI workflows with before/after authoritative state. UI: equivalent-data snapshots/interaction at agreed viewports, dark and text enlargement. Performance: reuse separately accepted measurements or record pending; do not infer performance from screenshots. Record commands, exit codes, stdout/stderr, fixtures/actor ownership and cleanup responsibility.

Test plans specify future required evidence; FDI-00 has not executed them. Keep source, focused automated and isolated runtime evidence distinct; no finding closes merely because its code changed. Runtime financial testing needs a separately assigned isolated backend and disposable accounts/data. Never use real user records.

### VISUAL PRESERVATION

Verify locked materials, carousel, typography, Login, shell/navigation, headers/tabs, event lock and existing rendering improvements; unresolved visual/performance acceptance must be named.

### DELIVERABLES

Submit one bounded implementation/evidence report with baseline HEAD and starting dirty state, exact changed-file inventory/diff, per-finding source locations, request/state assertions, raw commands/exit codes/stdout/stderr, evidence level, visual comparisons where affected, unresolved limits and proposed closure. Reuse unaffected accepted evidence with matching hashes and conditions; identify inherited versus fresh results. Include no credentials or real financial records. No Git mutation, dependency update, database change or service lifecycle action without separate explicit authorization.

### STOP CONDITION

Stop after this authorized task and submit the report to Sol for independent review and Human Owner acceptance. Do not execute the next task/milestone, repair outside scope, retry a failed live run, commit, publish or promote automatically. If a dependency/contract is missing or concurrent edits overlap, preserve the work, report the exact blocker and stop the dependent scope. This draft itself grants no execution permission.


