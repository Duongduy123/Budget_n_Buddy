# Frontend final delivery plan

**Planner: Codex. Date: 2026-12-01, Asia/Saigon. Planning only; no implementation performed.**

Deliver the backend-supported main journeys in one Sonnet A assignment. Use five internal phases, fix concrete defects during that assignment, and submit one final acceptance package. The phases are implementation order, **not separate approval milestones**. This delivery instruction supersedes the old task contracts' per-task stop/review requirements for the subsequent assignment; their financial and security constraints still apply. This document does not authorize a commit, push, backend change or runtime operation.

## 1. Current status and source of truth

Verified frontend branch `refactor/duy/theme`, HEAD **`6571d3b53d3986b09ac4e252ff96270a68886664`**. Batch 03 remains an existing dirty delta: 18 tracked source/test files modified, new transfer model/store/tests and Batch 03 documentation/evidence untracked; `.claude/` is also untracked. Preserve this work. Backend reference HEAD is **`d4f2b2b8b17278c67c02e9d575343f2757f45409`**, with pre-existing untracked clarification/runtime documents and a script. Backend inspection was read-only; no runtime availability is asserted. Git reported restricted access to its global ignore file.

Accepted foundations to reuse:

- FE-SEC: confined origin/redirect policy, CSRF bootstrap, authentication generations, single-flight acquisition and no automatic replay.
- T01/CLEAN-01: API-only startup, authentication/token ordering, logout barrier and account isolation, Buddy submitted-action persistence. FDI-006/007/024 are accepted within that scope.
- Batch 02: exact VND input, strict financial response decoding, timestamp/date and Event identity rules; FDI-002/013/028 accepted within scope.
- Batch 03: T04/FDI-030 accepted. T03/FDI-001 and T05/FDI-003 partially accepted; **B03-R1–R5 are mandatory**. Rechecked its 22 execution-time hashes: all match current files. Accepted shared ApiClient/ExactJson/ApiFields/VndAmount and session test have no diff from HEAD.

Reuse the independent reports and `docs/evidence/FDI/{T01,T01.1,CLEAN-01,BATCH-02*,BATCH-03}/`, plus FE-SEC evidence. Batch 03's previously reviewed 425 native passes and 9 compiled-Web checks do not cover its five blockers. Its four independent diagnostic passes confirm defects. Historical native 4/4 and Chrome 8/8 authentication executions remain evidence of earlier snapshots, not of the future delivery build. No tests were run for this plan.

Source inspection changes the historical backlog:

| Historical assumption | Current conclusion |
|---|---|
| Budget save and progress refresh still share a failure result | `BudgetController.saveBudget` already separates them and fences older progress. Preserve it; finish UI stale-state/read-retry handling. |
| All Event views need a new ledger | Event Details already uses `EventWorkspaceController` and authoritative ledger/member reads. Event list still derives spending/debt from the personal list and has `_settledTripIds`. Reuse Details' capabilities; remove the false list calculation/toggle. |
| Expense edit is integrated because PUT exists | `updateTransaction` has no runtime UI caller. Add a reviewed edit mode to the existing form. |
| Payment and provenance specifications are unavailable | Current backend has payment controllers, `PaymentRequest`, `Destination`, `Receipt`, `DebtBalance`, and the database constraint `input_source IN ('MANUAL','AI')`. No new endpoint/enum is needed. |
| Daily-plan specification is missing | `../Budget_n_Buddy/docs/DAILY-PLAN-FRONTEND-CONTRACT.md` exists. SAVE_PLAN is still deferred for MVP complexity, not declared backend-missing. |
| Every AI action can share one confirm button | Raw action forwarding remains. AI `CREATE_TRANSACTION` resolves category by name with first-category/ID-1 fallback and uses server current date. Use the reviewed expense form/API for this proposal instead. |

Read references progressively when implementing: [UI handoff](P3_FINAL_IMPLEMENTATION_HANDOFF.md), [original audit](FRONTEND_DATA_INTEGRITY_AUDIT.md), [task contracts](FDI-00_SONNET_A_TASK_CONTRACTS.md), [old plan](FDI-00_REMEDIATION_PLAN.md), [decision register](FDI-00_DECISION_REGISTER.md), and [Batch 03 independent findings](FDI-BATCH-03-INDEPENDENT-REVIEW-REPORT.md). Do not rewrite their historical verdicts. Canonical contracts are `../Budget_n_Buddy/docs/FRONTEND-BACKEND-CONTRACT.md`, `FRONTEND-FINANCIAL-ACTION-CONTRACT.md`, and `group-budget/FDI-CONTRACT-CLARIFICATION-T06-B02.md`; local snapshots are in `docs/backend-reference/`. Source references below are relative to frontend root unless prefixed with `BE:` (`../Budget_n_Buddy/backend/src/main/java/com/budgetbuddy/`).

## 2. Complete FDI disposition matrix

These are execution dispositions, not claims of completed remediation. Accepted rows require preservation, not another implementation task. Split rows distinguish an implemented core capability from an explicitly excluded extension.

| FDI | Task | Disposition | Delivery requirement / phase |
|---|---|---|---|
| 001 | T03 | IMPLEMENT | Finish membership actor/generation fencing, B03-R4; P1. |
| 002 | T02 | Accepted; preserve | Original-input exact validation; extend to new forms, do not re-audit. |
| 003 | T05 | IMPLEMENT | B03-R1/R2/R3/R5, operation/storage ordering; P1. Exceptional unavailable reconciliation is bounded in §7. |
| 004 | T10 | IMPLEMENT | Authoritative Event spending and obligations; P2. |
| 005 | T10 | CONTAIN | Remove local settlement stamps; real payment status only; P2/P3. |
| 006 | T01 | Accepted; preserve | Buddy account/history isolation, including all newly added action paths. |
| 007 | T01 | Accepted; preserve | App lifecycle/controller ownership; apply it to new debt/payment/summary state. |
| 008 | T08 | CONTAIN | Remove invented income/current-budget-as-history; actual expense charts; P2. |
| 009 | T11 | IMPLEMENT | Explicit participant and EQUAL/MANUAL consent; P3. |
| 010, debt/payment/receipt | T12/T13 | IMPLEMENT | Own debts, history, receiving route, keyed payments and direct member transfers; P3. |
| 010, offsets | T14 | DEFER | No proposal/accept/reject/cancel UI in MVP; do not advertise or simulate offsets. Existing backend-adjusted debt values remain readable. |
| 011, unsupported actions | T16 | CONTAIN | Unknown, SET_BUDGET, TRANSFER_WALLET and SAVE_PLAN cannot execute; early P1 guard. |
| 011, supported assistance | T16 | IMPLEMENT | Reviewed expense draft and typed Event-budget confirmation; P4. |
| 012 | T07/T16 | IMPLEMENT | Confirmed action refreshes affected current-account data; P2/P4. |
| 013 | T06 | Accepted; preserve | Use strict readers/financial mode for newly integrated endpoints and persistence boundaries. |
| 014 | T07 | IMPLEMENT | Expense delete refreshes refunded wallet and affected financial views; P2. |
| 015 | T19 | CONTAIN | Keep manual, account-scoped, device-local savings with truthful labels and storage feedback; P3. |
| 016 | T19 | CONTAIN | OCR image is temporary extraction input, not a saved receipt attachment; P3/P4. |
| 017 | T08 | IMPLEMENT | Half-open calendar buckets, including final-day times; P2. |
| 018 | T09 | IMPLEMENT | Loading/error/empty/stale states on all affected financial surfaces; P2–P4. |
| 019 | T21 | IMPLEMENT | Bounded fresh inbox fetch on open/explicit refresh; P4. |
| 020 | T15 | IMPLEMENT | Reviewed exact budget/count; no hidden fallback or destructive shorthand parsing; P4. |
| 021 | T18 | IMPLEMENT | Personal replacement-list and Event per-category limit editing; P3. |
| 022 | T20 | DEFER | Templates remain outside release claims; no new management/selection workflow. |
| 023 | T15 | IMPLEMENT | Nullable rating, estimates labelled; P4. |
| 024 | T01 | Accepted; preserve | Cookie/Bearer logout cleanup and honest outcomes. |
| 025 | T07 | IMPLEMENT, residual only | Keep existing confirmed-write fix; expose refresh warning/read-only retry in callers; P2. |
| 026 | T17 | IMPLEMENT | MANUAL versus AI provenance through form/controller/repository; P4. |
| 027 | T08 | IMPLEMENT | Monthly utilization independent of filtered subtotal; P2. |
| 028 | T02/T06 | Accepted; preserve | Exact tokens and safe bounds also apply to new parser/payment/storage paths. |
| 029 | T19 | CONTAIN | Remove unsupported Event description entry and saved-description claims; P3. |
| 030 | T04 | Accepted; preserve | Metadata PUT allowlist/read-only balance; no reopening. |
| 031 | T17 | IMPLEMENT | Retain all parser candidates for individual review/save/skip; P4. |
| 032 | T21 | IMPLEMENT | Resolve actual authorized budget/Event/debt targets; honest unavailable fallback; P4. |

T22 covers all rows at final consolidation. Transaction editing is an additional main-journey completion explicitly required by this delivery brief, implemented alongside T07/T11. No original FDI finding is dropped because its feature is deferred.

## 3. MVP decisions and exclusions

Apply these defaults in the subsequent assignment; do not ask for separate D01–D10 approvals:

- **D01:** expense-only historical charts; budget remains a separately labelled, matching-month metric. Remove the unsupported income series and any balance-as-income card. A loaded zero is valid; a failed request is unavailable.
- **D02/D03/D04:** retain local manual savings, disclose temporary OCR image lifetime before save, remove unsupported Event description input. Savings is neither wallet-backed money nor cloud sync.
- **D05:** defer templates. Leave dormant tested adapters intact; removing unused eager template loading is optional only if directly needed for startup usability, not a cleanup project.
- **D06:** implement own-debt/history and payments, replacing simulated settlement. Defer offsets. Direct member transfer never counts as debt repayment.
- **D07:** a small candidate list opens one existing expense form at a time. Keep saved/skipped/uncertain outcomes per candidate until the review session ends; no automatic batch POST or atomic-batch claim.
- **D08:** personal and Event category-limit editors using current category reads; defer category CRUD. Do not impose a new sum-of-limits ≤ total invariant.
- **D09:** bank linking/sync visibly unavailable; no fake success. This is a small availability correction, not a revision of accepted T04 metadata behavior.
- **D10:** supported financial assistance needs explicit review. SAVE_PLAN stays disabled despite the now-available contract. No AI transfer, auto-write workaround or generic financial-operation framework.
- Preserve Aurora/Aqua/Golden Journey recipes, Login, typography, financial cards, 430 dp shell, dock, carousel, headers and sticky tabs. Add necessary form/status controls using existing components. Fix concrete unreadable labels/overflows encountered in changed main flows; no visual redesign or performance research project.
- Defer standalone GroupBudget activation, account closure/ownership-transfer feature expansion, biometric backend login, synced savings, image attachment storage, distributed multi-tab coordination, encryption redesign and exhaustive platform certification. Visible placeholders for excluded features must be disabled or clearly explain availability.

**Human Owner decisions only if scope changes:** new income/funding semantics, treating a transfer as settlement, overriding debt/payment/role rules, clearing an unresolved operation as proof of failure, or enabling optional backend-dependent capabilities. Do not make these decisions in code. Continue unrelated work and use the safe contained behavior in this plan. No such decision is needed to start or complete the planned offline MVP.

## 4. Implementation phases

### P1 — Finish transfer safety and close membership contamination

**User goal:** safely restore/recover the original transfer and never apply another account's membership result. Mapping: T03/T05, FDI-001/003, B03-R1–R5; minimal early T16 unsupported-action guard.

**Entry points:** `lib/features/wallets/presentation/controllers/wallet_controller.dart` (`loadWallets`, `_restorePending`, `transfer`, `_dispatchTransfer`, acknowledgement); `lib/data/local/transfer_operation_store.dart`; `lib/domain/entities/wallet_transfer_operation.dart`; `lib/data/repos/api_wallet_repo.dart`; wallet pending panel in `wallets_page.dart`; `_addMemberVia` in `lib/features/trips/presentation/controllers/trip_controller.dart`. For early action containment use `buddy_controller.dart`, `buddy_action_card.dart` and `api_buddy_repo.dart` under `lib/features/ai_buddy/`.

**Contracts:** own-wallet `/wallets/transfer` and Event membership; BE `wallet/WalletService.java:176–219`; T06-B02 clarification. Its general 400 guidance must be read with pre-key ownership/currency validation: a rejected recovery cannot establish the previous send's outcome.

Implement the following bounded changes:

1. Separate first-send rejection from recovery. Recovery 400/404 retains original owner/key/payload and uncertainty. 409 never silently clears/replaces the operation; balances do not establish history. Keep a visible unresolved/conflict record and read/help actions; do not turn acknowledgement into “nothing moved” or an implicit retry with a new key.
2. Track restoration readiness per account generation. New transfer entry waits or refuses while restore is pending/failed. Distinguish absent record from unreadable/corrupt storage; the latter must not be treated as permission to overwrite an unknown intent. Keep wallet viewing independent from the transfer-entry barrier.
3. Under the existing ordered store queue, create only when no pending record exists; update/remove only the matching owner/key. Return explicit storage outcomes. A delayed old conflict save or cleanup cannot replace/delete newer same-account work. Failed save means zero requests. Failed clear preserves a cleanup-pending/blocking record without falsely changing confirmed financial success; retry storage cleanup separately from financial dispatch. Use a small terminal marker if needed to retain that distinction across restart.
4. Before persistence and again after awaited work, require a current non-logging-out actor matching the operation owner. Validate positive JS-safe, distinct wallet IDs and current actor-owned selections; amount remains exact positive VND. Repository/model guards protect bypass callers. If a recovery wallet is no longer selectable, retain the original record; do not substitute another wallet.
5. Decode original stored numeric tokens with `ExactJson`; validate record shape, version, IDs and amount before acceptance. Reject markers, fractions, exponent money/IDs and unsafe values without repairing payload/key. Apply the same decoder to conditional cleanup checks.
6. Fence membership success/error/reload by captured actor and account generation, including A→B→A, plus intended Event identity. A same-account read refresh should not itself count as logout. Preserve confirmed add versus failed canonical member reload; no optimistic fabricated member or automatic POST replay. Wire entry barriers to the existing app logout lifecycle.
7. Immediately disable raw execution of unsupported types, and route supported proposals to unavailable/review-only state until P4's handlers exist. Guard controller/repository entry as well as the card.

**Essential regressions:** promote the four retained diagnostic counterexamples into permanent expected-safe assertions. Assert storage contents, original key/body and request counts for recovery400/404; held restoration; owner/wallet rejection; late member success/error. Add one late old-conflict save and one failed-removal scenario. Extend `financial_mutation_safety_test.dart` and `test/web/transfer_operation_web_entry.dart`; compiled Web must drive adversarial raw localStorage tokens through actual store/recovery and observe zero POSTs. Preserve valid max-safe round trip and departure-during-save tests.

**Excluded:** no transfer receipt endpoint invention, balance-based reconciliation, multi-tab locks, bank integration, replacement transport or generic journal engine. T04 stays accepted.

### P2 — Make financial outcomes, summaries and Event state authoritative

**User goal:** saved means saved; refresh errors are honest; charts and Event obligations come from the correct data. Mapping: T07–T10, FDI-004/005/008/012/014/017/018/025/027.

**Entry points:** existing budget/transaction/wallet/dashboard/Trip controllers; `event_workspace_controller.dart`; `lib/domain/usecases/{dashboard_usecases,budget_usecases}.dart`; `lib/data/repos/{api_transaction_repo,api_trip_repo}.dart`; transaction/finance/dashboard/Event pages and `lib/core/widgets/finance_chart_panel.dart`. Add a small typed Event financial summary to the existing Trip repository/entities, not a parallel Event framework. If needed, add a small mutation-result value alongside existing use cases; avoid a global event bus.

**Contracts:** main contract §§3–5/8; `BE:transaction/dto/FinancialAnalyticsDto.java`, `event/GroupFinancialController.java`, `event/GroupFinancialReadService.java`. Event IDs and GroupBudget IDs stay distinct; use the Event's returned `groupBudgetId` for `/group-budgets/{group}/summary`. Reuse existing `/events/{id}/transactions` and `/members/summary` for detail views. Business transaction `date` is local wall time; audit timestamps are nullable UTC display data, never concurrency versions.

- Represent confirmed mutation, rejected request and unknown outcome separately from refresh freshness. Preserve the existing budget save fix. Show “saved; refresh unavailable” and a **GET-only** retry in all affected callers. Timeout/disconnect/5xx or malformed success after dispatch is not a definite failure. Preserve original form/intent on uncertainty; a later list/balance GET alone must not silently declare it failed or enable a duplicate retry. For non-idempotent creates, retain a compact account-scoped submitted marker/draft where needed for reopening; use existing controller/Buddy persistence patterns, not a generic engine. An unknown original operation is not resubmittable; a separately reviewed different intent must not be presented as its retry.
- Refresh each affected current-account source once per confirmed mutation; coalesce duplicate calls and retain existing generation/read/write revision checks. Delete does not locally add a refund or treat repeat 404 as another refund. Keep the confirmed result even if any read fails.

| Confirmed mutation | Bounded affected reads/invalidation |
|---|---|
| Expense create/edit/delete | Transactions; actor wallets; affected month summary/budget/dashboard; affected Event ledger/splits/member summary/debts if open; unread notifications. Include old/new month or wallet when editing. |
| Personal budget update | Matching budget/progress/dashboard; no expense POST. |
| Event/member/category-budget change | Relevant Event/member/summary data; no blanket reload of every Event ledger. |
| Own-wallet transfer | Actor wallets; dashboard balance display if used. No fabricated expense or debt change. |
| Member/debt payment (P3) | Receipt, own debts/payment history, actor wallets, affected open Event outstanding summary and notifications. Expense spending does not increase. |

- Event list: remove personal-list totals, inferred equal-share debt and `_settledTripIds`. Use strict group summary for spending and `/debts/mine` for actor obligations when P3 supplies it. Lazy/cache summaries per visible Event and account, invalidate only affected entries; failed cards remain unavailable. Existing detail ledger/member summaries remain reusable. Remove production personal-ledger fallback; a missing summary cannot become zero debt. Tracking-only limit/remaining stays null. Forbidden/archived broad data is cleared; personal historical debt recovery remains available.
- Charts: expense-only historical data from existing monthly data or one typed `/transactions/analytics?userId=...&months=6` request; prefer the latter over six serial monthly queries. Validate money fields with `ApiFields`; do not treat percentage as integer money. Never repeat today's budget across prior months. Use `[start, nextStart)` calendar buckets clipped at next-month start; avoid end-of-day truncation. Activity displays filtered subtotal separately from official matching-month utilization.
- Initial loading, confirmed empty, failure and stale same-account refresh get distinct UI states. Preserve legitimate zero and prior same-account values only with a visible stale label. No current actor means no new financial action. Error retry performs reads only.

**Essential regressions:** successful write + failed GET stays confirmed; read retry sends zero writes; unknown create remains blocked rather than released by an unrelated GET; delete triggers wallet refresh exactly once; stale pre-mutation GET discarded. Another member's expense changes Event total; payment changes debt but not spending; failed summary gives no zero/fake badge. Month/day-boundary fixtures, no-income fixture and filtered-subtotal fixture. Reuse `account_state_isolation_test.dart`, `event_workspace_test.dart`, boundary tests and `unit_test.dart`; add narrowly named outcome/analytics widget cases.

**Excluded:** no invented income API, generic reconciliation engine, polling loop, automatic financial retry, all-time wealth from receipts, timezone conversion of business dates or redesign of chart surfaces.

### P3 — Complete supported expense, budget and settlement journeys

**User goal:** create/edit expenses with reviewed allocation, configure budgets, and pay real debts with recoverable receipts. Mapping: T11–T13/T18/T19, FDI-009/010/015/016/021/029; main-flow expense editing. T14/T20 stay deferred.

**Existing entry points:** `record_expense_page.dart`, `transactions_page.dart`, `TransactionController`, transaction entity/repository/use cases; `trip_detail_page.dart`, Trip repository; budgets/Finance dialogs; `add_trip_sheet.dart`; `lib/app.dart` and `app_routes.dart` for scoped destinations.

**New bounded payment files:** `lib/domain/entities/member_payment.dart` (DebtBalance/Destination/Receipt/pending intent), `lib/domain/repos/payment_repo.dart`, `lib/data/repos/api_payment_repo.dart`, `lib/data/local/member_payment_store.dart`, `lib/features/payments/presentation/controllers/payment_controller.dart`, and `lib/features/payments/presentation/pages/{debts_page,payment_page}.dart`. Receipt details may be a widget within these pages. Use current Provider ownership/disposal; clear visible data and invalidate requests at logout. Own-wallet transfer remains a distinct flow/store.

**Contracts:** financial contract expense/payment/receipt sections; `BE:transaction/TransactionEntity.java` mutation-only split fields and `TransactionService.java` update/cancellation; `BE:payment/{DebtController,MemberPaymentController,MemberPaymentService,DebtBalance}.java`; main budget contract and `BE:event/TripService.java` category limits.

1. **Expense create/edit:** add edit entry to Activity and reuse the existing form in edit mode with real ID and PUT. Fetch current record before review; preserve date, wallet and scope. Personal edits cover amount/category/date/title/note/wallet. Event edits keep Event fixed, load current splits and require renewed participant/allocation review when amount/allocation changes; never silently resplit all active members. Read splits from the contracted Event/group endpoint, not absent mutation-only fields on TransactionDto. Settled/payment-protected or forbidden edits/deletes show backend rejection. No attach/detach expansion; no editing another member's expense because the actor is Event owner. Deletion needs confirmation and the P2 refresh behavior.
2. **Split consent:** show current active participants, explicit selection and EQUAL/MANUAL mode. Nonempty unique real IDs; manual map contains precisely selected IDs, nonnegative exact shares summing to amount. Send one transaction request with `participantUserIds`, `splitMode`, and `splitAmounts` (ID-string keys to amounts) only for the appropriate mutation. No separate debt-creation calls. On membership/409 conflict, reload and ask review, not silent substitution. Preserve locked Event/date across all entry modes.
3. **Own debt/history:** reachable “My debts” from Event settlement area and a personal navigation entry independent of active Event membership. GET `/debts/mine`, `/wallet-transfers` (latest 100, label the limit), `/debts/{id}/payments`; strict required IDs/money/versions and nullable `eventId`/`receivingWalletId`/receipt debt fields per DTO. Show payable/receivable/status and read-only receipts; never infer full historical wealth from that list. Former members use own-party endpoints, not cached broad membership.
4. **Payment:** direct recipient lookup is `/wallet-transfers/recipient?email=...`; debt destination is `/debts/{id}/receiving-wallet`. Review actual recipient/source/destination/amount. POST `/wallet-transfers` or `/debts/{id}/payments` with immutable key/body and `expectedRoutingVersion`; debt payment also uses `expectedDebtVersion`. Debtor only pays; creditor can PUT receiving route `{walletId, expectedVersion}` using own wallet or null default. Routing changes invalidate preview even X→Y→X. Enforce max three successful installments, third clearing remaining debt, as UX validation backed by server rules.
5. **Payment recovery:** persist each owner+key intent before dispatch, keeping operations separately keyed even with a one-submit-at-a-time UI. Storage failure sends nothing. On uncertainty offer receipt lookup `/wallet-transfers/by-request-key/{key}` and explicit identical-key/body retry; lookup404 is unresolved. Strict receipt validates the intended parties/wallets/amount/debt association before success. No automatic replacement key on 409. Resolve/retain the old intent before new consent; do not mutate an uncertain payload. Keep confirmed receipt if refresh or cleanup fails. This is a small payment-specific store/controller, not a generalized operation framework or distributed-tab system.
6. **Category budgets:** personal omit/null retains, `[]` clears, nonempty list replaces. Show complete retained list and remove deselected amounts; retain existing inactive category only as permitted. Event updates/deletes are per category with individual outcomes; retry reads or expressly selected rejected items, never all successful writes. Submission limits are positive: current `setGroupCategoryLimit(... allowZero: true)` must be tightened for this newly enabled editor because backend `TripService:484–485` rejects zero. Do not reinterpret historical zero response values as invalid merely to match submission policy. Event total remains nullable tracking-only; no new sum constraint.
7. **Honest local features:** savings remains account-keyed manual local data; remove fallback user 0, fence delayed read/write after account departure, serialize saves, validate original amount text and stored tokens, and expose storage failure. Remove its remaining digits-only sanitizers. No automatic wallet movement. OCR disclosure says image is used for extraction and not saved with expense. Remove unsupported Event description field/claims. Keep bank sync unavailable.

**Essential regressions:** edit sends one PUT/no POST and preserves scope; explicit 2-of-3 split/manual sum and deselection payloads; forbidden/settled edit retained; correct personal replacement versus Event partial outcomes. Payment tests cover frozen confirmation, one loss/recovery using same key, receipt404, routing409, storage failure, restart/account switch, third installment, success+read failure and former-member access. Assert requests/storage/receipt, not only final controller flags. Local savings delayed completion and failed save. Add `payment_flow_test.dart` plus focused form/editor cases; extend `event_expense_entry_test.dart` and `financial_form_validation_test.dart`.

**Excluded:** offsets, standalone group UI, receipt image storage, category CRUD, changing debt rules, recipient balance access, generic payment framework, bulk transaction guarantees and automatically repairing key conflicts.

### P4 — Integrate safe Buddy assistance and real notification destinations

**User goal:** Buddy proposes reviewed actions without inventing values; all extracted expenses remain reviewable; inbox opens current authorized resources. Mapping: T15–T17/T21, FDI-011/012/019/020/023/026/031/032.

**Entry points:** Buddy controller/repository/model/action/place cards and chat page; `lib/core/services/{api_ai_parser_service,ai_parser_service}.dart`; expense launcher/form/model/repository; notification controller/sheet/model, `app.dart`, `home_shell.dart`, `app_routes.dart`, push click handler only.

**Contracts:** main §§6–8 and parser revision; `BE:ai/AiBuddyService.java:674–762,812–820`; `BE:ai/AgentToolExecutor.java` auto-write configuration; `BE:transaction/{TransactionEntity.java,dto/ParsedExpenseDto.java}`, V1 SQL input-source constraint; notification DTO/push target fields. Preserve push ownership409 and logout deregistration behavior.

- Buddy planning amounts/counts use visible reviewed values. Plain-digit manual fields use `VndAmount`; conversational shorthand supports a small explicit grammar (`2 triệu`, `40.5k`) using exact arithmetic, not stripping arbitrary characters or double rounding. Invalid/ambiguous inputs hold the step and send no planning request. No hidden 200000/800000/group-size4 fallback. Ratings are nullable; estimates never presented as verified prices.
- **CREATE_TRANSACTION proposal:** open a prefilled existing expense review form, labelled “review expense”, with an explicit real category/wallet/date selection and AI provenance. Do not call the backend action path that resolves category names/fallback IDs. Execute one ordinary transaction POST only after user confirmation. Carry the originating Buddy action ID through the form; cancellation leaves it unsubmitted, accepted dispatch durably marks it submitted before POST, known result records its resource ID, uncertainty blocks reopening it as a fresh executable proposal. Reuse accepted ordered action persistence and P2 outcome handling. Never issue both execute-action and transaction POST.
- **CREATE_EVENT_BUDGET:** typed preview of name, actual dates and exact positive total, followed by explicit confirmation. Use only the contracted payload; `success:true` requires valid `eventId`, followed by authorized Event fetch/refresh. `success:false` is visible rejection, never success; malformed 2xx/timeouts remain uncertain. No duplicate POST to repair a failed fetch. Unknown/SET_BUDGET/TRANSFER_WALLET/SAVE_PLAN stay non-executable at every entry point. Submitted/restored old actions remain blocked; do not clear accepted T01 markers.
- Opt newly consumed AI financial responses into exact token decoding without changing FE-SEC transport. Validate action-specific payload/results and parsed candidate fields; current parser `.toInt()`/zero/date-now/empty-list fallbacks must not normalize malformed data into a savable expense. Legitimate null category prompts user choice. One malformed array produces explicit parse error, not silently skipped rows or empty success.
- Preserve all parser rows in a session-scoped selection list. Saving one records its confirmed ID; uncertain rows stay blocked, saved rows cannot resubmit, remaining rows remain selectable. Voice transcription/text/image extraction map to **AI** when the parser produced the draft; manual form/fallback maps to **MANUAL**. User edits to an AI-origin draft retain AI provenance; this uses the two supported values, not invented IMAGE/VOICE enums. Preserve existing provenance on transaction edits; backend update does not rewrite it. Keep original source mode only as local draft UI metadata. Do not claim server retention of the image/voice distinction.
- Inbox: one coalesced history/unread refresh on open or explicit refresh, merge/dedupe by persisted ID, distinguish read failure, fence late refresh/mark-read actions by account. Push is a prompt to refresh, not the only source of history. Add actor/logout entry checks to newly touched notification mutations.
- Route actual `tripId` to fetched Event Details; `budgetId` to a matching loaded personal budget/month. Use `groupBudgetId` only through a confirmed association or a supported own-debt destination; otherwise show unavailable/access-limited state. Do not cast group ID into Event ID or ignore targets. Resolve against current credentials; notification click must never replay a mutation. Keep shared HeaderActions/navigation styling and FCM token lifecycle unchanged.

**Essential regressions:** unsupported action zero writes; real-ID review payload; exact budget/group-size and nullable rating; persisted submitted action cannot execute twice; `success:false`, invalid resource ID, confirmed-but-fetch-failed and account departure; two parser rows with one confirmed and one uncertain; inputSource exact mapping; late inbox result, refreshed history after first open, two distinct Event targets and unauthorized/group-only fallback. Reuse `buddy_account_isolation_test.dart`, `buddy_controller_test.dart`, `ai_expense_image_parser_test.dart`, `notification_api_test.dart`; add one focused routing widget test.

**Excluded:** new AI architecture/provider, SAVE_PLAN workflow, auto-write configuration changes, financial actions from prose, new routing targets guessed from IDs, push transport/service-worker redesign and parser batch-write endpoint.

### P5 — Consolidate and verify delivery

**User goal:** all visible main actions are functional or honestly unavailable, with evidence adequate for the chosen release. Mapping: T22 and all included FDI rows; T20/T14 remain documented exclusions.

Use existing tests and the focused additions above; fix failures caused by this assignment within the same assignment. Audit the changed entry points once for logout, unknown outcome, exact-number and refresh behavior. Confirm new controllers are app-owned/disposed correctly and route-local controllers invalidate pending work on disposal/account departure. Check old form callbacks cannot navigate or toast success into the next account.

Inspect Home → Wallet → transfer recovery; Activity create/edit/delete; budgets/category limits; Event create/add member/split expense/debt payment; Buddy review; inbox routing. Check one narrow phone viewport, the 430 dp shell/desktop container, dark mode and enlarged text on changed surfaces. Preserve the accepted design; fix concrete blocking overflow/readability/navigation defects without repainting unrelated pages. Bank sync, plan saving and offsets must not look actionable.

Produce one implementation/evidence report with the full changed-file inventory, this matrix's final status, exact commands/source hashes/raw output/direct exits and limitations. Keep existing independent reports intact; do not present self-review as independent acceptance. Stop for one final owner acceptance. No automatic checkpoint/commit/push.

## 5. Minimum useful test strategy

- **During work:** run only tests for the changed phase/critical shared paths; use held futures/mock HTTP and controlled preferences for the named counterexamples. No exhaustive mutation matrix or repeated full-suite runs.
- **Final offline pass:** run the union of changed-feature tests and affected existing lifecycle/security tests once against the final source using `flutter test --no-pub --reporter expanded <explicit file list>`. Record the resolved file list. Run `flutter analyze --no-pub` once after consolidation. Repeat only failures or tests affected by subsequent corrections. Preserve baseline failures separately; do not weaken assertions to obtain a green count. Known historical unit/persistent-header failures are not new evidence against this final source and must be compared honestly if encountered.
- **Compiled Web:** one focused final build/run covering raw stored transfer/payment/parser numeric tokens and actual new persistence/recovery guards. Reuse the existing web runner and record entry/production source hashes, generated JS hash, build command, host/runner command, output and direct exits. Native/Node arithmetic tests alone cannot establish Flutter Web decoder behavior. Reuse unaffected accepted Batch 02 precision evidence.
- **UI tests:** a small set for edit/split consent, payment confirmation versus status, saved-but-stale state, candidate retention and notification targets. Use existing locked-layout tests when touching their wiring; no full screenshot certification.
- **Evidence location for the future assignment:** `docs/evidence/FDI/FINAL/` and one `docs/FRONTEND_FINAL_IMPLEMENTATION_REPORT.md`. This planning task creates neither. No secrets, real financial records or access tokens in evidence. Hash actual executed inputs; record process exits directly before another command overwrites them.

### Practical integration smoke plan (separate from offline acceptance)

Use an expressly assigned existing isolated backend and disposable users A/B/C. Record backend commit/config, frontend build identity and test actors; do not assume the historical port is alive. Runtime ownership/access must be supplied once for the assignment; absent that, complete all offline work and mark live checks NOT RUN. No starting/restarting/stopping services, Docker or database edits under this plan.

1. Sign in/out and switch A→B; verify visible caches/old pending callbacks do not cross actors. Reuse historical auth transport evidence; check final UI integration rather than repeat all FE-SEC cases.
2. Create two wallets; metadata edit must not change balance. Submit one own-wallet transfer and one controlled lost-response/same-key recovery; verify one net movement using authoritative before/after data. Also retain offline recovery400/deleted-wallet coverage.
3. Create, edit and delete a wallet-funded personal expense; confirm actual amount/date/provenance and balance adjustments. Set monthly/category budgets; inspect Home/Activity/Finance with matching scope.
4. Create Event, add a real account, create an explicit subset/manual split expense, compare ledger/own debts. Execute one debt payment and receipt recovery with the same key; confirm one receipt/installment change. Check receiving-route stale consent and former-member own-debt access with a bounded fixture or focused backend-supported setup.
5. Review/save one Buddy-assisted expense and one supported Event-budget action; confirm actual resources and refresh. Verify forbidden actions are unavailable. Open inbox after a new persisted notification and navigate its actual target. If AI credentials/microphone/image picker/real push are unavailable, mark those paths unverified; use deterministic offline fixtures without claiming live success.

Do not automatically repeat a financial POST after a test assertion/read failure. Inspect retained intent/receipt first. Cleanup belongs to the assigned runtime owner; do not tear down a shared environment. This is a minimal smoke, not Android/iOS/desktop/TLS/performance certification.

## 6. Frontend-only versus backend-dependent work

All five planned phases can be implemented offline against current contracts. Missing frontend adapters are not backend blockers. Existing debt/payment/version/receipt APIs suffice; provenance uses MANUAL/AI; source already supplies business-date/audit timestamp distinctions. No backend code change is required for the supported MVP implementation.

Reuse `VndAmount`, `ExactJson`, `ApiFields`, `FinancialApi`, existing account generations and ordered Buddy persistence. New financial adapters must opt into the accepted boundary; do not copy the ordinary-decoder fallbacks. Add only the domain models/routes necessary for debt/payment and summary integration. Keep backend files read-only.

## 7. Backend blockers and release limitations

The following missing guarantees/capabilities are **BACKEND BLOCKED if that expanded behavior is required**. They do not justify withholding the frontend containment or other supported flows.

| Missing capability | Core-flow effect | Minimum backend work/clarification | Frontend containment / deliverable without it? |
|---|---|---|---|
| Authoritative own-wallet outcome lookup when identical-key recovery can no longer pass pre-key wallet/currency checks | Exceptional recovery cannot always finish; normal keyed transfers work | Owner-authorized actor+key status/receipt contract, or a safe server replay-order change preserving authorization; frontend cannot invent either | Keep original unresolved/conflict record, block its replacement/replay as a new intent, explain inability to confirm. **Yes**, with explicit recovery limitation; no claim all pending transfers can be resolved. |
| Exactly-once/receipt lookup for non-idempotent expense/Event/member creation | Lost-response cases cannot always be resolved automatically | Only if automatic reliable recovery becomes mandatory: actor-scoped request identity and authoritative lookup/result contract | One dispatch, retained unknown state, read-only inspection and no automatic retry/new-key disguise. **Yes**, with honest manual resolution limits; list similarity is not proof of identity. |
| Structured AI execute-action expense accepting chosen category ID/date/splits | Current action endpoint cannot honor that complete reviewed expense contract | Only if direct execute-action is required: typed real-ID/date/split payload and validation without name/ID fallback | Use the existing reviewed transaction form/API for Buddy expense proposals. **Yes**, complete assisted-expense flow remains available. |
| Persistent expense image attachment, synced savings, Event description, historical income | Optional enhancements, not required expense/payment flow | Separate storage/access/lifecycle, savings funding/ownership, Event DTO persistence, or income-history contract respectively | Temporary OCR, local savings, remove description/income claims. **Yes**; these expansions are DEFERRED. |

Runtime conditions are **integration dependencies**, not missing APIs: confirm deployed `budgetbuddy.ai.agent-auto-write=false` before enabling live Buddy chat under a confirmation UX; default false in source is not runtime proof. If unavailable/unconfirmed, keep that live feature disabled and manual expense flows available. Real provider credentials, FCM/device permissions and the assigned backend runtime can block live verification; report them without inventing success or requiring backend redesign.

No Human Owner decision is needed for the safe defaults above. Any demand to clear uncertainty as resolved, add funding/income semantics, enable standalone finance/auto-write or expand the deferred workflows requires a separate owner decision; do not block unrelated delivery while waiting.

## 8. Essential acceptance and definition of done

**Offline implementation complete** requires:

1. B03-R1–R5 corrected with the counterexample regressions, T04 unchanged in meaning; no active account/identity leakage or unsafe numeric conversion in new paths.
2. Main journeys reachable: authentication/account switch; real Home summaries; wallet creation/metadata/transfer recovery; transaction create/edit/delete; personal/category budgets; Event create/member/split expense; own debts/payment/receipt; Buddy reviewed assistance; inbox/navigation.
3. No fabricated income/debt/identity, local settlement success, unsupported executable action, or automatic duplicate mutation. All visible excluded actions are unavailable honestly. Refresh errors never reverse confirmed writes; uncertain writes never become confirmed failures by assumption.
4. All 32 FDI items have final evidence-backed status or explicit contained/deferred scope. FDI-010 cannot be called fully implemented while offsets are excluded; identify the accepted MVP subset. Do not relabel inherited accepted evidence as a final-build execution.
5. Focused critical tests, compiled-Web boundary check and final analyze pass, or explicitly justified unrelated baseline failures; no new unresolved critical financial blocker. Exact-source evidence and one consolidated report retained.

**Live integration verified** additionally requires the bounded smoke against the identified runtime, with actual resource/balance/debt evidence. **Release ready** additionally requires owner acceptance of the final UI, remaining unavailable capabilities and platform/runtime limitations. Offline PASS alone is not release-ready certification. No requirement for exhaustive platform or performance measurements; report P3-FINAL-07 as unperformed unless separately authorized.

## 9. Instructions to Sonnet A

Upon the user's subsequent implementation assignment, verify HEAD/dirty state and preserve Batch 03 work; execute P1→P5 without asking for approval between tasks. Use this plan's MVP decisions instead of reopening the old decision register. Coordinate overlapping files within the single assignment, keep the architecture/dependencies and approved design, and fix discovered defects in the included flows before final reporting.

Load only relevant contracts/source as each phase needs them. Use actual backend source if a DTO ambiguity remains; stop only that dependent feature if an essential guarantee is missing, apply its honest containment, and continue the rest. Do not downgrade a supported mandatory flow to DEFER merely because it is difficult. Do not expand into optional features, broad refactors, repeated independent reviews or exhaustive fault matrices.

Retain request/state assertions and direct test evidence, update one implementation report, and finish with separate offline, live and release-readiness verdicts. Preserve prior independent reports verbatim. Recommend a local checkpoint only when mandatory implemented-scope blockers are closed; do not perform Git mutations. Backend/runtime operations require their own explicit authority. Stop at the **single final delivery acceptance gate**.
