# Frontend final implementation report

Written for the Human Owner (single final delivery acceptance gate). Plan: [FRONTEND_FINAL_DELIVERY_PLAN.md](FRONTEND_FINAL_DELIVERY_PLAN.md). Baseline HEAD `6571d3b53d3986b09ac4e252ff96270a68886664`, branch `refactor/duy/theme`. **Nothing is committed or pushed.** Backend, Docker and database were not touched; no live backend was used.

## 1. Verdicts (three separate)

| Verdict | Result |
|---|---|
| **1. Offline implementation readiness** | **READY (scoped)** — see section 7 for the exact test/analyze/Web results and section 9 for what is *not* covered. |
| **2. Live integration verification** | **NOT RUN.** No isolated runtime/credentials were assigned. Every backend guarantee used is source-based (contracts + backend source), never executed. |
| **3. Release readiness** | **NOT CLAIMED.** Requires the live smoke (section 11), owner acceptance of the final UI and of the remaining unavailable capabilities (section 10). |

## 2. Phase status (P1–P5)

| Phase | Status | Summary |
|---|---|---|
| P1 transfer safety + membership | **Done (offline)** | B03-R1–R5 corrected with the counterexample regressions; unsupported Buddy actions cannot execute. |
| P2 authoritative outcomes/summaries | **Done (offline)** | Confirmed-write vs refresh separation, expense-only charts, half-open buckets, Event summaries, unknown-write barrier, delete refresh. |
| P3 expense/budget/settlement journeys | **Done (offline)** | Expense edit, explicit split consent, category-limit editors, own debts/payment/receipt recovery, honest local features. |
| P4 Buddy + inbox | **Done (offline)** | Reviewed expense proposals, typed Event-budget confirmation, strict parser with all candidates retained, exact budget grammar, inbox refresh and real-target routing. |
| P5 consolidation | **Done (offline)** | One consolidated regression pass, final analyze, compiled-Web check, this report. Browser/visual certification of the full app was **not** possible (the app has no offline mock backend). |

## 3. B03-R1–R5 and Batch 03 corrections

| Finding | Correction | Where |
|---|---|---|
| R1 recovery 400/404 discarded the operation | First-send rejection (400/404) is definitive; **any rejection during recovery keeps the original owner/key/payload and uncertainty**. 409 persists a visible conflict (no replacement key); acknowledging it only dismisses the warning (text states it is not proof nothing moved). A confirmed transfer whose record cannot be removed becomes a terminal `confirmed` record (cleanup retried separately, never re-sent). | `wallet_controller.dart`, `wallet_transfer_operation.dart`, `wallets_page.dart` |
| R2 a new transfer overtook restoration | Per-account-generation restore state (`idle/loading/ready/failed`); a transfer waits for it, refuses while it failed, and **never overwrites an unreadable stored record**. Store API is conditional: `create` (only if nothing stored), `update`/`clear` (only for the matching key). A late old conflict save/cleanup cannot touch newer work. | `transfer_operation_store.dart`, `wallet_controller.dart` |
| R3 owner/wallet identities not validated | Requires the active actor, positive JS-safe **distinct** wallet ids that are in the actor's loaded wallets; the model factory and repository re-check. Departure during persistence removes the unsent record. | controller, entity, `api_wallet_repo.dart` |
| R4 membership results unfenced | Actor + account-generation fence on add success/error/reload (a same-account refresh does **not** count as departure); confirmed add vs failed reload kept; lost response reported as uncertain, never auto-replayed. | `trip_controller.dart` |
| R5 stored numbers normalized on Web | Stored text is decoded with `ExactJson`; markers/fractions/exponents/unsafe values make the record **unreadable** (kept byte-for-byte, zero requests). Real localStorage + controller are exercised in the compiled-Web check. | entity, store, `transfer_operation_web_entry.dart` |

T04/FDI-030 (metadata allowlist, read-only balance) is unchanged.

## 4. Implemented main user journeys

| Journey | Implemented behaviour |
|---|---|
| Sign in / switch / logout | Accepted T01 lifecycle preserved; new controllers (payments, Event summaries, inbox mutations, savings, expense edit) are fenced by actor/generation and cleared on logout. |
| Home / Finance / Activity | Month summary, charts (expense-only, one analytics request, matching-month budget only), Activity utilization from the official monthly progress (not the filtered subtotal), distinct loading/error/stale states with read-only retry. |
| Wallets | Metadata edit, read-only balance, bank link shown **unavailable**, own-wallet transfer with recovery panel (unresolved / conflict / confirmed-cleanup / unreadable storage). |
| Expense create / edit / delete | Create with explicit provenance (`MANUAL` / `AI`); **edit** re-reads the current server record (and current splits for Events), keeps scope, one PUT; delete asks for confirmation and re-reads wallets/summaries (never adds a refund locally). Saved-but-refresh-failed shows a warning with a GET-only "Tải lại". |
| Event expense split | Explicit participant selection and EQUAL/MANUAL mode inside the **same** request; exact amounts must sum to the expense; deselected members leave no hidden amounts; editing shows the **current** shares and never silently re-splits all members. |
| Budgets | Personal and Event per-category limit editors (personal: full replacement list; Event: individual outcomes, retry only the rejected ones, positive amounts only). |
| Events | Authoritative spending summary per Event (the Event's own `groupBudgetId`), "unavailable" instead of zero; the local equal-share debt inference and local "settled" toggle are **removed**; real obligations from `/debts/mine`. |
| Own debts / payments | New debts page (own debts, receipts, receiving route), keyed payments with preview/confirm, direct member transfer (never counted as debt repayment), receipt lookup + explicit same-key recovery, third-installment rule (UX, backed by server). Reachable from Profile, the Event list and Event details. |
| Buddy | Typed Event-budget preview + explicit confirm (`success:false` is a visible rejection; `success:true` needs a real `eventId`, then the Event list is re-read); expense proposals open the ordinary reviewed form (marker persisted before the single POST); budget text uses an exact grammar and never defaults; planner has no hidden defaults; ratings/estimates are nullable and labelled as estimates. |
| Parser / OCR | Strict candidate decoding (a malformed row fails the whole reply); every candidate is kept in a per-row review list (saved / skipped / uncertain); image use is disclosed ("only for reading, not saved with the expense"). |
| Inbox | Fresh fetch on open and explicit refresh (coalesced, merged by id), read-failure state, actor-fenced mark-read, real-target routing (Event by `tripId`; `groupBudgetId` only through a confirmed association or an own debt; budget only if it is in the account; otherwise an honest unavailable screen). |

## 5. Final 32-FDI disposition matrix

"IMPL" = implemented offline in this assignment; "PRES" = accepted earlier, preserved (extended where noted); "CONT" = contained; "DEFER" = deferred by the plan. Tests are in `test/final_delivery_test.dart` (FD), `financial_mutation_safety_test.dart` (MS), `payment_flow_test.dart` (PF) unless noted.

| FDI | Status | Final evidence / scope |
|---|---|---|
| 001 | IMPL | Email / real-id member add; actor-fenced (MS R4 ×4). |
| 002 | PRES | Exact input validation reused by the new forms (split amounts, limits, savings, planner, payments). |
| 003 | IMPL | R1–R3/R5 + conditional store (MS P1 group). Backend-blocked residual: no owner-authorized actor+key outcome lookup when recovery cannot pass the pre-key checks → record stays unresolved with an explanation (never cleared as "failed"). |
| 004 | IMPL | `EventSummary` per Event (FD). Event Details already authoritative. |
| 005 | CONT | Local settlement stamps removed; status only from real payments (PF). |
| 006 / 007 / 024 | PRES | T01 lifecycle; extended to payments, summaries, inbox mutations (existing isolation suites green). |
| 008 | CONT | No income series; expense-only charts (FD, widget_test). |
| 009 | IMPL | Explicit participants + EQUAL/MANUAL (FD). |
| 010 | **PARTIAL (MVP subset)** | Own debts/history/payment/receipt/receiving route implemented (PF); **offsets DEFERRED** (not advertised); direct transfer never repays debt. |
| 011 | CONT + IMPL | Unsupported types never execute (isolation suite); reviewed expense + typed Event budget (FD). |
| 012 | IMPL | Confirmed action/expense re-reads affected current-account data once (FD refresh tests). |
| 013 / 028 | PRES | New endpoints/persistence use strict readers and exact tokens (FD, PF, compiled Web). |
| 014 | IMPL | Delete: confirmation, wallet GET exactly once, no local refund. |
| 015 | CONT | Local manual savings: account key only, no fallback id, ordered writes, failure shown, no digit sanitizers (FD). |
| 016 | CONT | OCR image disclosed as temporary extraction input. |
| 017 | IMPL | Half-open buckets (FD). |
| 018 | IMPL | Loading/error/empty/stale on Activity, Home, Finance, Events, Wallets, Budgets, Inbox (read-only retry). |
| 019 | IMPL | Inbox refresh on open/explicit (FD). |
| 020 | IMPL | Exact budget grammar, no 200000 / 800000 / group-size-4 fallback (FD). |
| 021 | IMPL | Personal + Event category-limit editors (FD). |
| 022 | DEFER | Templates untouched (dormant adapters intact). |
| 023 | IMPL | Nullable rating; "Ước tính (Buddy)" label (FD). |
| 025 | IMPL | Refresh warning + GET-only retry at all expense save/delete callers; existing budget save fix kept. |
| 026 | IMPL | `inputSource` MANUAL/AI through form → controller → repository (FD, event_expense_entry). |
| 027 | IMPL | Utilization from the official monthly figure. |
| 029 | CONT | Event description field removed. |
| 030 | PRES | Unchanged. |
| 031 | IMPL | All parser rows retained in a review list (FD). |
| 032 | IMPL | Real-target routing + honest fallback (FD). |

FDI-010 is **not** fully implemented (offsets excluded); the accepted MVP subset is listed above.

## 6. Changed-file summary

Full list: `docs/evidence/FDI/FINAL/changed-files.txt` (60 `lib/` files, 19 `test/` files counting modified and new; SHA-256 of every executed input is in `source-sha256-at-execution.txt`). New production files:
`lib/core/utils/{financial_refresh,write_outcome}.dart`, `lib/core/widgets/data_status_line.dart`, `lib/data/local/{transfer_operation_store,member_payment_store,savings_goal_store}.dart`, `lib/data/repos/api_payment_repo.dart`, `lib/domain/entities/{wallet_transfer_operation,expense_allocation,member_payment}.dart`, `lib/domain/repos/payment_repo.dart`, `lib/features/payments/…` (controller, `debts_page`, `payment_page`), `lib/features/budgets/presentation/widgets/category_limits_dialog.dart`, `lib/features/transactions/presentation/{pages/candidate_review_page,widgets/expense_split_selector}.dart`, `lib/features/notifications/presentation/notification_target.dart`.
New tests: `final_delivery_test.dart`, `payment_flow_test.dart`, `financial_mutation_safety_test.dart`, `web/transfer_operation_web_entry.dart`.
Untouched by design: `ApiClient`, `ExactJson`, `ApiFields`, FE-SEC files, backend, all earlier independent reports.

### Existing tests that were changed (and why — none weakened)
- Buddy tests now use the one directly executable type (`CREATE_EVENT_BUDGET`) with a complete typed payload (the old payloads would now be refused by design); `_transfer` helper loads wallets first and zero-request asserts count POSTs.
- Unknown-create semantics: `financial_boundary_closure_test` (F4) and `financial_response_boundary_test` (R1) previously asserted that a later GET releases the barrier; the plan forbids that, so they now assert the barrier **survives** reads and is released only by acknowledgement. `event_expense_entry_test` fixture throws a 4xx (definitive) instead of a generic exception.
- `financial_boundary_test`: a zero Event category limit is now refused locally (plan P3.6, backend rejects zero).
- `widget_test`: chart fixture uses `budget` instead of the removed `income`; the profile theme-toggle scroll offset accounts for the new "Khoản nợ của tôi" tile.
- Interface fakes gained the new repository methods.

## 7. Actual test and analysis results

Evidence root: `docs/evidence/FDI/FINAL/` (commands, resolved test-file list, SHA-256 of all 79 executed `lib/`+`test/` inputs, raw stdout/stderr, direct exit statuses, Web build identity, before/after `git status`, post-run hash recheck `mismatches=0`). Run window 2026-12-01 15:00:37–15:01:47 UTC. Everything was executed against the final source; the 79 hashes were re-verified after the run.

| Check | Command (see `commands.txt`) | Actual result | Direct exit |
|---|---|---|---|
| Consolidated native regression | `flutter test --no-pub --reporter expanded <31 test files>` (every `test/*_test.dart` except `test/live`) | **660 passed, 2 failed** | 1 |
| Static analysis | `flutter analyze --no-pub` (whole project) | **No issues found** | 0 |
| Compiled-Web boundary check | `flutter build web --no-pub --no-web-resources-cdn -t test/web/transfer_operation_web_entry.dart`, local `python -m http.server`, `test/web/run_exact_number_web.js` | **Build exit 0; 17/17 PASS**, `foreignRequests=[]`, `pageErrors=[]`, `RUNNER VERDICT: PASS`; generated `main.dart.js` SHA-256 `c5ac1537…2369` | build 0 / run 0 |

**The 2 native failures are the pre-existing baseline failures, re-measured at HEAD `6571d3b` in a clean worktree during this assignment** (`baseline-head-failures.txt`): `persistent_header_test` "fixed header + single scroll region Personal Finance" and `unit_test` "GetDashboardSummary calculates totals for demo user". Neither is caused by, or hidden by, this work; no assertion was weakened to obtain the count. No other test fails.

What the Web run covers (real Flutter Web in Chrome, real localStorage): transfer-operation keys/exact round trip/ordered store; adversarial raw stored tokens (`1e3`, `40000.0`, `9007199254740990.5`, `9007199254740992`, fractional ids, same-wallet) through the **actual store and controller recovery, observing zero transfer POSTs** and byte-identical stored text; valid max-safe record restored without a POST and recovered with the identical key/body once; the same raw-token guards for the **payment store** and **savings store**; and the exact decoder rejecting exponent/fractional/unsafe tokens in **AI parser** rows and the **analytics trend**. Earlier accepted Batch 02 precision evidence (ExactJson/ApiClient/ApiFields, 24/24) is reused, not repeated — those sources are untouched.

New/extended regression suites (all inside the 660): `final_delivery_test.dart` 47 (half-open buckets, one-request trend + malformed tokens, unknown-create barriers, saved-but-stale refresh with zero writes, Event summaries, explicit allocation/deselection/payloads/edit-one-PUT, category limits, savings store, exact budget grammar, parser strictness and retained candidates, typed Event budget, reviewed expense markers, nullable rating, inbox/targets, narrow-phone layout), `financial_mutation_safety_test.dart` 47 (T03/T04/T05 + P1 counterexamples R1–R5, held restoration, failed removal, late conflict save, foreign owner, late membership success/error), `payment_flow_test.dart` 28, plus the updated Buddy/transfer/boundary suites.

**First attempt, kept for transparency** (`first-attempt/`): the first final run had one Web failure and 2 analyzer findings, both defects in *my new test code* (a check created its sentinel record under the wrong user id; an unused import) plus a wrong expected count (18 vs 17 checks). They were corrected and the **whole** run (tests, analyze, Web build/run, hashes) was repeated on the corrected source; only the second run is cited above.

Not run (by design): live backend, a browser run of the application itself, full-screen visual/screenshot certification, mutation testing (the plan discourages repeating it).

## 8. Working-tree status

Branch `refactor/duy/theme`, HEAD unchanged (`6571d3b`). Dirty tree = Batch 03 delta + this delivery (60 `lib/` and 19 `test/` files changed or new, plus docs/evidence). `git status` before/after the run: `docs/evidence/FDI/FINAL/status-at-run-*.txt`. No commit, push, backend, Docker or database operation was performed. `docs/FDI-BATCH-03-INDEPENDENT-REVIEW-REPORT.md` and all earlier reviewer evidence are byte-untouched.

## 9. Not covered / known limitations (honest)

- **No live backend, no browser run of the full app.** Replay, receiving-route, payment and Buddy behaviours rest on backend source/contracts. Visual checks are widget tests (320 dp with text ×1.5, the existing multi-width header suite); there is no screenshot certification and the 430 dp shell was not re-measured.
- **Unresolved own-wallet transfers/payments with a permanently rejected recovery cannot be dismissed** (clearing would treat uncertainty as proof of failure — an owner decision). Transfers are blocked while one is unresolved; wallet viewing and other journeys are not.
- One unresolved transfer per account; storage is browser/device local (no encryption, no cross-tab coordination).
- Event Details does not auto-reload after an expense **edit** made from Activity (it reloads when opened).
- `AiExpenseSheet` is dormant (not reachable from any route); it still saves without provenance if ever re-enabled.
- Event category-limit retry sends only rejected items, but an uncertain (timeout) item is retried as "rejected" only on the user's explicit request.
- Offsets, templates, SAVE_PLAN, bank link/sync, standalone GroupBudget UI, historical income, image attachment storage, synced savings, Event description: **deferred / unavailable and not advertised as working.**
- Group notifications whose `groupBudgetId` has no confirmed association open an "unavailable" screen (no guessed Event).
- Pre-existing baseline failures at HEAD (re-run in a clean worktree): `persistent_header_test` "Personal Finance" and `unit_test` "GetDashboardSummary … demo user" — see `baseline-head-failures.txt`.

## 10. Remaining critical blockers

None for the offline MVP. Backend-dependent limits that are **not** blockers (contained): the missing authoritative own-wallet outcome lookup, missing exactly-once lookup for non-idempotent creates, direct AI execute-action with chosen category/date/splits (replaced by the reviewed form). Runtime conditions to confirm before enabling live Buddy: deployed `budgetbuddy.ai.agent-auto-write=false`; AI credentials, microphone/image picker and push (FCM) availability.

## 11. Practical integration smoke-test checklist (needs an assigned isolated runtime; currently NOT RUN)

1. Sign in/out, switch A→B; confirm no visible cache or pending callback crosses actors.
2. Two wallets: metadata edit leaves the balance unchanged; one transfer; one controlled lost-response with same-key recovery → one net movement (compare before/after wallets).
3. Create, edit and delete a wallet-funded expense (check amount/date/provenance and balance); set monthly and category budgets; compare Home/Activity/Finance.
4. Create an Event, add a real account by email, create an explicit-subset/manual split expense, compare the Event ledger with `/debts/mine`; pay a debt, recover a lost response with the same key (one receipt); check receiving-route stale consent and a former member's own-debt access.
5. Review/save one Buddy expense and confirm one Event-budget action; verify forbidden actions are unavailable; open the inbox after a new notification and follow its real target (mark AI/mic/image/push paths unverified if unavailable).

Do not repeat a financial POST automatically after a test failure; inspect the retained intent/receipt first.

## 12. Pre-checkpoint verification (code review only, no re-run)

1. **Unknown-create acknowledgement:** `acknowledgeUnknown*` only clears the barrier and permits a NEW, separately reviewed submission; it records no claim of non-execution and no automatic retry exists. No screen currently calls it, so the barrier stays armed until sign-out (safe; a usability limitation). No change made.
2. **Event category limits:** each category is its own PUT (absolute value) or DELETE; failures are reported as "rejected or outcome unknown" and only failed items are re-sent on explicit request. Retrying an absolute PUT or a DELETE cannot double-apply; a repeated DELETE may answer 404 and show as failed. No unsafe behaviour found; no change made.

The local checkpoint commit that follows is an offline implementation checkpoint, not independent or release acceptance.
