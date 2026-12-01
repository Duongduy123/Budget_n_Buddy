# FINAL delivery progress record (compact; updated as work proceeds)

Baseline HEAD 6571d3b; Batch 03 dirty delta preserved. Plan: docs/FRONTEND_FINAL_DELIVERY_PLAN.md.
Rule: no commit/push, no backend change, no reruns of accepted tests without reason.

## Checklist
- [x] P1 B03-R1 recovery 400/404 keeps record
- [x] P1 B03-R2 restoration readiness + conditional conflict save
- [x] P1 B03-R3 owner/wallet validation at entry
- [x] P1 B03-R4 membership actor/generation fence
- [x] P1 B03-R5 ExactJson for stored op
- [x] P1 unsupported Buddy action guard
- [ ] P2 outcomes/refresh, Event summary, charts, delete refresh
- [ ] P3 expense edit, split consent, payments, category limits, local features
- [ ] P4 Buddy review, Event budget action, parser candidates, inbox, routing
- [ ] P5 consolidated tests, analyze, web check, report

## Log

- P1 DONE (code+tests): store API read/create/update/clear (conditional), TransferOpState.confirmed terminal marker, wallet_controller restore readiness (_Restore), owner/wallet validation, recovery 400/404 keep record; trip_controller _epoch fence; Buddy directExecuteTypes={CREATE_EVENT_BUDGET}, reviewTypes={CREATE_TRANSACTION}; tests appended to financial_mutation_safety_test.dart (P1 group, 47 pass) + buddy_account_isolation_test (FINAL P1 group); web entry now expects 13 checks (NOT yet built/run).
- Existing tests migrated: buddy tests use CREATE_EVENT_BUDGET; _transfer helper loads wallets first; zero-request asserts use net.posts.
- flutter analyze takes ~140s: run rarely (final + once mid).
- [fork] P3.3-5 payments DONE: new member_payment.dart, payment_repo.dart, api_payment_repo.dart, member_payment_store.dart, payment_controller.dart, debts_page.dart (+MyDebtsEntryButton, PendingPaymentsPanel), payment_page.dart, test/payment_flow_test.dart (28 pass); app.dart provides PaymentController (clear/activate/dispose + AppRoutes.debts, onConfirmed refreshes wallets+notifications); profile_page entry; api_constants/app_routes additions. Analyze on own files clean.
- P2 so far: Transaction.inputSource+allocation(mutation-only); analytics trend (MonthlyPoint, one request); half-open weekly buckets; chart expense-only (+same-month budget); FinancialRefresh helper wired in 3 save paths + Activity delete (confirm dialog); DataStatusLine on Activity/dashboard/finance; Activity utilization uses BudgetProgress (official); WriteOutcomeGuard (explicit ack, no GET release) in TransactionController/WalletController(createWallet)/TripController.addTrip; EventSummary + TripController summary cache; trips_page uses summaries + _EventObligationsPanel (PaymentController debts, no local settled toggle).
- P3 payments DONE by fork (28 tests in payment_flow_test.dart); app.dart wired; profile entry done. STILL TODO: MyDebtsEntryButton(eventId) in trip_detail_page settlement area.
- P3 in progress by me: expense_allocation.dart (ExpenseAllocation/SplitMode/ExpenseSplitShare), TripRepo.getTransactionSplits/getEventSummary (fakes patched). NEXT: ExpenseSplitSelector widget, RecordExpensePage edit mode + split, Activity edit button, category-limit editors, local savings, OCR disclosure, Event description removal, bank sync unavailable.
- Tests needing update for new unknown-write semantics: financial_response_boundary_test (~L266-273), financial_boundary_closure_test (~L233-255) (read no longer releases barrier; ack does).
- P3 (me) DONE in code: ExpenseSplitSelector + RecordExpensePage edit mode (existing:) + allocation + provenance (MANUAL/AI) + Activity 'Sửa'/'Xóa' w/ confirmation; TransactionController.fetchCurrent(getById); category limits (CategoryLimitsDialog) personal (budgets_page) + Event (trip_detail_page menu 'Giới hạn theo danh mục', per-category outcomes, retry failed only); setGroupCategoryLimit positive-only (financial_boundary_test updated); local savings fixes; Event description removed; bank sync switch disabled & canSync=false; OCR label disclosure; MyDebtsEntryButton in Event overview.
- TODO next: P4 (Buddy CREATE_TRANSACTION review + CREATE_EVENT_BUDGET typed preview; parser candidates list + strict parse; budget/group-size exactness + nullable rating; inbox refresh + routing), update stale tests (unknown-write semantic), new tests for P2/P3/P4, web entry/build, consolidated run, analyze, report.
- P4 code DONE: strict ApiAiParserService + CandidateReviewPage (all rows retained, per-row status); Buddy: typed CREATE_EVENT_BUDGET preview/confirm, success:false visible, ApiBuddyRepo strict result (eventId required), onActionConfirmed -> TripController.refresh; CREATE_TRANSACTION review path via ExpenseSubmitHooks (beginReviewedSubmit/finishReviewedSubmit, resourceId persisted); parseBudgetText exact grammar + hold step; planner dialog no defaults; nullable rating/estimate; inbox refresh() on open + actor-fenced markRead; notification_target.dart routing (tripId->Event, groupBudgetId only via confirmed association/own debt else unavailable, budgetId matched).
- TODO: SavingsGoalStore extraction + tests; new tests file test/final_delivery_test.dart; web entry; final run; report.
- FINAL: P1-P5 complete (offline). Consolidated run: 660 passed / 2 failed (both baseline at HEAD 6571d3b), analyze clean exit 0, compiled Web 17/17 PASS, 79 input hashes recheck mismatches=0. Report: docs/FRONTEND_FINAL_IMPLEMENTATION_REPORT.md. Not committed. Live verification NOT RUN.
