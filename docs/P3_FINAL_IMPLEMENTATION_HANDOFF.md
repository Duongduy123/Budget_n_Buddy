# Budget&Buddy — P3-FINAL Implementation Handoff (UI/UX checkpoint)

**Date:** 2026-11-30 · **Branch:** `refactor/duy/theme` @ `15fd786` + **uncommitted** work (nothing committed or pushed).
**Purpose:** close the visual implementation phase and give frontend–backend integration a stable starting point.
**Status:** UI/UX **approved and locked** by the product owner. This file supersedes `P3_FINAL_REVIEW_HANDOFF.md` for everything after 05A; it does not repeat design specs.
Documentation only: no source, test or dependency was changed while writing it, and no analyze/test/browser run was repeated.

---

## 1. Approved designs and locked components

| Area | Approved design | Notes |
|---|---|---|
| Home | Serene Aurora | unchanged since 03 |
| Activity | Aqua Pearl | sticky filter strip is opaque when scrolled (06A) |
| Wallet | Design 3, Aurora Aqua | header theme-aware in dark mode (06A) |
| Profile | Sage Porcelain | unchanged |
| Event list | Golden Horizon | whole-card hover/focus/press state layer (06A) |
| **Event Details** | **Golden Journey Workspace** | cover hero, Golden Horizon budget summary, tabs Tổng quan / Thành viên / Chi tiêu, fixed "Thêm chi tiêu" action, management menu (06B) |
| Finance | Glacier Teal | unchanged |
| Navigation | Shared dock on Wallet and Event list; **none** on Event Details (dedicated bottom action) | 05A / 06B |
| **Expense entry** | **One unified flow**: dock "+" and Event Details open the same four-option selector | 06B.1 |

**Locked — change only with a new authorization:** Login; `FinancialCardSurface` and its P3.2 parts; production typography; 430 dp shell (`BbCanvasShell`); dock internals; page recipes in `docs/design/PAGE_ATMOSPHERE_RECIPES.md`; the Golden Journey reference (`docs/references/BudgetBuddy-Golden-Journey-Workspace.html` plus three PNGs). Rules that still hold: no runtime `BackdropFilter`, no new dependencies, no idle animation.

### Event Details behaviour (locked)
- **Leader badge** "Trưởng nhóm" derives from `TripMemberDto.role == 'OWNER'` (or `isOwner`), never from list position or `createdBy`.
- **Budget summary:** with a limit it shows total, spent, remaining, %, "Dự kiến/người" (labelled as not a debt). With a null/0 limit it is **tracking-only** (no remaining, no %). Over budget shows "Vượt ngân sách".
- **Money semantics:** only `outstandingPayable` ("Còn nợ") and `outstandingReceivable` ("Chờ nhận") are debt. `netBalance` and `fairShare` are never shown as debt. Inactive members appear under "Đã rời nhóm".
- **Data disclosure:** a small "Dữ liệu demo" chip appears only when the data source provides no event-wide ledger (mock/session mode).
- **Management menu:** "Chỉnh sửa ngân sách" (leader only, a UI decision; backend stays the authority) and "Xóa sự kiện" with confirmation.

### Unified expense entry (locked)
- Event Details → `AddExpenseModeSheet.show(context, tripId: <event id>)` → same four options (Nhập thủ công, Quét hóa đơn, Giọng nói, Phân tích văn bản).
- `RecordExpensePage` with an event context: project dropdown preselected with the real event and disabled; "Đánh dấu là" forced to the existing value `Chi tiêu sự kiện` and disabled; save always sends the locked `tripId` (plus `paidByUserId`). AI candidates carry no event field, so AI output cannot override it.
- Save → `TransactionController.addTransaction` → `POST /api/transactions`. "Lưu & thêm tiếp" keeps the context. After return, Event Details reloads ledger and member summaries silently and keeps the selected tab.
- The global flow (dock "+") is unchanged: editable, defaults to "Chi tiêu cá nhân".

## 2. Implementation status

| Task | Verdict | Report |
|---|---|---|
| P3-FINAL-01 … 05A | completed | `P3_FINAL_REVIEW_HANDOFF.md` |
| 06 Independent review | PARTIAL → findings fixed in 06A | `P3_FINAL_06_REVIEW_REPORT.md` |
| 06A Task A (Wallet dark header, Event card state layer, Activity sticky strip) | approved | `P3_FINAL_06A_TASK_A_REPORT.md` |
| 06B Task B (Golden Journey Workspace) | PARTIAL PASS, approved | `P3_FINAL_06B_TASK_B_REPORT.md` |
| 06B.1 Unified expense entry | PARTIAL PASS, approved | `P3_FINAL_06B1_REPORT.md` |
| **07 Performance** | **NOT STARTED, blocked** | `docs/tasks/07_performance-regression.md` |

## 3. Relevant source files

| Purpose | File |
|---|---|
| Event Details page (~2,100 lines) | `lib/features/trips/presentation/pages/trip_detail_page.dart` |
| Event workspace state (loading/ready/error, stale-response guard) | `lib/features/trips/presentation/controllers/event_workspace_controller.dart` (new) |
| Shared cover rule + backdrop (list and details) | `lib/features/trips/presentation/widgets/event_cover.dart` (new) |
| Event list (state layer, cover delegation) | `lib/features/trips/presentation/pages/trips_page.dart` |
| Shared expense form (event lock) | `lib/features/transactions/presentation/pages/record_expense_page.dart` |
| Four-option selector (unchanged) | `AddExpenseModeSheet` (in the transactions widgets) |
| Activity sticky strip | `lib/features/transactions/presentation/pages/transactions_page.dart` |
| Wallet header | `lib/features/wallets/presentation/pages/wallets_page.dart` |
| Entities | `lib/domain/entities/trip.dart` (`EventMemberSummary`), `transaction.dart` (`Transaction.fromJson`) |
| Repos | `lib/domain/repos/trip_repo.dart` (`getEventTransactions`, `getMemberSummaries`), `data/repos/api_trip_repo.dart`, `data/repos/mock_trip_repo.dart` (returns `null`) |
| Tests | `test/p3_final_06a_test.dart` (3), `test/event_workspace_test.dart` (13), `test/event_expense_entry_test.dart` (7), `test/trip_api_test.dart` (fake repo updated) |

## 4. Latest validation evidence (as reported at the end of 06B.1; not re-run for this checkpoint)

| Check | Result |
|---|---|
| `flutter analyze` | No issues |
| `flutter test` | **222/222** pass |
| Browser (mock-data release build, exact-size iframes) | Event Details at 360×800, 390×844, 430×932, 1280×800; selector from Event Details, locked form, cancel, 390×844 and 1280×800; no console errors |
| Evidence folders | `docs/screenshots/p3-final-06/`, `-06a/`, `-06b/`, `-06b1/` (plus earlier `-05a/`) |

## 5. Remaining integration limitations

1. **Live backend expense submission is NOT VERIFIED.** No authenticated event expense was ever sent to a real backend. Evidence is the published OpenAPI schema, fake-repo tests (exactly one transaction with `tripId` and `paidByUserId`) and unchanged request shape versus the legacy sheet.
2. **Live event ledger and member summaries are NOT VERIFIED.** `GET /events/{id}/transactions` and `/members/summary` were checked against OpenAPI only. Outstanding payable/receivable, historical members and the real-ledger path (no "Dữ liệu demo" chip) are exercised only with fakes.
3. **OCR and voice end-to-end browser verification is incomplete.** The image picker and microphone dialogs cannot be driven in the test browser; those modes are covered by code inspection and by opening the form with image/voice drafts. A real browser save was also not completed (typing into Flutter web fields was unreliable); saving is covered by widget tests.
4. **Event listing settlement data source.** `trips_page.dart` still computes settlement from the signed-in user's personal transactions, not the event-wide ledger, so list-level settlement can differ from Event Details.
5. Mock mode has no event-wide data: Event Details falls back to the session-local list and discloses "Dữ liệu demo".
6. The event ledger endpoint has no pagination in OpenAPI; the UI pages locally (40 rows + "Xem thêm").
7. Backend wallet capacity (8) is enforced only in the frontend; not confirmed on the server.
8. No UI to edit event name or dates (none existed before). Budget-edit gate for the leader only is a UI decision to confirm.

## 6. Known technical debt

| Item | Detail |
|---|---|
| **Legacy expense sheet still has an active consumer** | `AddTransactionSheet` (`lib/features/transactions/presentation/widgets/add_transaction_sheet.dart`) is no longer used by Event Details but `ai_expense_sheet.dart` still calls it (lines ~285 and ~520). It was therefore not deleted. |
| **Category encoding on the legacy path** | The legacy sheet shows corrupted category labels (mis-encoded text). The unified form reads categories from the category controller and is not affected; paths through the legacy sheet still are. Not investigated further. |
| **Shared selector dark-mode readability** | The `AddExpenseModeSheet` option titles are dark on dark in dark mode, in the global flow as well. Dark mode was not redesigned. |
| **Dark-mode section titles** | Home, Event, Finance and some Profile row titles are dark-on-dark; identical in the pre-migration baseline (P2-5 in the 06 report). Light recipe surfaces stay light in dark mode by design. |
| **Note suffix** | When a form is classified as an event expense, the form appends "Chi tiêu sự kiện" to the note (existing behaviour, left alone). |
| **Weekly chart label collision at 430 dp** | Pre-existing, found in 06. |
| **Navigation back-stack** | Dock taps from Wallet/Event list clear the stack and rebuild `HomeShell`. |
| **Parity limits** | No numeric pixel diff against the HTML references; ribbon/arc geometry is a visual match only; no WCAG contrast measurement; text scale beyond default not tested. |
| **Legacy classification default** | `ExpenseDraft.markAs` defaults to personal; the event lock overrides it only when an event is set (a regression that the browser caught, now tested). |

## 7. Pending: GroupBudget domain generalization

Deliberately **not implemented**: no standalone GroupBudget, no schema or API-contract change, no Home "Nhóm chi tiêu" routing change. Event Details is the only group-spending surface today. When the domain model is generalized (an Event is currently the group container), expect to revisit: `EventWorkspaceController`, `EventMemberSummary`, the Event list settlement source, the leader/budget-edit permission, and the `Chi tiêu sự kiện` classification value. Needs a backend decision first.

## 8. Deferred: performance verification (P3-FINAL-07)

Not started and still blocked until explicitly authorized. No frame-time, jank, memory or shader measurements exist for any of the six pages or the new Event Details (large page, tabs inside a pinned header, up to 40 rows plus "Xem thêm"). Cold start and the occasional blank first iframe load seen in 05A are uninvestigated.

## 9. Git checkpoint

### Intended changes (11 modified, tracked)
`lib/data/repos/api_trip_repo.dart`, `lib/data/repos/mock_trip_repo.dart`, `lib/domain/entities/transaction.dart`, `lib/domain/entities/trip.dart`, `lib/domain/repos/trip_repo.dart`, `lib/features/transactions/presentation/pages/record_expense_page.dart`, `.../transactions_page.dart`, `lib/features/trips/presentation/pages/trip_detail_page.dart`, `.../trips_page.dart`, `lib/features/wallets/presentation/pages/wallets_page.dart`, `test/trip_api_test.dart`
(+2,399 / −617 lines; `trip_detail_page.dart` is a rewrite.)

### Intended new files (untracked)
- Source: `lib/features/trips/presentation/controllers/event_workspace_controller.dart`, `lib/features/trips/presentation/widgets/event_cover.dart`
- Tests: `test/event_workspace_test.dart`, `test/event_expense_entry_test.dart`, `test/p3_final_06a_test.dart`
- Docs: the four task reports, `P3_FINAL_REVIEW_HANDOFF.md`, this file, and the design doc updates (`docs/design/README.md`, `docs/design/PAGE_ATMOSPHERE_RECIPES.md`)
- References supplied by the owner: `docs/references/BudgetBuddy-Golden-Journey-Workspace.html` and `Golden-Journey-{Overview,Members,Expenses}.png`

### Verification artifacts
`docs/screenshots/` — about 23 MB across five task folders (88 files). They are evidence, not product. **Decision for you:** commit them (they are the persistent record the reports cite) or keep them out of the commit and archive elsewhere; the recommended staging below excludes them to keep the commit reviewable.

### Unrelated modifications
**None found** among tracked files: all 11 modified files belong to 06A/06B/06B.1. (An earlier accidental `dart format` over 17 unrelated files was reverted in 06B; `git diff --stat` shows only the files above.) Git warns that `record_expense_page.dart` will convert LF to CRLF on next touch; this is a line-ending setting, not a content change.
Ignored and untouched: `.env`, `.dart_tool/`, `build/`, `.agents/`, `.claude/`, `.vscode/`, the design zip files and the unpacked `BudgetBuddy-Design-*` folders. Nothing to stage from these; no secret is staged.

### Suggested commit message
```
feat(event): Golden Journey Workspace and unified event expense entry

- Redesign Event Details: cover hero, budget summary (tracking-only and
  over-budget states), Tổng quan/Thành viên/Chi tiêu tabs, fixed add action,
  management menu, OWNER-derived leader badge.
- Add EventWorkspaceController and read-only repo methods for the event
  ledger and member summary (mock returns null; session fallback labelled
  as demo).
- Reuse the global expense selector from Event Details and lock the event
  and "Chi tiêu sự kiện" classification through the shared form.
- Fix Wallet dark-mode header, Event card state layer and Activity sticky
  strip.
- Add 23 tests; analyze clean, 222/222 passing.

Not verified: live backend submission, real event ledger/summaries,
OCR/voice end to end in a browser.

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>
```

### Exact files recommended for staging
```
git add lib/data/repos/api_trip_repo.dart \
        lib/data/repos/mock_trip_repo.dart \
        lib/domain/entities/transaction.dart \
        lib/domain/entities/trip.dart \
        lib/domain/repos/trip_repo.dart \
        lib/features/transactions/presentation/pages/record_expense_page.dart \
        lib/features/transactions/presentation/pages/transactions_page.dart \
        lib/features/trips/presentation/pages/trip_detail_page.dart \
        lib/features/trips/presentation/pages/trips_page.dart \
        lib/features/wallets/presentation/pages/wallets_page.dart \
        lib/features/trips/presentation/controllers/event_workspace_controller.dart \
        lib/features/trips/presentation/widgets/event_cover.dart \
        test/trip_api_test.dart \
        test/event_workspace_test.dart \
        test/event_expense_entry_test.dart \
        test/p3_final_06a_test.dart \
        docs/P3_FINAL_IMPLEMENTATION_HANDOFF.md \
        docs/P3_FINAL_REVIEW_HANDOFF.md \
        docs/P3_FINAL_06_REVIEW_REPORT.md \
        docs/P3_FINAL_06A_TASK_A_REPORT.md \
        docs/P3_FINAL_06B_TASK_B_REPORT.md \
        docs/P3_FINAL_06B1_REPORT.md \
        docs/design/README.md \
        docs/design/PAGE_ATMOSPHERE_RECIPES.md \
        docs/references/BudgetBuddy-Golden-Journey-Workspace.html \
        docs/references/Golden-Journey-Overview.png \
        docs/references/Golden-Journey-Members.png \
        docs/references/Golden-Journey-Expenses.png
```
Optional second commit for evidence: `git add docs/screenshots/` (23 MB). Do not use `git add -A`.
