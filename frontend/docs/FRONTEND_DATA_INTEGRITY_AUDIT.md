# Frontend Data Integrity Audit — Budget&Buddy

Audit date: **2026-12-01 (Asia/Saigon)**. Read-only source audit of `D:\HCMUT\K261\dath-cnpm\ass\fe`. **No implementation performed.**

## A. Executive Summary

**Assessment: backend adapters exist, but the frontend is not ready for acceptance of real financial workflows.** Default startup selects API repositories, not mock repositories. Nevertheless, reachable API-mode screens fabricate member identity, misparse transfer amounts, omit transfer idempotency, calculate obligations from an incomplete ledger, and offer a local-only settlement success badge. Wallet metadata updates are incompatible with the backend's balance ownership rule.

There are **32 confirmed source findings: 3 P0, 11 P1, 17 P2 and 1 P3**. “CONFIRMED” means a traced source path, **not** a reproduced runtime incident. Each reproduction below is a proposed verification scenario; none was executed. Conditional consequences such as a generated member ID colliding with a real account, a transfer committing before timeout, or a cookie-only session are explicitly conditional.

| Severity | Count | Acceptance consequence |
|---|---:|---|
| P0 — Critical | 3 | Block affected financial operations: unintended membership, changed amount, duplicate transfer risk |
| P1 — High | 11 | Block acceptance of the affected core integration until corrected |
| P2 — Medium | 17 | Require scoped correction or an explicit release limitation |
| P3 — Low | 1 | Remove a fabricated recommendation rating |

One primary classification is counted per finding; consequences may cross categories.

| Category | Count |
|---|---:|
| FABRICATED | 2 |
| PAYLOAD | 8 |
| BINDING | 5 |
| MOCK | 1 |
| STATE | 7 |
| HARDCODED | 1 |
| INTEGRATION | 5 |
| FALLBACK | 3 |

Highest-priority findings:

- **FDI-001:** a timestamp-derived account ID is sent to the real Add Member API; the entered email is ignored.
- **FDI-002/003:** transfer text can be rewritten into another amount, and transfers have no stable request key/recovery.
- **FDI-004/005/010:** the event list infers debts from personal expenses, offers simulated completion, and lacks real debt/payment/receipt workflows.
- **FDI-006/007/024:** account state is not consistently isolated or cleared; cookie-only logout skips server logout.
- **FDI-009/011/028/030:** allocation consent, AI action validation/recovery, exact money bounds and wallet metadata payloads are incomplete.

Not ready for full backend acceptance: event member creation; own-wallet transfers; wallet metadata/default-wallet changes; participant/manual expense allocation; member payments, debts, receipts and offsets; AI writes and plan recovery; historical income charts; account-switch/cache isolation. Personal expense creation does use the user-selected date and API category, but provenance, attachment expectations and financial precision still need work. Savings and templates have explicitly documented integration gaps below.

### Recorded starting Git state and review boundary

- Branch: `refactor/duy/theme`
- HEAD: `1e6cc149013e854716e925494ea315273800520a`
- Starting working tree:

```text
 M lib/core/constants/api_constants.dart
 M lib/core/services/api_client.dart
?? .claude/
?? docs/FE-SEC-02-INTEGRATION-REPORT.md
?? docs/FE_SEC_01_IMPLEMENTATION_REPORT.md
?? docs/backend-reference/
?? test/api_client_session_test.dart
?? test/live/
```

Git warned that the sandbox could not read `C:\Users\Duy/.config/git/ignore`; the displayed status is the observed output, not proof of all global-ignore behavior. No Git configuration, index, branch or source was modified.

The review covers **123 Dart files under lib/** through inventory, runtime dependency mapping, suspicious-pattern searches and targeted end-to-end source traces. It includes all feature families, repository interfaces/implementations, domain models/use cases, shared services and financial widgets. It does not claim line-by-line behavioral proof of every rendering/animation branch. A baseline captured SHA-256 for **179 Dart/Markdown/pubspec files** before the detailed review; end comparisons and limitations are in section F.

Reference priority:

1. Current source and runtime wiring, including the already-dirty API client/constants.
2. `docs/backend-reference/FRONTEND-BACKEND-CONTRACT.md` (“main contract” below) and `FRONTEND-FINANCIAL-ACTION-CONTRACT.md` (“financial contract” below).
3. Selective read-only backend source under `D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend\src\main\java\com\budgetbuddy\` (“backend” below).
4. Historical `plans/budget-buddy.md`, `plans/PROGRESS.md` and `plans/NEXT_SESSION.md` for intended features only. Their prototype/completion labels are not current runtime evidence.

The adjacent backend branch/HEAD were read as `feat/ai-interface` / `d4f2b2b8b17278c67c02e9d575343f2757f45409`, matching the checkpoint named by `docs/backend-reference/README.md`. Read-only Git used a command-scoped safe-directory option after the sandbox ownership check; no persistent config was changed. The adjacent backend's uncommitted state and live deployment were not certified.

## B. Feature Coverage Matrix

Statuses describe source-level integration completeness, **not live acceptance**. FULLY INTEGRATED, where used, is limited to the named read path. No live feature was validated in this audit.

| Feature | Data Source | API Integration | Mock Usage | Data Integrity | Status |
|---|---|---|---|---|---|
| Login/register/session restoration | ApiAuthRepo + ApiClient; actor from /auth/me or login response | Login/register/me; CSRF and browser/native session support in dirty client | Explicit USE_MOCK build switches auth; normal Demo button uses shared backend demo credentials | Credential generation guard exists; cookie-only logout and cache isolation gaps | PARTIALLY INTEGRATED |
| Profile/preferences/currency | AuthController/User; PUT user profile | Profile update connected | No normal mock fallback; malformed 2xx fallback uses submitted User | Update fallback; USD preference does not imply currency conversion | PARTIALLY INTEGRATED |
| Biometric login affordance | LocalAuthentication | Local device check only; message still requests account login | None | Does not mint a backend identity; backend biometric session binding absent | NOT INTEGRATED |
| Category read/selection | ApiCategoryRepo → CategoryController | GET categories; strict category ID/type checks; active filter | Static default categories are confined to mock/parser references | Real IDs in new form; malformed rows filtered; no invented ID in its selection path | FULLY INTEGRATED |
| Category create/update/delete | No runtime mutation adapter/form | Backend CRUD exists, frontend interface only reads | None | Missing management workflow | NOT INTEGRATED |
| Manual personal expenses | Form → TransactionController → ApiTransactionRepo | POST + GET + delete connected; UI edit flow not found despite repo update method | Normal startup uses API | Selected date preserved; precision/provenance/receipt gaps | PARTIALLY INTEGRATED |
| Image/text/voice extraction | ApiAiParserService; speech transcript/image bytes | /expenses/parse and /parse-image; draft then reviewed POST | MockAiParserService not wired by normal or USE_MOCK startup | New flow takes candidates.first only; errors generic; multiple parsed rows not offered as a batch | PARTIALLY INTEGRATED |
| Legacy AI/add expense sheets | AiExpenseSheet → AddTransactionSheet | Existing API-capable code, no external production entry caller found | Injected parser possible | Dormant path; no runtime acceptance inferred | UNVERIFIED |
| Activity/search/filter/bookmarks | Real transaction list; local filters/bookmark Set | GET and DELETE; update adapter unused by UI | No seeded chart input | Budget-period mismatch; wallet refund refresh missing; bookmarks session-local | PARTIALLY INTEGRATED |
| Home/dashboard | Transaction/budget use cases + wallet/trip providers | Monthly lists/summary calls; analytics constant is unused | Hardcoded income bars reach API mode | Expense data real; income/budget semantics and weekly boundary wrong | PARTIALLY INTEGRATED |
| Personal finance/charts | Shared dashboard/budget/wallet state | Reuses real APIs | Synthesized income and repeated current limit/balance | Error/empty conflation; history not authoritative inflow | PARTIALLY INTEGRATED |
| Personal budgets | ApiBudgetRepo/BudgetController | GET/list/month/POST/PUT | Mock only when selected explicitly | Total limit editable; category editor absent; write/refresh outcome conflated | PARTIALLY INTEGRATED |
| Savings goal | User-entered SharedPreferences record per user key | No backend endpoint/adapter | Manual values, not demo fallback | Device-local plan; no verified accumulated funds | NOT INTEGRATED |
| Wallet list/create/archive | ApiWalletRepo → WalletController | GET/POST/DELETE connected | MockWalletRepo only in demo wiring | Amount validation/account-cache gaps; backend archive constraints remain authoritative | PARTIALLY INTEGRATED |
| Wallet metadata/default destination | Same Wallet serializer for POST and PUT | PUT exists but always sends prohibited balance | Demo implementation can accept edits production rejects | All metadata PUTs conflict with backend rule | PARTIALLY INTEGRATED |
| Own-wallet transfer | Source/destination dropdowns → /wallets/transfer | Real POST | No normal mock fallback | Missing key, exact parsing/bounds/recovery | PARTIALLY INTEGRATED |
| External wallet sync | Real /wallets/{id}/sync call | Backend explicitly reports unavailable | Demo repo simulates sync | No evidence of external bank integration; UI still offers link/sync controls | NOT INTEGRATED |
| Event list/create/archive/limit | ApiTripRepo/TripController | /trips alias and budget endpoints | MockTripRepo in explicit demo | Metadata mostly API-backed; list spending partial; description lost | PARTIALLY INTEGRATED |
| Event member add/remove | Dialog → TripController → ApiTripRepo | Real membership POST/DELETE | Add dialog generates simulated ID even in API mode | Incorrect target identity and optimistic local name | PARTIALLY INTEGRATED |
| Event detail ledger/member contributions | EventWorkspaceController + event-wide transactions/member summaries | Dedicated authoritative GETs | Explicit session-local demo fallback when repo returns null | Better ownership than event list; unknown header values can look numeric while loading | PARTIALLY INTEGRATED |
| Event allocation/splits/category limits | Backend defaults plus unused adapter methods | tripId sent; no participant/split mutation model; category methods unused | Event-list equal-share estimate not authoritative | Consent and configuration missing | PARTIALLY INTEGRATED |
| Debts/member payments/offsets/receipts/former-member recovery | No corresponding repo/models/routes | Backend contracts exist, new frontend paths absent | Local “settled” toggle is runtime simulation | Financial completion cannot be established | NOT INTEGRATED |
| Standalone group budgets | No group-budget module | Backend public finance capability remains OFF | None | Do not enable as a workaround; preserve separate event/group IDs | NOT INTEGRATED |
| Templates | ApiTemplateRepo/TemplateController, dormant editor | API requests run; no reachable selection/list/editor | MockTemplateRepo only in explicit demo | Fetched results unused by runtime forms | PARTIALLY INTEGRATED |
| Notifications/history/read state | API + foreground FCM data | GET/count/PATCH wired | MockNotificationRepo in demo only | Load-once history; errors can look empty; actual FCM delivery unverified | PARTIALLY INTEGRATED |
| Notification destination binding | Real IDs in notification payload | App route dispatch receives IDs | None | /home ignores tab=budgets/budgetId; /trips ignores tripId/groupBudgetId, so specific target not bound | PARTIALLY INTEGRATED |
| Push lifecycle | Firebase + backend subscription API | Real registration/logout lifecycle code | Test hooks isolated | Ownership 409 not disabled; browser SW/token association and cross-account delivery unverified | UNVERIFIED |
| Buddy chat/recommendations | ApiBuddyRepo + per-user disk cache | Real chat/recommend endpoint calls | Static greeting/options are UI; missing rating invented | Cross-account retained history; hidden budget defaults | PARTIALLY INTEGRATED |
| Buddy writes/daily plans | Raw proposedAction → execute-action | POST exists, no complete type-specific consent/receipt/recovery UI | Success body checked; no fake successful API response introduced here | Raw proposals and stale financial state; plan detail/list workflow absent | PARTIALLY INTEGRATED |
| Account closure/owner transfer | No frontend route/adapter | Backend contracts exist | None | Lifecycle/recovery workflows missing | NOT INTEGRATED |
| Explicit mock build and material preview | MockData/mock repos; preview samples | USE_MOCK intentionally bypasses main repos, but parser/Buddy remain API-backed | Seed users/budgets/wallets/trips and preview examples | Development/demo mode; not proof of full offline isolation or current release configuration | MOCK-DRIVEN |

Parser candidate loss and notification destination binding are documented individually in FDI-031/032. Missing management/closure/owner-transfer capabilities in the matrix are readiness boundaries; this report does not assert every backend feature is an approved frontend MVP requirement.

## C. Detailed Findings

All findings below are **CONFIRMED by source tracing**. Financial consequences remain conditional on the stated trigger. Severity gates apply to the affected feature, not an instruction to modify any code. Exact frontend locations are relative to this report's directory. “Backend” paths expand under the Java source root recorded in section A. Contract line references refer to the files under `docs/backend-reference/`.

### FDI-001 — Clock-generated member ID reaches the production membership API

**P0 · FABRICATED · CONFIRMED**  
**Feature / location / function:** lib/features/trips/presentation/widgets/add_trip_member_dialog.dart:33–43 (_submit); lib/features/trips/presentation/pages/trip_detail_page.dart:678–695 (_showAddMember); lib/features/trips/presentation/controllers/trip_controller.dart:210–221 (addMember); lib/data/repos/api_trip_repo.dart:230–237 (addMember)

```dart
userId: DateTime.now().millisecondsSinceEpoch % 1000000 + 100,
name: _nameCtrl.text.trim(),
email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
// API adapter:
body: {'userId': member.userId},
```

- **Current behavior:** The production Event Details screen opens a dialog labelled simulated, but submits its result through the real repository. The entered email is discarded. After success the controller appends the locally entered name instead of fetching the canonical member.
- **Actual data origin:** Device clock for identity; user-entered name/email for local display.
- **Expected authoritative source:** A real account resolved by email or a selected backend user ID; canonical membership response for identity and role.
- **User-visible/business impact:** Usually adds nobody because the generated account does not exist; if the generated ID matches an existing account, adds an unintended person to the financial group. The collision outcome is a conditional risk, not an observed incident.
- **Recommended correction (not implemented):** Collect a real email or selected account, submit the supported email/ID field without fabrication, and reload canonical members after success. A simulation label does not isolate this API call.
- **Contract/endpoint and dependencies:** POST /trips/{id}/members; financial contract:156–157. Backend event/dto/AddMemberRequest.java:3–32; TripService.java:322–335 resolves ID/email and checks agreement.
- **Reproduction / acceptance scenario (NOT RUN):** Open an API-backed event, enter a known member email and a name, submit; inspect the request and compare its userId with the intended account.

| API Field | Current Source | Expected Source | Risk |
|---|---|---|---|
| userId | clock modulo value | resolved account ID, or omit when using email | wrong member |
| email | collected then omitted | actual entered email when resolving by email | intended identity ignored |
| display name | optimistic local text | returned/refetched account name | masks wrong identity |


### FDI-002 — Wallet amount parsing rewrites invalid input into a different financial amount

**P0 · PAYLOAD · CONFIRMED**  
**Feature / location / function:** lib/features/wallets/presentation/pages/wallets_page.dart:155–162,199–217 (_showWalletDialog),348–381 (_showTransferDialog)

```dart
int.tryParse(balanceCtrl.text.replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;
int.tryParse(amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
```

- **Current behavior:** Wallet fields accept unrestricted text. Before create/transfer, characters are removed rather than validating the original input. Transfer input 40000.9 becomes 400009; -500 becomes 500. Invalid opening balance text becomes zero.
- **Actual data origin:** Sanitized text with a silent fallback, rather than the exact amount entered.
- **Expected authoritative source:** Plain digits with surrounding whitespace, validated before any financial mutation; explicit user choice of zero for an opening balance.
- **User-visible/business impact:** A valid integer request can move a materially different amount. Backend whole-VND validation cannot detect that the frontend changed the user's text.
- **Recommended correction (not implemented):** Reject signs, decimals, suffixes, grouping punctuation and arbitrary text; retain invalid input with a validation message. Confirm the exact parsed amount and wallets before submission.
- **Contract/endpoint and dependencies:** Main contract:362–379 (exact VND); POST /wallets and /wallets/transfer.
- **Reproduction / acceptance scenario (NOT RUN):** Paste 40000.9, -500, and abc into the transfer/opening-balance dialogs; verify each is rejected without a request.

| API Field | Current Source | Expected Source | Risk |
|---|---|---|---|
| amount | all nondigits stripped | validated exact user amount | 40000.9 becomes 400009 |
| balance | stripped text; parse failure → 0 | validated opening balance | invalid input creates zero balance |


### FDI-003 — Own-wallet transfers have no idempotency key or uncertain-result recovery

**P0 · PAYLOAD · CONFIRMED**  
**Feature / location / function:** lib/data/repos/api_wallet_repo.dart:71–85 (transfer); lib/features/wallets/presentation/controllers/wallet_controller.dart:90–109 (transfer); lib/features/wallets/presentation/pages/wallets_page.dart:371–384 (_showTransferDialog)

```dart
body: {
  'fromWalletId': fromWalletId,
  'toWalletId': toWalletId,
  'amount': amount,
},
```

- **Current behavior:** Each transfer POST omits idempotencyKey. The controller turns any exception, including a lost response after commit, into false. A subsequent user attempt is another unkeyed transfer; no pending operation or immutable retry body is retained.
- **Actual data origin:** Current dialog source/destination/amount only.
- **Expected authoritative source:** One operation key bound to the confirmed body, reused for an uncertain retry; distinguish unknown outcome from definitive rejection.
- **User-visible/business impact:** One intended movement can debit/credit twice when the first request commits but times out. This is a source-confirmed missing safeguard, not a demonstrated duplicate transfer.
- **Recommended correction (not implemented):** Add operation-scoped key/body retention and an explicit uncertain-result flow. Do not use the member-transfer receipt lookup for this endpoint. Prevent overlapping duplicate submissions.
- **Contract/endpoint and dependencies:** Main contract:167–170; financial contract:23–39,203–208. Backend wallet/dto/WalletTransferRequest.java:17–19 supports the optional key.
- **Reproduction / acceptance scenario (NOT RUN):** Using an isolated future harness, commit a transfer while dropping its response; retry the same operation and assert one balance movement.

| API Field | Current Source | Expected Source | Risk |
|---|---|---|---|
| idempotencyKey | omitted | stable UUID for this operation and retries | duplicate movement |
| amount/fromWalletId/toWalletId | new dialog state on each attempt | frozen confirmed body during uncertainty | retry may become a different operation |


### FDI-004 — Event-list spending and debts use a personal ledger and inferred equal shares

**P1 · BINDING · CONFIRMED**  
**Feature / location / function:** lib/features/trips/presentation/pages/trips_page.dart:86–125 (build),449–464 (_TactileSettlementLedgerState.build); lib/features/trips/presentation/pages/trip_detail_page.dart:75–79,243–248,306–325

```dart
final eventTxs = txCtrl.allTransactions.where((tx) => tx.tripId == trip.id).toList();
final fairShare = (eventSpent / trip.members.length).round();
final net = userPaid - fairShare;
```

- **Current behavior:** Event cards total the current actor's global transaction list. Settlement amounts divide that partial total by current membership and treat paid-minus-share as money payable/receivable. Event Details independently fetches event-wide transactions and outstanding obligations.
- **Actual data origin:** Personal /transactions results and current member count, with client equal-share assumptions.
- **Expected authoritative source:** Authorized event-wide ledger for event spending; backend outstandingPayable/outstandingReceivable or debt records for remaining obligations.
- **User-visible/business impact:** Undercounts other members' spending, ignores chosen participants/manual allocations, historical membership, payments and offsets. Can show debt after settlement and contradict Event Details.
- **Recommended correction (not implemented):** Use the existing authoritative event/group APIs and preserve separate spending, allocation and outstanding-debt concepts. Do not infer debts from netBalance or current membership.
- **Contract/endpoint and dependencies:** GET /events/{id}/transactions, /members/summary and /debts; main contract:138,173–182,433–435; financial contract:47–58.
- **Reproduction / acceptance scenario (NOT RUN):** Compare the event list and detail after another member pays an expense, after a manual split, and after a payment/offset. No runtime comparison was performed.


### FDI-005 — Settlement confirmation is only a local visual toggle

**P1 · MOCK · CONFIRMED**  
**Feature / location / function:** lib/features/trips/presentation/pages/trips_page.dart:444–445,587–621 (_TactileSettlementLedgerState)

```dart
final Set<int> _settledTripIds = {};
onTap: () {
  setState(() { _settledTripIds.add(r.$1); });
}
// Selected state text: 'Đã tất toán'
```

- **Current behavior:** Clicking Confirm toggles a Set entry and displays 'Đã tất toán'. No repository, debt API, payment, offset or receipt is involved; the totals are unchanged and the mark disappears when state is recreated.
- **Actual data origin:** Widget-local memory.
- **Expected authoritative source:** Confirmed backend obligation/receipt or proposal state.
- **User-visible/business impact:** Claims completion of a financial obligation without changing it; users may stop paying based on the badge.
- **Recommended correction (not implemented):** Remove the success claim until an authorized settlement flow confirms a backend result. Bind completion to debt/payment state; do not reactivate the blocked legacy /settle route.
- **Contract/endpoint and dependencies:** Main contract:145; financial contract:60–129. Related: FDI-004 and FDI-010.
- **Reproduction / acceptance scenario (NOT RUN):** Click Confirm on a settlement row, then recreate the page and inspect network activity; expect no completion without a backend result.


### FDI-006 — Buddy chat and asynchronous persistence cross account boundaries

**P1 · STATE · CONFIRMED**  
**Feature / location / function:** lib/app.dart:162–165,252–287; lib/features/ai_buddy/presentation/controllers/buddy_controller.dart:45,57–63,156–203,248–285,288–317

```dart
int get _userId => _getUserId() ?? 1;
if (_isInitialized) return;
await prefs.setString('buddy_session_user_$_userId', jsonEncode(data));
```

- **Current behavior:** One application-lifetime BuddyController retains messages and _isInitialized across logout/login. The auth listener never clears it. Disk saves compute the current user after awaits, so A's retained conversation can be saved under B's key. initSession then skips loading B's own history.
- **Actual data origin:** Old in-memory conversation plus a dynamically evaluated current-user callback.
- **Expected authoritative source:** Captured authenticated identity and generation for each chat/cache operation; isolated memory and persistence per account.
- **User-visible/business impact:** Displays and can transmit account A's chat/history under B's authenticated request; stale actions remain available. ApiClient's HTTP generation guard does not clear this retained controller state.
- **Recommended correction (not implemented):** Clear/switch Buddy state on auth transition; capture actor before async work, reject stale completions, and never default identity to 1. Keep any uncertain financial operation isolated by actor.
- **Contract/endpoint and dependencies:** Main contract:75–79; financial contract:177. Related: FDI-007, FDI-011.
- **Reproduction / acceptance scenario (NOT RUN):** Open chat as A, log out and log in as B without restarting the app; inspect messages and B's history key. Repeat while A's chat is in flight.

| API Field | Current Source | Expected Source | Risk |
|---|---|---|---|
| userId/history | current callback plus retained A messages | same captured actor/session | cross-account history |
| cache key | _userId after asynchronous storage acquisition | captured owner of saved conversation | A history written into B cache |


### FDI-007 — Shared financial caches survive logout and have no controller-level stale-load guard

**P1 · STATE · CONFIRMED**  
**Feature / location / function:** lib/app.dart:264–287,338–353; lib/features/wallets/presentation/controllers/wallet_controller.dart:11–39; lib/features/dashboard/presentation/controllers/dashboard_controller.dart:12–38; lib/features/budgets/presentation/controllers/budget_controller.dart:14–54; lib/features/transactions/presentation/controllers/transaction_controller.dart:22–60; lib/features/templates/presentation/controllers/template_controller.dart:10–32

```dart
// Logout clears categories, trips, notifications only.
_wallets = await _repo.getWallets(userId);
_allTransactions = await _getTransactions(userId);
```

- **Current behavior:** Wallet, template, dashboard, transaction and budget providers outlive routes. Logout clears none of them; loads retain old values while fetching and on failure. They have no actor/generation checks or ordering guard for same-session loads.
- **Actual data origin:** Previous account/cache or older GET results.
- **Expected authoritative source:** Account-scoped state cleared on logout/switch; responses applied only to the active identity and current request revision.
- **User-visible/business impact:** B can see A's balances/summary or old expense lists during loading/failure. A same-account GET begun before a mutation can later overwrite its updated list. HTTP credential generations reduce some races but do not remove retained state or order same-generation reads.
- **Recommended correction (not implemented):** Add clear/switch behavior and identity/request guards to existing controllers; clear visible data immediately and invalidate older reads after writes.
- **Contract/endpoint and dependencies:** Main contract:75–79,306–317. CategoryController:34–67,95–103 already demonstrates a bounded load guard. Related: FDI-006.
- **Reproduction / acceptance scenario (NOT RUN):** Log in as B after A, delay/fail B's GETs, and inspect all tabs. Separately resolve a pre-create GET after the create response.


### FDI-008 — Income charts substitute budget or wallet balance, including an invented 5,000,000 VND history

**P1 · HARDCODED · CONFIRMED**  
**Feature / location / function:** lib/features/dashboard/presentation/pages/dashboard_page.dart:359–381; lib/features/finance/presentation/pages/personal_finance_page.dart:233–255,416–450; lib/core/widgets/finance_chart_panel.dart:10–18,130–133

```dart
final refBudget = (budgetLimit ?? 5000000).toDouble();
PeriodBarPoint(income: refBudget, expense: exp, label: 'T$monthNum');
final weeklyCap = ((budgetLimit ?? 5000000) / 4).roundToDouble();
```

- **Current behavior:** Every historical month gets the selected/current budget as income; without a budget Home inserts 5,000,000. Finance substitutes today's wallet balance. Weekly income is that value divided by four even when the month has five buckets. Chart tooltips call the series 'Thu'.
- **Actual data origin:** Current limit/balance or literal 5,000,000, repeated across periods.
- **Expected authoritative source:** A supported authoritative inflow series; alternatively explicitly labelled budget comparisons using each period's real budget.
- **User-visible/business impact:** Fabricates historical income and trends in API mode; budget and balance are financially different from inflow.
- **Recommended correction (not implemented):** Use the existing analytics contract for supported metrics. If income has no contract, remove that claimed series or label a truthful budget comparison; do not synthesize history.
- **Contract/endpoint and dependencies:** Main contract:173–182; GET /transactions/analytics. Related: FDI-017.
- **Reproduction / acceptance scenario (NOT RUN):** Use an account with no budget and zero inflows; Home still builds positive income bars. Change this month's budget and inspect all six historical income values.


### FDI-009 — Event expenses silently allocate across all active members without participant consent

**P1 · PAYLOAD · CONFIRMED**  
**Feature / location / function:** lib/features/transactions/presentation/pages/record_expense_page.dart:603–614; lib/features/transactions/presentation/controllers/transaction_controller.dart:63–92; lib/data/repos/api_transaction_repo.dart:160–178; lib/domain/entities/transaction.dart:1–29

```dart
tripId: _lockedTripId ?? _tripId,
paidByUserId: (_lockedTripId ?? _tripId) != null ? user.id : null,
// Transaction model/payload has no splitMode, participantUserIds or splitAmounts.
```

- **Current behavior:** An event can be selected, but there is no participant/mode/amount selection in the submitted model. The current backend defaults an omitted selection to all active members and equal splitting.
- **Actual data origin:** Event ID plus backend defaults, rather than an explicit allocation reviewed by the user.
- **Expected authoritative source:** Chosen active participant IDs and EQUAL/MANUAL mode; exact manual shares where selected.
- **User-visible/business impact:** Creates obligations for members who may not have participated; cannot express the financial contract's subset or manual split.
- **Recommended correction (not implemented):** Expose the existing allocation choices and submit them atomically with the expense. Preserve valid IDs and discard deselected amounts.
- **Contract/endpoint and dependencies:** Financial contract:131–144; backend event/EventExpenseAllocationService.java:57–92 (especially 78–86); TransactionService.java:208–210.
- **Reproduction / acceptance scenario (NOT RUN):** Create an event expense intended for two of three members; inspect that no participant fields exist and the backend default includes all three.

| API Field | Current Source | Expected Source | Risk |
|---|---|---|---|
| participantUserIds | omitted | user-selected active account IDs | unselected members charged |
| splitMode | omitted → backend EQUAL | reviewed EQUAL/MANUAL | implicit allocation |
| splitAmounts | not modelled | exact shares for MANUAL | manual allocation impossible |


### FDI-010 — Real member payment, debt recovery, receipts and offset workflows are absent

**P1 · INTEGRATION · CONFIRMED**  
**Feature / location / function:** lib/core/constants/api_constants.dart:42–76; lib/app.dart:371–419 (_onGenerateRoute); lib/domain/repos/trip_repo.dart:1–33; lib/features/trips/presentation/pages/trips_page.dart:359–395

```dart
static String eventSettle(int id) => '$baseUrl/events/$id/settle';
// Routes expose trips and wallets; no debt/payment/receipt route.
```

- **Current behavior:** The repository/route inventory has no implementation for /debts/mine, member transfers, debt payments, receiving-wallet selection, receipts or offset proposals. The settlement 'View all' link opens the first trip. Own-wallet transfer is a different operation.
- **Actual data origin:** Personal transaction estimates and event summaries, with no debt/payment state.
- **Expected authoritative source:** The existing financial APIs, including former-member access independent of active event lists.
- **User-visible/business impact:** Users cannot actually settle or recover prior obligations, inspect receipts, or act on proposals. API-backed event CRUD is not complete financial integration.
- **Recommended correction (not implemented):** Implement the bounded existing workflows with confirmed destinations, versions, keys and actor-isolated recovery. Keep standalone-group capability disabled as contracted.
- **Contract/endpoint and dependencies:** Financial contract:47–129; main contract:145,152–153. Related: FDI-004/005/009/011.
- **Reproduction / acceptance scenario (NOT RUN):** Follow all routes/dock/actions and repository methods; verify there is no request path to these APIs. Availability is source-confirmed; backend runtime availability is unverified.


### FDI-011 — AI actions forward raw proposals without type-specific validation or recovery

**P1 · PAYLOAD · CONFIRMED**  
**Feature / location / function:** lib/features/ai_buddy/presentation/pages/buddy_chat_page.dart:685–686; lib/features/ai_buddy/presentation/widgets/buddy_action_card.dart:19–25,66–85; lib/features/ai_buddy/presentation/controllers/buddy_controller.dart:248–268; lib/features/ai_buddy/data/repos/api_buddy_repo.dart:113–129

```dart
await ctrl.executeAction(widget.action);
// Controller forwards:
actionType: action.actionType,
payload: action.payload,
```

- **Current behavior:** Any returned proposedAction gets the same 'create expense' confirmation button. Its raw payload is forwarded; no supported-action allowlist, field-level review, SAVE_PLAN append/replace/version/key consent flow or durable uncertain-result recovery is built. Errors are swallowed into false and the caller ignores the result.
- **Actual data origin:** AI-returned action type, description and payload.
- **Expected authoritative source:** Supported contract action with validated exact amount, real IDs, explicit type-specific user consent and stable recovery data.
- **User-visible/business impact:** Unsupported actions are enabled; SAVE_PLAN lacks required client-controlled consent/recovery; a timeout can invite a duplicate CREATE_TRANSACTION or CREATE_EVENT_BUDGET. Backend rejection is not proof that an unsupported frontend action works.
- **Recommended correction (not implemented):** Disable unsupported actions, validate/render the exact action fields before confirming, preserve request/receipt state, and distinguish uncertain result from rejected action. Do not infer write success from chat text.
- **Contract/endpoint and dependencies:** Main contract:197–209,339–360,380–383; financial contract:26–45. The linked DAILY-PLAN-FRONTEND-CONTRACT.md is missing from this snapshot folder, so full SAVE_PLAN DTO compatibility remains unverified.
- **Reproduction / acceptance scenario (NOT RUN):** Return unsupported TRANSFER_WALLET, malformed money, and SAVE_PLAN proposals to the card; confirm that the same button currently forwards each payload.

| API Field | Current Source | Expected Source | Risk |
|---|---|---|---|
| actionType | any AI-returned string | supported enabled type | unsupported execution |
| payload.amount / totalLimit | raw AI map | validated positive safe integer | invalid or unreviewed money |
| SAVE_PLAN mode/version/key | no explicit client lifecycle | reviewed conflict policy and stable operation identity | missing consent/recovery |


### FDI-012 — Successful AI financial actions do not refresh financial providers

**P2 · STATE · CONFIRMED**  
**Feature / location / function:** lib/features/ai_buddy/presentation/controllers/buddy_controller.dart:248–268 (executeAction); lib/features/ai_buddy/presentation/widgets/buddy_action_card.dart:19–25

```dart
if (res['success'] == true) {
  action.isExecuted = true;
  _messages.add(...);
  _saveToLocalDisk();
  notifyListeners();
}
```

- **Current behavior:** The success flag is checked correctly, but only Buddy messages/action state change. No transaction, wallet, budget, event, dashboard or notification reload follows.
- **Actual data origin:** Pre-action financial caches.
- **Expected authoritative source:** Authoritative resource/receipt response followed by invalidation of affected providers.
- **User-visible/business impact:** A new AI-created expense or budget can be absent from Activity/Home while the chat claims success; wallet balance can stay stale.
- **Recommended correction (not implemented):** Coordinate refresh using the existing controllers after a confirmed action; preserve success if subsequent reads fail. Fetch and verify the returned resource rather than relying only on success text.
- **Contract/endpoint and dependencies:** Main contract:197–202,306–317. Related: FDI-007/011.
- **Reproduction / acceptance scenario (NOT RUN):** Complete CREATE_TRANSACTION through Buddy, then inspect already mounted Activity and Home without manually refreshing.


### FDI-013 — Financial response adapters silently invent money, identity, dates or empty success

**P2 · FALLBACK · CONFIRMED**  
**Feature / location / function:** lib/data/repos/api_transaction_repo.dart:97–110,124–153; lib/domain/entities/transaction.dart:65–80; lib/domain/entities/wallet.dart:56–69; lib/data/repos/api_budget_repo.dart:67–88; lib/data/repos/api_template_repo.dart:56–64; lib/data/repos/api_auth_repo.dart:125–130; lib/data/repos/api_trip_repo.dart:332–354

```dart
amount: (json['amount'] as num?)?.toInt() ?? 0,
date: parse(json['date']) ?? DateTime.now(),
userId: (json['userId'] as num?)?.toInt() ?? 1,
categoryId: (json['categoryId'] as num?)?.toInt() ?? 1,
```

- **Current behavior:** Missing transaction amount becomes zero; missing/invalid event date becomes now; wallet owner becomes 1; template category becomes 1. Several non-list responses become [], summary missing fields become zero, and malformed successful profile responses return the submitted User. Numeric .toInt() also accepts fractional money. No malformed response was observed; the fallback paths themselves are confirmed.
- **Actual data origin:** Parser defaults and submitted client objects.
- **Expected authoritative source:** Validated server-required fields; explicit unavailable/data-error state instead of an authoritative substitute.
- **User-visible/business impact:** Integration/mapping failures look like real zero spending, no records, today's transaction or a different owner/category. Submitted profile values can be presented as confirmed server state.
- **Recommended correction (not implemented):** Validate required response shapes and financial fields, reject invalid values, preserve unknown distinctly. Keep legitimate optional fields nullable and surface schema errors.
- **Contract/endpoint and dependencies:** Main contract:12–25,173–182,376–379. Related: FDI-018/028. Collection-shape failures and monetary/identity defaults are consolidated here rather than counted once per adapter.
- **Reproduction / acceptance scenario (NOT RUN):** Feed a missing amount/date/owner/category, a fractional amount and a non-list 2xx response into the respective adapters; require a visible data error and no substituted business data.


### FDI-014 — Deleting an expense does not reload the refunded wallet

**P2 · STATE · CONFIRMED**  
**Feature / location / function:** lib/features/transactions/presentation/pages/transactions_page.dart:1535–1553 (delete action); lib/features/transactions/presentation/controllers/transaction_controller.dart:127–133

```dart
if (ok && mounted) {
  context.read<DashboardController>().load(userId);
  context.read<BudgetController>().refreshProgress(userId);
  // No WalletController reload.
}
```

- **Current behavior:** Delete removes the transaction and refreshes spending/budget but leaves the app-wide wallet cache untouched. The backend contract refunds a wallet-linked expense on deletion.
- **Actual data origin:** WalletController's pre-delete snapshot.
- **Expected authoritative source:** GET wallets after confirmed deletion, plus affected event summaries/debts where applicable.
- **User-visible/business impact:** Home/Profile/Finance can show a balance lower than the persisted refunded balance until another action reloads wallets.
- **Recommended correction (not implemented):** Invalidate/reload wallets and affected financial aggregates after successful delete. Keep the confirmed delete result separate from reload errors.
- **Contract/endpoint and dependencies:** Financial contract:141–145; main contract:308–310. Related: FDI-007.
- **Reproduction / acceptance scenario (NOT RUN):** Delete a wallet-funded expense from Activity, return to Finance/Profile, and compare with GET /wallets.


### FDI-015 — Savings totals are manually entered browser/device-local values

**P2 · INTEGRATION · CONFIRMED**  
**Feature / location / function:** lib/features/finance/presentation/pages/personal_finance_page.dart:62–75,78–157 (_loadSavingsGoal/_editSavingsGoal)

```dart
final raw = prefs.getString('bb_savings_goal_${user?.id ?? 0}');
await prefs.setString('bb_savings_goal_$userId', jsonEncode({
  'title': _goalTitle, 'target': _goalTarget, 'saved': _goalSaved,
}));
```

- **Current behavior:** User edits both goal and saved amount; only SharedPreferences persists them. Storage failures are swallowed. No backend savings request or reconciliation with wallet movements exists.
- **Actual data origin:** User-entered local preference, not verified accumulated funds.
- **Expected authoritative source:** Explicitly described local planning data, or a separately agreed backend savings contract if this is to become an account financial feature.
- **User-visible/business impact:** Looks like account savings progress but does not sync across devices and is not backed by money movements. This is an integration/ownership-label gap, not evidence the entered amount is fabricated.
- **Recommended correction (not implemented):** Label the goal and saved amount as local/manual and report failed persistence; agree a contract before promising server synchronization or automatic savings calculation.
- **Contract/endpoint and dependencies:** No savings endpoint is specified in the supplied contracts. Do not invent one.
- **Reproduction / acceptance scenario (NOT RUN):** Save a goal on one browser profile and inspect another; verify no savings API request occurs.


### FDI-016 — Receipt attachments disappear after a successful expense save

**P2 · INTEGRATION · CONFIRMED**  
**Feature / location / function:** lib/features/transactions/presentation/pages/record_expense_page.dart:518–524,586–614,636–650,1136–1233

```dart
_receiptBytes = img.bytes;
// addTransaction receives title/note/date/amount/category/wallet/trip only.
_receiptBytes = null; // Save & add another
```

- **Current behavior:** The form lets users attach and zoom a receipt. Bytes stay in widget memory; the transaction API receives no attachment or stored reference. Success closes or clears the form.
- **Actual data origin:** Locally selected image bytes.
- **Expected authoritative source:** A documented persisted attachment reference, or an explicit statement that the image is only a temporary parsing aid.
- **User-visible/business impact:** Users can believe the receipt was retained with the saved expense and lose their only in-app copy.
- **Recommended correction (not implemented):** Explain temporary-only use until an attachment contract exists, or implement persistence under an approved backend contract. Do not add guessed JSON fields.
- **Contract/endpoint and dependencies:** The supplied TransactionDto and expense mutation contract have no receipt field. Related: FDI-026.
- **Reproduction / acceptance scenario (NOT RUN):** Attach an image manually, save, reopen the transaction and inspect its request/response for a persisted receipt reference.


### FDI-017 — Weekly calculations exclude most of every bucket's final day

**P2 · BINDING · CONFIRMED**  
**Feature / location / function:** lib/domain/usecases/dashboard_usecases.dart:80–107 (_buildWeeklyData); lib/features/dashboard/presentation/pages/dashboard_page.dart:374–381; lib/features/finance/presentation/pages/personal_finance_page.dart:249–256

```dart
final weekEnd = weekStart.add(const Duration(days: 6));
final effectiveEnd = weekEnd.isAfter(lastDay) ? lastDay : weekEnd;
!t.date.isBefore(weekStart) && !t.date.isAfter(effectiveEnd)
```

- **Current behavior:** Both boundaries are midnight. A first bucket covering days 1–7 includes day 7 at 00:00 but excludes day 7 at noon; the next bucket starts day 8. Month-end day is similarly truncated.
- **Actual data origin:** Real transaction timestamps compared against an inclusive midnight end.
- **Expected authoritative source:** Half-open calendar intervals [start, nextBucketStart), clipped at the first day of the next month.
- **User-visible/business impact:** Weekly totals do not sum to the monthly total; ordinary timed transactions disappear from Home and Finance weekly bars.
- **Recommended correction (not implemented):** Use exclusive next-day/next-week bounds and one defined calendar/timezone interpretation.
- **Contract/endpoint and dependencies:** Backend TransactionDto.java:13 uses LocalDateTime; main contract:176–182.
- **Reproduction / acceptance scenario (NOT RUN):** Include expenses on days 7,14,21,28 and the last day at noon; compare bucket sum with month total. This example is derived from source, not an executed test.


### FDI-018 — Several screens display empty/zero or stale data when loading fails

**P2 · FALLBACK · CONFIRMED**  
**Feature / location / function:** lib/features/transactions/presentation/pages/transactions_page.dart:534–566,699 onward; lib/features/finance/presentation/pages/personal_finance_page.dart:224–255; lib/features/notifications/presentation/pages/notifications_sheet.dart:155–168; lib/features/trips/presentation/pages/trips_page.dart:319–334; lib/features/trips/presentation/pages/trip_detail_page.dart:115–160

```dart
final totalSpent = summary?.currentMonthTotal ?? 0;
if (ctrl.notifications.isEmpty) return const EmptyState(...);
// No error-state branch in these render paths.
```

- **Current behavior:** Finance renders summary values without checking Dashboard/Budget load errors; Activity, Events and Notifications can turn failed initial loads into empty lists. Event Details always builds the financial budget header even while the event ledger is unavailable, although its expense tabs do show errors.
- **Actual data origin:** Null/old provider state after a failed GET; fallback personal event expenses before the event-wide ledger loads.
- **Expected authoritative source:** Distinct loading, empty, error and stale states, with financial amounts withheld or clearly marked when unavailable.
- **User-visible/business impact:** An outage can appear to be zero spending/no notifications/no events; an event header can temporarily show only the actor's partial spend. Home's initial hero already has an error branch and is not claimed wholly unguarded.
- **Recommended correction (not implemented):** Bind existing error states to each affected financial display; show retry and freshness. Do not substitute mock data or silently label a partial ledger complete.
- **Contract/endpoint and dependencies:** Main contract:173–182,306–317. Related: FDI-004/007/013.
- **Reproduction / acceptance scenario (NOT RUN):** Fail each initial GET and refresh GET in a future isolated test; verify errors cannot render as confirmed zero/empty success.


### FDI-019 — Notification history becomes effectively load-once per account

**P2 · STATE · CONFIRMED**  
**Feature / location / function:** lib/features/notifications/presentation/controllers/notification_controller.dart:45–49,98–117; lib/features/notifications/presentation/pages/notifications_sheet.dart:14–20,155–199; lib/features/dashboard/presentation/pages/dashboard_page.dart:69–78

```dart
if (_currentUserId == userId && _isLoaded && !_isLoading) return;
```

- **Current behavior:** Home's refresh calls load, but it exits after one successful load. Opening the sheet does not fetch and there is no force-refresh/poll path. Foreground push can append notifications, but records delivered while offline or created without push are not reconciled. The sheet also does not display errorMessage.
- **Actual data origin:** First fetched history plus local foreground events.
- **Expected authoritative source:** Fresh backend history/count on explicit refresh or a bounded active-session refresh policy.
- **User-visible/business impact:** Alerts/history/unread state can remain stale for the whole session, particularly when push is unavailable.
- **Recommended correction (not implemented):** Provide a forced history refresh on open/pull and after relevant mutations; merge using persisted IDs and surface failures. Do not rely on push delivery as the history source.
- **Contract/endpoint and dependencies:** GET /notifications and /notifications/unread-count; main contract:287–317. Related: FDI-018.
- **Reproduction / acceptance scenario (NOT RUN):** Load an empty inbox, create a notification externally without foreground delivery, then refresh Home/open the sheet; inspect whether a new GET is issued.


### FDI-020 — Buddy replaces unparseable budget input and group size with hidden business defaults

**P2 · FALLBACK · CONFIRMED**  
**Feature / location / function:** lib/features/ai_buddy/presentation/controllers/buddy_controller.dart:124–134,320–334; lib/features/ai_buddy/presentation/pages/buddy_chat_page.dart:162–165,233–238

```dart
final s = text.toLowerCase().replaceAll(RegExp(r'[^0-9km.]'), '');
// ... catch (_) { return 200000; }
budget: int.tryParse(budgetCtrl.text.trim()) ?? 800000,
groupSize: int.tryParse(groupCtrl.text.trim()) ?? 4,
```

- **Current behavior:** Invalid conversational budgets become 200,000 and advance the step. Invalid group-planner values become 800,000/four. The regex removes 'tr' before testing for it: '2 triệu' becomes 2 instead of 2,000,000.
- **Actual data origin:** Lossy string parsing and literals.
- **Expected authoritative source:** Validated user budget/group size, or a clear clarification request without advancing on failure.
- **User-visible/business impact:** Recommendations are generated against a different budget and number of people. This does not itself prove a wrong persisted expense, because recommendations are a draft.
- **Recommended correction (not implemented):** Validate supported shorthand deterministically; preserve units and integral VND; ask for clarification when ambiguous. Distinguish visible editable defaults from hidden parse-failure substitutes.
- **Contract/endpoint and dependencies:** POST /ai/buddy/chat (dailyBudget); /recommend-activities (budget/groupSize); main contract:186–188,213–215.
- **Reproduction / acceptance scenario (NOT RUN):** Submit '2 triệu', an unparseable budget, and a cleared/invalid group-size field; compare sent fields with the user input.

| API Field | Current Source | Expected Source | Risk |
|---|---|---|---|
| dailyBudget | lossy parser or 200000 | validated expressed budget | wrong planning ceiling |
| budget | tryParse or 800000 | valid reviewed field | hidden replacement |
| groupSize | tryParse or 4 | actual chosen positive count | wrong per-person plan |


### FDI-021 — Personal and event category limits can be read but not configured by the new UI

**P2 · INTEGRATION · CONFIRMED**  
**Feature / location / function:** lib/features/budgets/presentation/pages/budgets_page.dart:35–108; lib/features/finance/presentation/pages/personal_finance_page.dart:161–204; lib/data/repos/api_trip_repo.dart:260–295; lib/domain/repos/trip_repo.dart:17–19

```dart
categoryLimits: currentBudget?.categoryLimits ?? [],
```

- **Current behavior:** Personal budget dialogs edit only totalLimit and resubmit the old category list. Event category-limit adapter methods have no presentation caller. No multi-category limit editor builds selections and amounts.
- **Actual data origin:** Previously persisted category limits only; empty list for a new budget.
- **Expected authoritative source:** User-selected real category IDs and amounts, preserving replacement semantics for personal limits and individual operations for event limits.
- **User-visible/business impact:** The category budgeting capability described by the plan/contract cannot be set up from this frontend. This is missing UI integration, not a claim that reading existing limits fails.
- **Recommended correction (not implemented):** Connect a scoped category-limit editor to existing APIs, with visible complete replacement state, per-operation results for event updates and validation for deselection/duplicates.
- **Contract/endpoint and dependencies:** plans/budget-buddy.md:22–25; main contract:86–120,137–151. Related: FDI-013/025.
- **Reproduction / acceptance scenario (NOT RUN):** Attempt to configure two category limits from each reachable budget dialog and trace whether any user-edited category payload is constructed.


### FDI-022 — Template APIs and editor are not reachable from runtime screens

**P2 · INTEGRATION · CONFIRMED**  
**Feature / location / function:** lib/app.dart:155–158,264–265,324–326,371–419; lib/features/templates/presentation/widgets/add_custom_template_sheet.dart:11–22; lib/features/templates/presentation/controllers/template_controller.dart:22–32

```dart
_templateController.loadTemplates();
// AddCustomTemplateSheet.show is defined; no external lib caller.
```

- **Current behavior:** The app eagerly fetches templates and holds CRUD state, but no route, list or form launcher in lib consumes TemplateController.templates or opens AddCustomTemplateSheet. Legacy AiExpenseSheet/AddTransactionSheet also have no external runtime entry caller.
- **Actual data origin:** Real API response retained in unused state.
- **Expected authoritative source:** A reachable template list/selection flow that prefills a reviewed expense and validates current category availability.
- **User-visible/business impact:** API wiring can be mistaken for a usable feature. Custom/built-in templates cannot be selected or managed in normal runtime navigation.
- **Recommended correction (not implemented):** Connect the existing capability to a reviewed entry point if in release scope. Do not count dormant widgets as runtime acceptance.
- **Contract/endpoint and dependencies:** Main contract:159–166; /templates. The historical plan marks templates future scope, so this is a readiness gap, not a regression against a completed MVP requirement.
- **Reproduction / acceptance scenario (NOT RUN):** Search production callers and navigate the route map; verify an actual reachable path before classifying template CRUD as fully integrated.


### FDI-023 — A missing place rating is displayed as 4.5

**P3 · FABRICATED · CONFIRMED**  
**Feature / location / function:** lib/features/ai_buddy/data/models/buddy_chat_message.dart:27–34 (BuddyPlaceCardData.fromJson); lib/features/ai_buddy/presentation/widgets/buddy_place_card.dart:70–71

```dart
rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
```

- **Current behavior:** An omitted rating becomes a plausible positive review score and is rendered with one decimal place.
- **Actual data origin:** Literal 4.5.
- **Expected authoritative source:** Provided rating with provenance, or an explicit unavailable rating.
- **User-visible/business impact:** Misrepresents the quality/rating of a recommendation; does not alter financial records.
- **Recommended correction (not implemented):** Represent absent rating as unknown and omit/show unavailable; retain AI cost estimates as clearly labelled estimates.
- **Contract/endpoint and dependencies:** POST /ai/buddy/chat and /recommend-activities suggestedPlaces.
- **Reproduction / acceptance scenario (NOT RUN):** Render a suggested place lacking rating; require no invented score.


### FDI-024 — Cookie-only logout skips the server session invalidation

**P1 · STATE · CONFIRMED**  
**Feature / location / function:** lib/data/repos/api_auth_repo.dart:18–39 (getCurrentUser),97–110 (logout); lib/core/services/api_client.dart:23–29,60–64; lib/core/services/http_client_factory_web.dart

```dart
if (_client.authToken != null) {
  await _client.post(uri).timeout(const Duration(seconds: 3));
}
_client.setAuthToken(null);
```

- **Current behavior:** The repo accepts /auth/me using a browser cookie even without a bearer, but logout POST is gated on a nonnull bearer. Clearing local headers/state cannot delete an HttpOnly browser SESSION cookie.
- **Actual data origin:** Presence of a locally cached bearer used as a proxy for having a server session.
- **Expected authoritative source:** Authenticated logout for an active cookie session as well as a bearer session, followed by local cleanup.
- **User-visible/business impact:** A cookie-only user can appear logged out while the server session persists and /auth/me can restore it on reload. This path is conditional on cookie-only authentication; standard token-returning login may not trigger it.
- **Recommended correction (not implemented):** Attempt the existing logout endpoint under either supported authentication mode while credentials are still usable; preserve CSRF/session behavior and report uncertain remote revocation separately.
- **Contract/endpoint and dependencies:** Main contract:47–79; GB-05S.1:448–453. Related: FDI-006/007.
- **Reproduction / acceptance scenario (NOT RUN):** Establish a cookie-only browser session, restore with /auth/me, logout, then check /auth/me after reload. No browser experiment was run.


### FDI-025 — Budget write success becomes a generic save failure if progress refresh fails

**P2 · STATE · CONFIRMED**  
**Feature / location / function:** lib/features/budgets/presentation/controllers/budget_controller.dart:79–111 (saveBudget); lib/features/budgets/presentation/pages/budgets_page.dart:103–121; lib/features/finance/presentation/pages/personal_finance_page.dart:199–210

```dart
saved = await _budgetRepo.addBudget(budget);
// ... cache updated ...
_currentProgress = await _getBudgetProgress(...);
// Same catch: 'Không thể lưu ngân sách. Vui lòng thử lại.'; return false;
```

- **Current behavior:** The mutation and subsequent GET/summary refresh share a catch. A committed save followed by a failed read returns false as though the write failed. Dialogs close and do not consistently show this error.
- **Actual data origin:** Refresh outcome used as write outcome.
- **Expected authoritative source:** Confirmed write result kept separately from refresh status.
- **User-visible/business impact:** Users cannot tell what persisted and may resubmit edits unnecessarily. This endpoint is an actor/month upsert, so duplicate budget rows are not asserted.
- **Recommended correction (not implemented):** Retain the successful response, show saved-but-refresh-unavailable, and retry only reads. Keep failure messages visible without discarding form context.
- **Contract/endpoint and dependencies:** Main contract:88–90,316–317. Related: FDI-018/021.
- **Reproduction / acceptance scenario (NOT RUN):** Return a successful budget POST/PUT followed by a failed summary GET; expect saved status and read-only retry.


### FDI-026 — Image, voice and text expense origins are not sent to the transaction API

**P2 · PAYLOAD · CONFIRMED**  
**Feature / location / function:** lib/features/transactions/presentation/pages/record_expense_page.dart:40–60,421,454,603–614,670 onward; lib/features/transactions/presentation/controllers/transaction_controller.dart:63–92; lib/data/repos/api_transaction_repo.dart:160–178

```dart
_sourceMode = d?.sourceMode ?? ExpenseInputMode.manual;
// _sourceMode only labels the form; payload has no inputSource.
```

- **Current behavior:** The form retains and labels the input mode, but the model/controller/repo drop it. Backend TransactionEntity uses MANUAL by default when no inputSource is supplied.
- **Actual data origin:** UI draft sourceMode that is lost at the controller boundary.
- **Expected authoritative source:** Approved mapping of the actual source mode to backend inputSource, while preserving reviewed amount/date.
- **User-visible/business impact:** Recorded provenance can say MANUAL for an OCR/voice/text-assisted entry; downstream audit/support or source-based reporting loses the real origin.
- **Recommended correction (not implemented):** Agree the backend enum mapping and carry provenance through the existing layers. Do not infer source from note text or invent enum values.
- **Contract/endpoint and dependencies:** Backend transaction/TransactionEntity.java:64,183–187; TransactionDto.java:15,120–125. Allowed enum semantics were not exhaustively verified.
- **Reproduction / acceptance scenario (NOT RUN):** Create one expense from each mode and compare returned inputSource with the mode shown during review.

| API Field | Current Source | Expected Source | Risk |
|---|---|---|---|
| inputSource | omitted → server MANUAL default | contract-approved actual input mode | wrong provenance |


### FDI-027 — Activity compares all-time or custom-filtered spend against one month's budget

**P2 · BINDING · CONFIRMED**  
**Feature / location / function:** lib/features/transactions/presentation/pages/transactions_page.dart:39–40,534–566,986–1001 (_buildSummary path)

```dart
_PeriodOption _period = _PeriodOption.all;
final monthlyLimit = budgetCtrl.currentBudget?.totalLimit ?? 0;
final budgetRatio = monthlyLimit > 0 ? totalSpent / monthlyLimit : null;
```

- **Current behavior:** totalSpent includes whatever rows survive period/category/scope filters; by default it is all time. The denominator is the selected month's BudgetController budget and the label calls it percentage of the limit.
- **Actual data origin:** Filtered mixed-period expense list versus an unrelated single-month limit.
- **Expected authoritative source:** Matching month and scope for budget utilization, or explicit comparison labels without implying official monthly progress.
- **User-visible/business impact:** Can report over-budget based on multiple months or show reduced usage merely because a category/search filter is active.
- **Recommended correction (not implemented):** Keep official monthly budget usage based on its calendar scope; label filtered subtotals separately and align selected periods.
- **Contract/endpoint and dependencies:** GET /budgets/month and /transactions/summary?year&month; main contract:88–120,176–182.
- **Reproduction / acceptance scenario (NOT RUN):** Use two months each spending below the monthly limit, leave Activity at All time, then apply a category filter and compare utilization labels.


### FDI-028 — Financial inputs and adapters lack the contracted JavaScript-safe integer boundary

**P1 · PAYLOAD · CONFIRMED**  
**Feature / location / function:** lib/features/transactions/presentation/pages/record_expense_page.dart:561–566,871–875; lib/features/wallets/presentation/pages/wallets_page.dart:199–208,371–381; lib/features/budgets/presentation/controllers/budget_controller.dart:71–87; lib/data/repos/api_transaction_repo.dart:138–165; lib/domain/entities/wallet.dart:56–64

```dart
if (rawAmount == null || rawAmount <= 0) return;
amount: (json['amount'] as num?)?.toInt() ?? 0,
```

- **Current behavior:** Financial input paths check positivity but not 9007199254740991. Response adapters coerce numeric money without a safe-range check. The app targets Flutter Web, where sufficiently large integer values cannot be represented exactly.
- **Actual data origin:** Parsed user digits or decoded JSON num outside the exact client range.
- **Expected authoritative source:** Exact whole-VND values within the agreed client bound; reject rather than round.
- **User-visible/business impact:** Valid backend long values or oversized user input can be silently rounded before display/resubmission. This is a missing validation guarantee; no large-value browser mutation was executed.
- **Recommended correction (not implemented):** Enforce the documented safe range before money enters client state or requests, and reject invalid/out-of-range responses with a data error. Avoid using .toInt() as money validation.
- **Contract/endpoint and dependencies:** Main contract:362–379. Distinct from FDI-002 character rewriting and FDI-013 missing-field defaults.
- **Reproduction / acceptance scenario (NOT RUN):** Test max-safe integer and the next two integer strings/responses on Flutter Web; only exact allowed values should enter financial state.

| API Field | Current Source | Expected Source | Risk |
|---|---|---|---|
| all VND fields | positive int parse / num.toInt with no safe upper bound | 0..9007199254740991, positivity per endpoint | precision loss |
| response monetary values | decoded num coerced | validated exact safe integer | rounded display or resubmission |


### FDI-029 — Event description input is collected but discarded by the API adapter

**P2 · PAYLOAD · CONFIRMED**  
**Feature / location / function:** lib/features/trips/presentation/widgets/add_trip_sheet.dart:117–125,308–315; lib/features/trips/presentation/controllers/trip_controller.dart:119–128; lib/data/repos/api_trip_repo.dart:140–145,185–189; lib/domain/entities/trip.dart:8,118,137

```dart
description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
// API create body:
'name': trip.name, 'startDate': ..., 'endDate': ...,
if (trip.budgetLimit != null) 'totalLimit': trip.budgetLimit,
```

- **Current behavior:** The create form and model accept description, but API create/update bodies omit it. A generic Trip.toJson contains description but is not used by ApiTripRepo.
- **Actual data origin:** Real user input discarded at repository serialization.
- **Expected authoritative source:** A supported persisted description contract, or a form that clearly limits itself to supported fields.
- **User-visible/business impact:** Success can imply the supplied event description was saved even though it never left the client. This does not affect event dates, which are correctly formatted.
- **Recommended correction (not implemented):** Remove/label unsupported metadata or agree its backend persistence before transmitting a new field. Do not merely add a field the current DTO cannot store.
- **Contract/endpoint and dependencies:** Backend event/dto/CreateTripRequest.java and TripDto.java have no description field; POST/PUT /events (/trips alias).
- **Reproduction / acceptance scenario (NOT RUN):** Enter a distinctive description, create/reload the event and inspect the request body and response.

| API Field | Current Source | Expected Source | Risk |
|---|---|---|---|
| description | form → Trip → omitted by API body | supported persistence, or explicitly unsupported input | silent data loss |


### FDI-030 — Every wallet metadata update sends the prohibited balance field

**P1 · PAYLOAD · CONFIRMED**  
**Feature / location / function:** lib/features/wallets/presentation/pages/wallets_page.dart:199–217 (_showWalletDialog); lib/data/repos/api_wallet_repo.dart:39–46 (updateWallet); lib/domain/entities/wallet.dart:74–85 (toJson)

```dart
body: wallet.toJson(),
// Wallet.toJson always includes:
'balance': balance,
```

- **Current behavior:** The same JSON serializer serves create and update. Even a rename/default-wallet edit always includes balance. The edit dialog also invites editing that balance.
- **Actual data origin:** Client Wallet snapshot or the editable balance text.
- **Expected authoritative source:** Metadata-only PUT payload excluding balance; backend owns existing wallet balance. Opening balance belongs only to wallet creation.
- **User-visible/business impact:** The current backend explicitly rejects nonnull balance in a metadata update, so all these edits fail, including changing the default receiving wallet. This is a confirmed contract/source mismatch; no HTTP request was executed.
- **Recommended correction (not implemented):** Construct separate create and metadata-update payloads within the existing adapter; make existing balance read-only and refresh server state after update. Keep receiving routing semantics tied to real persisted defaults.
- **Contract/endpoint and dependencies:** Main contract financial-action reference:163–166; backend wallet/WalletService.java:103–139, especially 117–118. PUT /wallets/{id}. Related: FDI-002/010.
- **Reproduction / acceptance scenario (NOT RUN):** Rename a wallet without changing its balance and inspect PUT JSON; backend rejects it because balance is present.

| API Field | Current Source | Expected Source | Risk |
|---|---|---|---|
| balance | always serialized Wallet.balance | omit from metadata PUT | all updates rejected |
| name/defaultWallet | actual dialog values | same user-reviewed metadata | blocked by extraneous balance |


### FDI-031 — The new extraction launcher discards every parsed expense after the first

**P2 · BINDING · CONFIRMED**  
**Feature / location / function:** lib/features/transactions/presentation/pages/record_expense_page.dart:128–143 (_handleImageMode),254–268 (_parseTextAndOpenForm); lib/core/services/api_ai_parser_service.dart:20–35,61–76

```dart
if (candidates.isNotEmpty) {
  final c = candidates.first;
  draft = ExpenseDraft(date: c.date, amount: c.amount, vendor: c.title, ...);
}
```

- **Current behavior:** The API returns an array, but image/text/voice launchers construct one form from candidates.first. Remaining candidates are not offered, retained as drafts, or reported as omitted.
- **Actual data origin:** Only the first element of the real ParsedExpenseDto array.
- **Expected authoritative source:** Explicit review/selection of the returned candidates, or an honest indication that the current action supports only one entry and additional rows were omitted.
- **User-visible/business impact:** A request such as 'lunch 85k, Grab 45k' can record only lunch after the user completes the offered form. The frontend does not double-save a batch, but can silently under-record multiple intended expenses.
- **Recommended correction (not implemented):** Preserve all candidates and let the user review/select them, or clearly show omitted rows. If saving individually, track confirmed successes and failures per row; never retry the whole batch blindly.
- **Contract/endpoint and dependencies:** Main contract:217–228; POST /expenses/parse and /expenses/parse-image return arrays. Related: FDI-016/018/026.
- **Reproduction / acceptance scenario (NOT RUN):** Supply two valid parsed candidates from text and image endpoints; verify both remain visible/recoverable and only explicitly selected rows are saved.


### FDI-032 — Notification navigation discards the supplied budget/event target

**P2 · BINDING · CONFIRMED**  
**Feature / location / function:** lib/features/notifications/presentation/pages/notifications_sheet.dart:177–193; lib/core/services/push_notification_service.dart:371–387 (_handleNotificationClick); lib/app.dart:174–183,379–401 (_onGenerateRoute)

```dart
arguments: {'tab': 'budgets', 'budgetId': item.budgetId},
// Route recognizes transactions/profile/buddy only.
case AppRoutes.trips:
  return MaterialPageRoute(builder: (_) => const TripsPage());
```

- **Current behavior:** Inbox and push clicks pass budgetId or tripId/groupBudgetId. Home route ignores the budgets tab and budgetId; trips route builds a generic list without reading either supplied ID.
- **Actual data origin:** Real notification target IDs, lost at route binding.
- **Expected authoritative source:** A supported detail destination for the actual target, with authorization and unavailable/archived handling; preserve distinct group/event ID namespaces.
- **User-visible/business impact:** A user responding to a financial alert lands on generic Home or Events and cannot tell which budget/event triggered it. A group ID must not be guessed into an event ID to fix navigation.
- **Recommended correction (not implemented):** Consume target arguments in existing routing and load the authoritative resource, or explicitly offer the generic inbox/list when a detail route is unsupported.
- **Contract/endpoint and dependencies:** Main contract notification section:287 onward; app route semantics; related FDI-010/019. Standalone-group financial capability remains disabled.
- **Reproduction / acceptance scenario (NOT RUN):** Click notifications for two different event IDs and a personal budget; verify each detail targets the supplied entity rather than identical generic pages.

## D. Acceptable Hardcoded Values and Intentional Local Data

These are **ACCEPTABLE within the stated scope**, not requests to remove useful constants.

| Usage / evidence | Classification and reason | Boundary |
|---|---|---|
| `main.dart:13,23–35`; `app.dart:137–159` | Explicit demo selection; USE_MOCK defaults false. MockData seed users/records, MockWalletRepo balances and generated mock IDs belong to selected in-memory repos | They can run in a release build if USE_MOCK is explicitly enabled; no build artifact/CI release configuration was inspected to certify its value |
| `core/mock_data.dart`; `data/repos/mock_*.dart` | Intentional mock/demo fixtures and fake operations, not an automatic API-error fallback | Normal production adapters do not import or return these seed records |
| `core/services/ai_parser_service.dart:55 onward` | MockAiParserService is explicitly mock parsing code; no lib caller instantiates it | Normal startup, including current USE_MOCK startup, still wires ApiAiParserService unless injected; Buddy also remains API-backed, so demo is not fully offline-isolated |
| `core/widgets/material_system_preview_page.dart` and preview route in `app.dart:402–405` | Design preview/sample amounts in an explicitly named material-preview screen | Not evidence of live financial data; keep any release exposure clearly a preview |
| `features/auth/presentation/widgets/floating_financial_cards.dart` | Static decorative login artwork, including chart proportions | Not an authenticated financial summary |
| UI labels, hints, dates for date-picker bounds, emoji lists, skeletons, colors/spacing/animation durations, landscape time and procedural art | Display/design configuration; no business-record origin | Decorative randomness/math is not a fabricated financial record |
| `Category.defaultCategories`, `Category.getIconForName/getColorForName`; CategoryController lookups | Mock defaults and display mappings; new runtime form uses API categories and active filtering. Missing category display says unavailable without changing the transaction's ID | Do not turn icon/name mappings into ID selection or rewrite unknown categories to ID 1 |
| `record_expense_page.dart:436,503–514,603–613`; `add_transaction_sheet.dart:81,111–112,160–169` | Today is a legitimate initial date for a new draft; the actual selected date is passed through to POST | No finding claims DateTime.now replaces the selected date. Missing dates in authoritative response adapters are different (FDI-013) |
| `transaction_controller.dart:91` and other draft createdAt timestamps | Client creation metadata on drafts; not evidence a selected transaction date is overwritten | Server timestamps should remain authoritative after response |
| Fold seeds `0`, sparse category sums `map[id] ?? 0`, percentage denominators/100, clamped visual fill | Valid deterministic calculations when the underlying dataset is complete and its load succeeded | FDI-004/017/018/027 concern scope and boundaries, not the use of zero as an additive identity |
| `FinanceComparisonChart` safe axis maximum in `finance_chart_panel.dart:47–52` | A rendering scale when no positive values exist | It does not create a financial bar; compare FDI-008, which does |
| Null event budget | Tracking-only has no limit, distinct from zero or an unavailable limit | `Trip.fromJson` strictly validates present positive limits; clearing via nullable copyWith and error-only budget messages still need targeted review |
| `trip_detail_page.dart:849–852,331–335` | Per-person **budget estimate** explicitly says it is not debt | Valid as a labelled estimate; not a replacement for outstanding obligations (FDI-004) |
| `api_budget_repo.dart:104` uses `limitAmount` | **Verified compatibility alias**, not a confirmed request mismatch | Adjacent backend `budget/BudgetCategoryLimitEntity.java:64–78` accepts both limit and limitAmount. Do not “fix” this solely from the canonical example spelling |
| Visible initial budget/goal/group planner values | User-editable defaults are not automatically a defect merely because they are literals | Hidden substitution after failed parsing is FDI-020; defaults should not be represented as persisted user data |
| Demo button → `ApiAuthRepo.loginDemo` | An explicit demo login to a fixed backend account, as intended by the historical plan | This is a real authenticated shared demo account, not a per-user sandbox. No claim of automatic fake data fallback or isolated persisted demo data is made |
| Savings goal/manual saved amount; Activity bookmark Set; pinned shortcut choices | Intentional user-controlled local state | Local scope is legitimate; savings must not be presented as authoritative synced funds (FDI-015). Bookmarks reset when the widget is recreated |
| Buddy greeting, quick chips, progress notice and clearly labelled cost estimates | UI prompts and draft estimates, not persisted expenses | FDI-023 covers an invented rating presented as if known, not legitimate estimate labels |
| `BuddyController.executeAction` checks `res['success'] == true` | Correctly distinguishes HTTP 2xx from action body success | Missing validation/recovery/refresh still applies in FDI-011/012 |
| Category/Trip/Notification load guards and ApiClient credential generation | Existing useful isolation measures | Preserve these; their presence does not clear the other app-lifetime caches or fence multi-request workflows across account changes |
| Firebase token DELETE/HTTP 409 ownership behavior | Current flow attempts authenticated cleanup and local-token replacement without removing backend ownership protection | SDK token deletion is not proof of server revocation. Browser service-worker identity/scope and real delivery remain UNVERIFIED |

No Random-generated financial record was found in the normal API wiring. This does not certify the active packaged app's USE_MOCK value or a backend AI simulation configuration.

## E. Remediation Backlog — Recommendations Only

No task below is authorized for implementation by this audit. Dependencies express an order for a later, separately approved change. For UI conflicts, coordinate the exact files/hunks against Sonnet's current work before implementation.

| Priority / task | Finding IDs | Affected modules and correction scope | Dependencies | Acceptance criteria | Potential conflict with Sonnet |
|---|---|---|---|---|---|
| R1 — Real member identity | 001 | Member dialog, TripController, ApiTripRepo; email/real-account selection and canonical reload | Current add-member DTO and account resolution | Known email adds exactly that account; unknown email adds nobody; no clock-generated IDs; rendered name/role from server | Direct dialog and Event Details edits; high overlap |
| R2 — Exact monetary parsing and bounds | 002,028; supports 013,020 | Wallet dialogs, shared financial validation within existing architecture, request/response adapters | Main exact-VND contract | Reject 40000.9, -500, arbitrary text and unsafe integers; 40000 stays 40000; explicit zero only where allowed; large response produces a data error | Wallet/expense/budget form hunks; agree validation placement before UI integration |
| R3 — Safe own-wallet transfers and metadata updates | 003,030 | Wallet serializer/repo/controller/dialog; operation identity, immutable uncertain retry and metadata-only PUT | R2; wallet transfer semantics | Rename/default-wallet edit sends no balance; lost transfer response retried with same key/body moves money once; no automatic new-key retry | Wallet screen and controls; high overlap, backend adapter changes mostly separate |
| R4 — Account/session isolation | 006,007,024 | App auth transitions, retained controllers, Buddy disk persistence, cookie/bearer logout | Current dirty ApiClient/session work; capture actor/generation per operation | A→logout→B immediately hides A state; delayed A results never populate B; B cannot send A chat/actions; cookie-only logout ends server session | App/controller work and ongoing FE-SEC changes; do not overwrite dirty client |
| R5 — Authoritative event spending and real settlement | 004,005,009,010 | Event list/detail, allocation form/model/repo; debts/payments/offset/receipt modules using existing APIs | R1–R4; financial contracts and missing plan/receipt references as needed | Full ledger matches across list/detail; subset/manual shares exactly preserved; paid/offset obligations no longer appear unpaid; no local toggle claims completion; former members retain own-debt access | TripsPage, TripDetailPage and expense form are major UI overlap; stage data binding behind agreed components |
| R6 — AI action consent, safety and reconciliation | 011,012,020,023 | Buddy controller/repo/action/recommendation cards; supported types, exact payload review, actor-isolated recovery and refresh | R2/R4; canonical daily-plan contract must be available before SAVE_PLAN completion | Unsupported action disabled; invalid budgets clarified; missing rating unknown; SAVE_PLAN mode/version/key explicit; success retains receipt/resource; financial views reload; timeout does not silently re-POST | Buddy UI/cards likely active UI ownership; keep visuals separate from execution-state design |
| R7 — Correct charts and budget comparison scope | 008,017,027 | Dashboard use cases; Finance/Home/Activity binding and chart labels | R2/R4; existing analytics semantics, no invented income API | No income inferred from balance/limit; all timed transactions belong to one weekly bucket; week sum equals month total; all-time filters cannot masquerade as monthly budget progress | Home/Finance/Activity chart components; high visual overlap |
| R8 — Data errors, refresh outcomes and cache reconciliation | 013,014,018,019,025 | Response adapters, affected controller state and screen error handling | R4; R2 for exact money parsing | Malformed 2xx is data error; failed GET cannot show confirmed zero; successful write remains saved when refresh fails; delete reloads refunded wallets; inbox can force-refresh without push | Error/empty/loading slots and existing UI composition; coordinate screen hunks |
| R9 — Category budgets and template entry points | 021,022 | Existing budget/Trip/template interfaces and reachable forms | R2/R4/R8; no architectural redesign | Multiple real category IDs editable; deselection removes payload amounts; personal replacement keeps intended existing entries; event category partial results visible; template selection pre-fills review without saving | Budget/template UI and form layouts; explicit entry-point design needed |
| R10 — Expense extraction, attachments and provenance | 016,026,031 | Parser launcher, draft/model/controller/repo; all candidates and inputSource mapping; attachment expectation | R2/R8; agree receipt persistence contract if desired | Two returned candidates remain reviewable; selected rows only; partial success never retried as full batch; saved source reflects actual mode; receipt either persists under contract or is clearly temporary | RecordExpensePage and mode sheet are direct UI overlap |
| R11 — Truthful local savings and event metadata | 015,029 | Finance goal labels/storage error handling and AddTripSheet unsupported metadata | Decide local-only goal scope and supported event fields | Savings visibly local/manual and storage failures visible; event description either supported end-to-end or no persistence claim | Finance savings card and event-create dialog; avoid broad layout changes |
| R12 — Bind notification destinations | 032 | Shared route construction, inbox/push dispatch and resource loading | R4/R5 for authorization and recovery destinations | Different target IDs open their own authorized details; unavailable targets show unavailable state; group ID is never substituted as event ID | Navigation/header actions and Events details; coordinate route ownership |

General later acceptance requirements: use an isolated backend/test dataset; verify request JSON and authoritative responses, not only toast text; preserve backend ownership/409/capability checks; do not introduce automatic retry for unkeyed resource creates. All reproduction/acceptance scenarios in this report are **NOT RUN**.

Readiness boundaries to decide explicitly in a later scope: category CRUD, transaction edit UI, account closure, owner transfer, standalone group metadata and financial recovery UI are not fully represented by current reachable screens. External bank sync is unavailable in the backend source and must not be advertised as operational. The report does not recommend enabling standalone finance or backend AI auto-write to bypass missing frontend workflows.

## F. Audit Limitations and Concurrent-Change Evidence

### What was and was not verified

- This is a **static source audit**. No Flutter analyze/test/build, browser walkthrough, HTTP financial call, database mutation or service launch was performed. Existing tests/reports were not treated as fresh execution evidence.
- Only this report was written by the auditor. No source, dependency, test, backend, branch, Git index, stash or commit was changed.
- Runtime selection of USE_MOCK/API_BASE_URL, installed app freshness, backend AI real/simulated mode, server auto-write configuration, cookies/CORS topology, Firebase credentials, FCM routing, SW identity/scope and actual delivery remain **UNVERIFIED**.
- The current dirty ApiClient contains CSRF bootstrap, single-flight token acquisition, manual native cookie support and credential-generation response rejection. This report does not reuse an older CSRF-bypass diagnosis as a current defect.
- `docs/backend-reference/README.md` identifies copied contracts from the accepted backend checkpoint. No live deployment was proven to run those bytes. The adjacent backend HEAD matched that checkpoint, but no complete backend dirty-tree/hash attestation was performed.
- Canonical documents linked by the supplied contracts are absent from the frontend snapshot folder, including `DAILY-PLAN-FRONTEND-CONTRACT.md`, `MONEY-AND-TRANSFER-REVIEW-2026-11-29.md` and plan/receipt details. Full daily-plan request/recovery compatibility requires those sources before implementation. No endpoint/enum was invented to fill the gap.
- Existing API methods/widgets without a reachable production caller are marked dormant or incomplete. Their presence is not proof of a runtime feature. Test-injected widgets/controllers can expose paths different from default startup.
- Financial API summaries are assumed to satisfy the provided contracts. This audit does not prove there are no backend defects, pagination differences, timezone ambiguities or deployment-specific behavior.
- `plans/` is historical architecture/context, and was not in the initial lib/docs/test hash set. Screenshots/design references/build artifacts and platform boilerplate were not visually or behaviorally audited; they are not authoritative financial data sources.
- No local/ancestor AGENTS.md was found on the frontend path checked. The adjacent backend AGENTS.md was read before selective backend source inspection. No sub-agent or Sonnet process was controlled.
- File hash equality cannot prove a file never changed and was restored between observations. It does establish equality at the recorded comparison points.

### Files that changed during this audit

The comparison at **10:17:33 +07:00** found the following changes among the 179 baseline files. No `lib/` file changed in that comparison; branch, HEAD and the displayed Git status remained the same. Added/removed files in the enumerated set: none.

| Changed file | Beginning SHA-256 | Comparison SHA-256 | Revalidation requirement |
|---|---|---|---|
| `test/live/live_auth_probe_test.dart` | `A84F803A7B944CFF5DDF55E73483F0FBB0DF5C6724BDEB57A449623D6A75C712` | `39297FE12A4165443ECFBDA4D75B492611E54B3837BFD64942DDE56825D763EF` | External test/runtime evidence changed; do not inherit execution/runtime claims |
| `docs/FE-SEC-02-INTEGRATION-REPORT.md` | `7BC7F3D24A315E6CB4538F3396333FB25374711F257186F8234443DD6B27DF9B` | `C9315F79E4C6166960766AD926BF56ACC44FDF4866D66C62FE7A3294E060FB8E` | External test/runtime evidence changed; do not inherit execution/runtime claims |
| `docs/backend-reference/FRONTEND-INTEGRATION-RUNTIME.md` | `814049F0AE2F51A977084EE3C5E962D1D84434A364E22368873D1B7560BBE9FB` | `6707FFE92CAAB485EB4AB0DCE1C80A4E66811ACB41BCF8BC7929745DE4D0DF36` | External test/runtime evidence changed; do not inherit execution/runtime claims |

These writes were observed from concurrent work; authorship is not attributed. The report's source findings do not rely on these documents/test logs as proof of a running service or passing test. In particular, the runtime handoff was changing, so any deployment status read from it needs fresh owner verification.

**Subsequent delta review required:** source changes to AddTripMemberDialog/TripDetailPage, wallet forms/repositories, RecordExpensePage, BuddyController/action cards, shared controllers and the dirty API client/constants must revalidate their linked findings. Rerun the identity/money/scope traces on the new diff rather than applying stale line numbers. Changes to the live probe and FE-SEC runtime reports require a separate review of raw execution evidence if runtime acceptance is requested.

### Source baseline appendix

The following inventory preserves the beginning SHA-256 for all 123 `lib/` Dart files and the supplied contract snapshots used for this audit. Hashes identify the reviewed files alongside the unchanged HEAD and dirty-tree record; they are not an acceptance attestation. A final comparison is recorded below.

| Source / contract | Beginning SHA-256 |
|---|---|
| `docs/backend-reference/FRONTEND-BACKEND-CONTRACT.md` | `8C8C810BB6E96045AFACD442BC2EC7651583E3756CB09F12FB6BF8B653086AD7` |
| `docs/backend-reference/FRONTEND-FINANCIAL-ACTION-CONTRACT.md` | `EBCAC8F4E80D8E9A03DFD8C50BE1BC68A2E7234F193955E0A654B3EFD71B7866` |
| `lib/app.dart` | `16D99C946916C0282BA1D0B33765CBFE62BD9972C0E24EDE8FC0A856EE42B419` |
| `lib/core/config/firebase_config_options.dart` | `55D04786942416C601B66651469B0E3658D0F874FA17DA97AE512FFDD5276511` |
| `lib/core/constants/api_constants.dart` | `8770713F5CBA8FB13D8EF0E3E1594284AF8D169AC7BF597656F85EEB781E8F46` |
| `lib/core/constants/app_colors.dart` | `1CC893F40E36744F35F0CFE99666B18922A7C41CE3FCDEF057F00AF1CA5D4857` |
| `lib/core/constants/app_constants.dart` | `1F06122592139C0E9ADDEBA5F1266D92035F4B8C46C7E6F533870958075210CB` |
| `lib/core/constants/app_routes.dart` | `BE27FFEA417A7969104F7B225B0701E1B159908F16681F2CE2A54C8D8BC330F3` |
| `lib/core/constants/app_text_styles.dart` | `09AE0FF20D40AC8C645A08D225E22041958DFCB3687F8B4C11DE5BC98F690325` |
| `lib/core/constants/formatters.dart` | `36FF500BBAE18AADD0F73DD4216741D61A1BF4009D6CB0029A1A035F402F48A3` |
| `lib/core/design/app_typography.dart` | `4162E9B2FFE061931D95615182EC661F3CC803FAEDE007A5A867AE26EB92B9FC` |
| `lib/core/design/design_tokens.dart` | `C032DB4CF49FFAAB9402CF37744AAD012DAF04F0F7C1CFBA328532582F7E0D1F` |
| `lib/core/design/theme_controller.dart` | `583E7A1F7C6720CF250D16BAD4A8B29CD481638B9356A5E3F3CD35F43D9C2381` |
| `lib/core/mock_data.dart` | `063CCE4A2F9D37AA970A0C0BEF99F4CB3927C0C3F6C6B03FFC47A5C1EE7EF8D4` |
| `lib/core/navigation/header_actions.dart` | `5CE45D1ACD5F5BA5B818D89ABACF64132DBC8C4C157295CC39C6796ABB45C6D0` |
| `lib/core/services/ai_parser_service.dart` | `A13D38CA14BA61EBE4E4E1FFE225D84111DB1606B3378FF2B5A204DEA27F0B95` |
| `lib/core/services/api_ai_parser_service.dart` | `6B344B31E0B965FF4A41CE8CF538B85A431DAC6F968A3AFE090926E887037798` |
| `lib/core/services/api_client.dart` | `0F6116FD8A419F785F9F23714696EA555E19E153BF80DEE36BE210CC17DAE787` |
| `lib/core/services/http_client_factory_web.dart` | `FECE4E7DF4123DA13D12414CC50E787C11BCAFCD237C35F298DF399C4EBC8B89` |
| `lib/core/services/http_client_factory.dart` | `6A5617FF04A07A926DAAA4A7A12799120A488C69AC120FAB552E8656BE0CFD38` |
| `lib/core/services/push_notification_service.dart` | `A789F6FAB414E116211FAE371BD8CA8EAA7C52EE4643C44533F61D8EEAE490B9` |
| `lib/core/services/sw_registrator_stub.dart` | `5E1F94E285494EA5A6DF0FA0691ACACB95EE27E28E34129298ECD0E34B0E4297` |
| `lib/core/services/sw_registrator_web.dart` | `CB61D228DF09A0DABEDEFF0B8918F5E36D884E8BF8AA69DFBEBE783B5C122A96` |
| `lib/core/services/sw_registrator.dart` | `CF67425EA00C786942D158E00660CBDF323ECE214BA6EC35EE401DC68C99311D` |
| `lib/core/theme/app_theme.dart` | `4F428339EDEB8219B20E6B3BFB4AEF7D9AE0E41C7962546A1238AA2D7E56BF3A` |
| `lib/core/utils/image_picker_helper.dart` | `78B507064075E9526820F78EBA640FC16E92E97B7C851D971546ADACB1A283C8` |
| `lib/core/widgets/amount_text.dart` | `73DA37A6143A5D554DB0001ED46CBE5C7AFFAC64F69FA99EA9137510FB6C1538` |
| `lib/core/widgets/app_button.dart` | `F5C46FF91A7F856E3484CE0CE7C5A408D2F8DA3BA75535EC35F4D87F7CBFA54B` |
| `lib/core/widgets/app_card.dart` | `AEDD81BE1530435F1149F38565A95ED064A126870DFAE912BAC3AAC06960A447` |
| `lib/core/widgets/brand_header.dart` | `6937C39DAC3D249A25A5C587037229249032EC420F597CCEDCE6E1093F4CD4AF` |
| `lib/core/widgets/budget_progress_bar.dart` | `A3F21D7BE98016FDA3598173D154B9FD2B75097878E9EA1A393901CCB357345E` |
| `lib/core/widgets/category_chip.dart` | `45DE0E46BB5D6EF07EE695CA273F66709DD8556D9B9C0F9317EBF2EE7D6B22DA` |
| `lib/core/widgets/empty_state.dart` | `8FB3DAAF2F60DD9CD97D735536E57610D8EEFD2383E6C72A963C3BC0089EAFF9` |
| `lib/core/widgets/finance_chart_panel.dart` | `35A242B241E83AD76B8A49C7BED5BFB06A8BAC495E73309A8E21D30283614DD6` |
| `lib/core/widgets/floating_dock.dart` | `2945CDC1EE6368F908825612C984DE570FA9541ECEBF16D49DA06C8BB321C994` |
| `lib/core/widgets/golden_wave_card.dart` | `E05D7751BD3626DBC6FF695514425707F34BA0BFD6445EDA484B5E1405894A77` |
| `lib/core/widgets/ivory_panel.dart` | `EB96FC5257ADA8D1C6D218A496348610C4F1B639220AF8969D613D4613B7F3C3` |
| `lib/core/widgets/landscape/landscape_config.dart` | `8E0739097F5F2BC895F0E68CD932F819B10968E685DA56A96EC7B880C23BA15C` |
| `lib/core/widgets/landscape/landscape_time_controller.dart` | `EF9BF7F80F88D79D4678249F4B997B4C3AFE2759F55F2A3B24EC56F4C341A82D` |
| `lib/core/widgets/landscape/landscape_time.dart` | `D269DD4FA33EF88792FC7CFA0AE4A3D6CB60D1E902F9CE48703933A1A70A7270` |
| `lib/core/widgets/landscape/living_landscape_painter.dart` | `482B156082C1BB4E6C1C956C4509225A0E2B76833B7E8A3F2A989CDAA4DF55F2` |
| `lib/core/widgets/luminous_surfaces.dart` | `C752306480FD9BEC642E7648F3E199DCD4338E924212BB295E54B7D15A8E3808` |
| `lib/core/widgets/mascot_avatar.dart` | `DC25E63E5B2AAD82307AD5E060978AFC8572B080F166BD4876E468AB8B344CF1` |
| `lib/core/widgets/material_system_preview_page.dart` | `919A4FE33A4AE3BFC622AD861DF7D1876B3415492214B32B13BFBD34CB6140A2` |
| `lib/core/widgets/persistent_page_layout.dart` | `8CA6AEAFCEA09ECA2B03BB9C515897C49A9F4569FFF5F6DCE487B67CEB1FC907` |
| `lib/core/widgets/transaction_tile.dart` | `6BC19E9C899BA3F22F13F04EA6BEF198607B149D2AFA2D7DA6F34094D809D704` |
| `lib/data/repos/api_auth_repo.dart` | `8C8D6CD28150603B019A819C013A63989D0185A0A3DF0C0A043588275A2AA945` |
| `lib/data/repos/api_budget_repo.dart` | `BA62D4AED6FB02BC4174CF5530BA43B62B3210FAB643831B45494F6EB2400E95` |
| `lib/data/repos/api_category_repo.dart` | `0AED76A422D3665953472B0F8806187E4CC14EF6A343BFE6E33CA57E51C5CF06` |
| `lib/data/repos/api_notification_repo.dart` | `093C4D18E9280203A647FADD2A15931FBC4DA8B26ECFACCCA45FFDFBDC8BEFB6` |
| `lib/data/repos/api_template_repo.dart` | `6D44D884C094C6A5DC538866DD22571A982A3E943EA48343DB5B5847DE8DD428` |
| `lib/data/repos/api_transaction_repo.dart` | `BA52884DADD1C2C4A0E97BB990837B138A1EB797E65FAE81094B53D1C39C8B7A` |
| `lib/data/repos/api_trip_repo.dart` | `CB09FCCD4C2B3E5D4C9AB9132DA5F0B18343F2ECBEE0898C06216797409C25FF` |
| `lib/data/repos/api_wallet_repo.dart` | `5C2E7977ED952A332B1021E5AB4C2901B36FFFDA13F69269CE0288B10DFDBF70` |
| `lib/data/repos/mock_auth_repo.dart` | `D14D47765B18EA353FCBB1B6486925CDAB46AB02269551C141711CB481FAE55E` |
| `lib/data/repos/mock_budget_repo.dart` | `6586F3CADE61FB12ED33D3E8EA09D2F05B8EA4D79F84154BF15CAC905EF5DF9C` |
| `lib/data/repos/mock_category_repo.dart` | `58C7968C0F5B2427DB246D0A4F892B0EE1821979D1A8661D3E7118A2B44A78F0` |
| `lib/data/repos/mock_notification_repo.dart` | `62A949069BD7F76DEB8180743A59938332F92981E5D589206C13BEFEBE9F4781` |
| `lib/data/repos/mock_template_repo.dart` | `718B7C2B7F28C305F5171068A2D0EAC02560B31261D74144153DFAF5A8013156` |
| `lib/data/repos/mock_transaction_repo.dart` | `3A53EE6A5AFBB1A7B09CF8E5485BC134D5585CAAADD8FE6D9075687725AEE280` |
| `lib/data/repos/mock_trip_repo.dart` | `32CEE5ACC01F2D7B9A9D2301768AC1D5F8C36576D1AC4DC5B04306FACFBF9B8C` |
| `lib/data/repos/mock_wallet_repo.dart` | `8644CD5A0607C53E738C7B2D84755046D69C7B0A2B3C0C8B6E09AF72766D4B7B` |
| `lib/domain/entities/activity_template.dart` | `D3EEEF67689B1D7E5593E0FF39276ED7C90591FDC62675418160A2AFC16C997B` |
| `lib/domain/entities/budget.dart` | `6D6C655D6770DD6DFCBA48AF126C877122AB9AA353DF78A61CF47B17718ABCAE` |
| `lib/domain/entities/category.dart` | `63F365CF27CF6F535B3CF9C131FD40779B01FC2236FFB0391875F42D7DE14DB9` |
| `lib/domain/entities/notification_item.dart` | `938EDA473D6C79A2B160119AE00A2705198428B0809246B20DD9F2E1E949A19F` |
| `lib/domain/entities/transaction.dart` | `62485B04CC9AD992D39A988CFEA74175C4186645259EA4A0279619954D4BD18B` |
| `lib/domain/entities/trip.dart` | `87D22229CE42FB54BC8578688F061B06EE8C9046722B91E6E6418630FED6D5BE` |
| `lib/domain/entities/user.dart` | `AC26E1A8CEBE714B3DC5195CF9C517F178EF6124AD849468F82BEA1D0A46383F` |
| `lib/domain/entities/wallet.dart` | `7524066B1F1FCFFA4E7DB595B2363D2A26C064EB5BFCBB2B56CB7D4212BED658` |
| `lib/domain/repos/auth_repo.dart` | `1DF4561FC815002C57AFE14A065614686727DFB7DC069CC61CD250C59F17786D` |
| `lib/domain/repos/budget_repo.dart` | `323A999046685062D2A46860E8228D47CE8F1DAE093F0A658F650A271A4FDD0F` |
| `lib/domain/repos/category_repo.dart` | `35AB172528A6DC9825A99DA3423FD7B8EC53B892347E28B39D1E5FEFA94D513C` |
| `lib/domain/repos/notification_repo.dart` | `F7012787AE7448595617E025C58FACAE3CF9E3C97DB1A24731DB2265DC6B1052` |
| `lib/domain/repos/template_repo.dart` | `684773882CB0AFE4784F8173D8836D984D822792F1CBC468815182632A9ED2C7` |
| `lib/domain/repos/transaction_repo.dart` | `049F3B8004690840DE47CF55C804302FF61F46E69BA5772799080BC99EAEE7CF` |
| `lib/domain/repos/trip_repo.dart` | `E59692DC24EF72E36CCD00FC59E42BF8E748FE57BA12D681EB59E88091384E65` |
| `lib/domain/repos/wallet_repo.dart` | `1DCA5ABFCB1965C9694A47B888FD8F42DF33B523EEF9B48F963878538D01D6D8` |
| `lib/domain/usecases/budget_usecases.dart` | `71271EC4A37ECC947C40D399F8E7F2F9E787605DA0A1B3F6D23EAB02548A2CAA` |
| `lib/domain/usecases/dashboard_usecases.dart` | `FA1ED9F29AA532072B4071F84504630CC6E06F74D02C384752E52D40C7411DB4` |
| `lib/domain/usecases/transaction_usecases.dart` | `AC96B55344A6C88B6FC122E028A181216FC112F0ACE4B9E7992F9CA559D8363B` |
| `lib/features/ai_buddy/data/models/buddy_chat_message.dart` | `CA29D4EB0AE0C8BB60A43590F72F817BECBFFCAD076B1B0DBF172F15C182D7B6` |
| `lib/features/ai_buddy/data/repos/api_buddy_repo.dart` | `4E098B816936E04A2B02ED484777AD76FF38C9B5B0B29F42D7C1500D21A27DE4` |
| `lib/features/ai_buddy/domain/repos/buddy_repo.dart` | `2997011BC4462E5B3C7E81D730291198DE7C659FCFB9201ADB51954DA00C912E` |
| `lib/features/ai_buddy/presentation/controllers/buddy_controller.dart` | `9B9E137AB7E0914C4D6064FC04B648F3932DBB14E111BEEA0BDAE2ABB1BFDFF7` |
| `lib/features/ai_buddy/presentation/pages/buddy_chat_page.dart` | `DF66CF3BE2215916906A66DF992EA151019775895E8167D0609DC7E6398627F3` |
| `lib/features/ai_buddy/presentation/widgets/buddy_action_card.dart` | `CDE72383E34B6AEE839EAA6E3C7B3C485B2BCCAD8867B50725FBC751D68E15D3` |
| `lib/features/ai_buddy/presentation/widgets/buddy_chat_sheet.dart` | `8A19D5474004E8B59C4AC3DA18415A8595D9CD05B1A3A743F0754C208ED97A43` |
| `lib/features/ai_buddy/presentation/widgets/buddy_itinerary_card.dart` | `35187254DAE36C19B8F59BDFFF5FC67C0185DA6F64011C37ABC34590F930E0D2` |
| `lib/features/ai_buddy/presentation/widgets/buddy_place_card.dart` | `366E3C9BB9BAAF3C06B3EDF46EA7A343F41717AA6E41EF7E3AA734033861A7A9` |
| `lib/features/ai_buddy/presentation/widgets/buddy_quick_chips.dart` | `19C702F5DFF18B0F0AFA4384683E0ECC92487F450A47811EAE1D72F107A1ABDB` |
| `lib/features/ai_buddy/presentation/widgets/floating_buddy_mascot.dart` | `E39E9DFD4991947CD1CA9839F802EF08D4062B6F757D79F6785AE96F5A867CA2` |
| `lib/features/auth/presentation/controllers/auth_controller.dart` | `01859ED6DEA789C310C7AEAC7A170413F6E4D7B3A4D40559293471A23B06ED4F` |
| `lib/features/auth/presentation/pages/login_page.dart` | `15154DDF27732445A402DB79431F84B6CC3A1DEDF379A295A24A0BC82EEC885C` |
| `lib/features/auth/presentation/pages/profile_page.dart` | `8BFC8EC5BB152960CA5FC238591C984BC530AE94EDB8C478EACB13C575C65BDD` |
| `lib/features/auth/presentation/pages/register_page.dart` | `7953A24DB13FF35CF8E40A8BCFECA2E550AD87499DC7CEA9B71DAF5E529A5F9B` |
| `lib/features/auth/presentation/widgets/floating_financial_cards.dart` | `08E9FFACB88675C7131BF70E9DDD3DC4E155882A7D73CBB9BA899E784821C6F7` |
| `lib/features/budgets/presentation/controllers/budget_controller.dart` | `13C51D8D770E1535C97BDA863D71A71C40C1EB12D4315C1139A0F662E5EC25E3` |
| `lib/features/budgets/presentation/pages/budgets_page.dart` | `2AEC0749EFBABE2D92B8E6DFB3F561DB64F412AF62DBEB970EBBE938FB53DB5E` |
| `lib/features/categories/presentation/controllers/category_controller.dart` | `54B6C4F0004849E783D733A7B6861F8478CC7CAB198F0944976BEAA3E17C3688` |
| `lib/features/dashboard/presentation/controllers/dashboard_controller.dart` | `E7999DC36E8647255D786D82EC91FABF1E7EFCB63AAFC01B9FA354B6813F398E` |
| `lib/features/dashboard/presentation/pages/dashboard_page.dart` | `1BCBB818E3F4761ADD7870F187AD680A5C3384CE1ED2860A122452FC2DD48F70` |
| `lib/features/dashboard/presentation/pages/home_shell.dart` | `744294326DB91849B0179FBDC858217946911D4F506FE0E9A0BF645AEDFB3754` |
| `lib/features/finance/presentation/pages/personal_finance_page.dart` | `26D731EF050F813E00DA56AF49065FB065E707BFA00C52FE6721DEA2AC49F843` |
| `lib/features/notifications/presentation/controllers/notification_controller.dart` | `46F01CEDF46FFF2BF45B3C8008B7D98DB613CC14E0C12A50F82BF373547CB76E` |
| `lib/features/notifications/presentation/pages/notifications_sheet.dart` | `5E17BDD9FD7204DD0CA8C4B6D1BE1859F600833589318BD6438F54D9425B1EA8` |
| `lib/features/templates/presentation/controllers/template_controller.dart` | `130442BF024D7DF92572F9D5566A3A6F8A93730116772067B4C776BCC162E8F5` |
| `lib/features/templates/presentation/widgets/add_custom_template_sheet.dart` | `8364CCECF60F558976B73194ADFCC78E7361A4C3BC5B166F20D182A711A341E7` |
| `lib/features/transactions/presentation/controllers/transaction_controller.dart` | `FB2A0BC14F1EFF4C5ACF905535BB6DF5C681948303C9544B7A435704AD9D984A` |
| `lib/features/transactions/presentation/pages/record_expense_page.dart` | `23067B8EC8CC3EEF7274B47496B800EC350A600CE367C14C545E6B749DB4EAD0` |
| `lib/features/transactions/presentation/pages/transactions_page.dart` | `7DA877F00EDE42B971F2856B1AA51152CE577F556B80D14EB74FFD1473C551FA` |
| `lib/features/transactions/presentation/widgets/activity_signature_chart.dart` | `06C767112DC9B54BC3A3FA98BCFF9055B5E250CB79BCB7274921B5DBE5195AB1` |
| `lib/features/transactions/presentation/widgets/add_transaction_sheet.dart` | `3BF1BB276B71CDEBB996E661D611AE24C387212002672DDE3FCCD3F40005A145` |
| `lib/features/transactions/presentation/widgets/ai_expense_sheet.dart` | `F0DF377EB1F62AC732462E446156DB80534D05850D699DAB3B7E72C7C516C08C` |
| `lib/features/trips/presentation/controllers/event_workspace_controller.dart` | `1A4FABC82AC7DAFE56080AF713B6A3A3E5AB755511C6B0232EA17402ED1B27D4` |
| `lib/features/trips/presentation/controllers/trip_controller.dart` | `7A68CDCAB89505E774DD16DE5B6557A9078BF6E8DB21E17493207F250A22E7B9` |
| `lib/features/trips/presentation/pages/trip_detail_page.dart` | `EB03478513F12D9D1CA7AEE85C31ED7BBB128A6CE3D3EBE5B143D3638D5BCE1A` |
| `lib/features/trips/presentation/pages/trips_page.dart` | `5F2CA51C1A5A6E625D781719CB6298CCD82BA8E8856F101E3F36CCA0FC71D462` |
| `lib/features/trips/presentation/widgets/add_trip_member_dialog.dart` | `0FC9C9A33EE540449CFD19214BBF72FDDFA83710F51B11ECABA8ACE61629F301` |
| `lib/features/trips/presentation/widgets/add_trip_sheet.dart` | `0F1C1016B13F7E28BA8808852CC5D292A9D385D29EAC759DADB73FE7899C7D8B` |
| `lib/features/trips/presentation/widgets/event_cover.dart` | `993F21FF1D7F46A4E0DA6146D924F41DB28171C9811408FF74F50F771B7FFD2F` |
| `lib/features/wallets/presentation/controllers/wallet_controller.dart` | `E2C1C57CFD01AE7BBEF3A670A53273DBC55E3CA3E0DFE447E1AE6DA4E7C10769` |
| `lib/features/wallets/presentation/pages/wallets_page.dart` | `29E4DA0AEE90BECFFD4F63E8CE19DD433F07623023B57D7D51AB3F296BBEFD31` |
| `lib/features/wallets/presentation/widgets/wallet_card_stack.dart` | `86688F1C8417429CEF9A0A63794269C0128C259241149FE94B3E99A8B0C51073` |
| `lib/main.dart` | `A54C13119F8092501422A26234BD0D15E0C526BE4F4488783154FD15560C6F33` |
| `pubspec.yaml` | `6BF879F89BEA7B8EE6C4E71DCFF8B7C5A12FC6E5D1241DE10A50404BFAAE28C5` |

**Final integrity comparison, 2026-12-01 10:22:11 +07:00:** all 123 lib Dart files and pubspec.yaml still match their beginning hashes. The same three concurrent test/document changes listed above remain; no additional baseline file was added, removed or changed. Final Git status adds only this audit report to the starting path/status list. Branch and HEAD were unchanged at the last Git identity check.

**Audit stops here for human review. No remediation was implemented or promoted.**

