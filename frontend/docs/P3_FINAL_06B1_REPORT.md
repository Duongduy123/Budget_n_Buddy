# P3-FINAL-06B.1 — Unified Event Expense Entry Flow

**Date:** 2026-11-30 · Uncommitted working tree on `refactor/duy/theme`. **Verdict: PARTIAL PASS** (live backend NOT VERIFIED; OCR and voice input dialogs not driven end to end).

## What changed
Event Details "Thêm chi tiêu" now calls the existing `AddExpenseModeSheet.show(context, tripId: <event id>)`, the same four-option selector as the dock "+". No second form, selector or AI pipeline exists.

| File | Change |
|---|---|
| `lib/features/trips/presentation/pages/trip_detail_page.dart` | `_addExpense` uses `AddExpenseModeSheet`; refreshes the ledger/member summaries afterwards (also after cancel; read-only). Selected tab is not changed. Legacy sheet import removed. |
| `lib/features/transactions/presentation/pages/record_expense_page.dart` | New `_lockedTripId` (taken from the draft's `tripId`). While set: event dropdown and "Đánh dấu là" are disabled, classification is forced to the existing value `Chi tiêu sự kiện`, label is "Sự kiện / Dự án", save submits `_lockedTripId`. Without `tripId` nothing changes. |
| `test/event_expense_entry_test.dart` (new, 7 tests) | |

## Reused / unchanged
`AddExpenseModeSheet` and its four handlers already passed `tripId` into every `ExpenseDraft` (manual, OCR, voice, text, and their failure fallbacks). AI candidates (`ParsedExpenseCandidate`) have no event field, so AI output cannot override the event by construction; parsers, prompts and backend contracts are untouched. Save and "Lưu & thêm tiếp" use the existing `TransactionController.addTransaction`; add-another only clears amount/vendor/notes/receipt, so the event and classification persist. Categories, wallet rules and validation come from the existing form and controllers (no hardcoded ids).

## Actual submission path
`RecordExpensePage._save` -> `TransactionController.addTransaction(tripId, paidByUserId = user.id)` -> `ApiTransactionRepo.addTransaction` -> `POST /api/transactions`, body includes `tripId` and `paidByUserId`. The published OpenAPI `TransactionEntity` has both fields. This is exactly what the old legacy sheet sent, so the association mechanism is unchanged. The separate `POST /events/{id}/transactions/{txId}` attach endpoint is not used (neither before). Existing behaviour kept: the form appends the text "Chi tiêu sự kiện" to the note when classified as an event expense.

## Legacy sheet
`AddTransactionSheet` is no longer used by Event Details but still has other consumers (`ai_expense_sheet.dart`), so it was **not removed**. Its corrupted-label problem therefore still exists in those other paths; the unified flow uses the existing category controller.

## Validation
- `flutter analyze`: no issues. `flutter test`: **222/222** (215 + 7).
- Tests (fake repos): same 4-option selector; manual form shows the real event name, `initialValue` = event id and `Chi tiêu sự kiện`, both fields disabled; cancel creates no transaction and returns to Event Details; text flow keeps the event; save creates exactly one transaction with `tripId`, `paidByUserId`, correct amount; ledger/summaries reload after save; add-another keeps the context; failed submission shows "Không thể thêm giao dịch" and creates nothing; voice/image drafts with an event are locked; global form stays editable and personal.
- **Bug found by the browser, not by my first tests:** the classification showed "Chi tiêu cá nhân" because `ExpenseDraft.markAs` defaults to personal and my fallback never ran. The first test matched text inside the dropdown's item list. Fixed in the form and the tests now assert the selected values. Screenshot of the bug kept as evidence.
- Browser (mock-data web build; 390×844 and 1280×800 confirmed from iframe size): selector opens over the kept tab, manual form shows "Đà Lạt tháng 12" and "Chi tiêu sự kiện" greyed out, back returns to Event Details with no data change; at 1280 the selector opens (existing wide-sheet behaviour of the shared selector). Evidence: `docs/screenshots/p3-final-06b1/`.

## Not verified / limitations
- **Live backend:** NOT VERIFIED (no authenticated event submission was made).
- OCR (image picker) and voice (microphone dialog) were verified only by code inspection and by opening the form with such drafts; the pickers cannot be driven here.
- A real save through the browser was not completed (typing into the Flutter web fields was unreliable); saving is covered by the fake-repo tests.
- The post-save refresh is a full ledger reload; the Event list's personal-transaction based settlement is unchanged (known, out of scope).
- Dark mode: the shared selector titles are dark on dark (existing; same in the global flow).

Stopped at the approval gate. P3-FINAL-07 not started.
