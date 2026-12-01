# FDI-BATCH-02 — T02 exact whole-VND input and T06 strict response validation: implementation report

Written for Sol A (combined review) and the Human Owner.

**Candidate verdict: PASS (scoped)** for FDI-002, FDI-013 and FDI-028 at source and focused-test level. Not claimed: live backend, browser/Flutter Web precision, the full suite, or rendering of the expense, trip and template forms. The T02/T06 implementation is **uncommitted**, awaiting independent acceptance.

- **Accepted local checkpoint:** `361ce1f` (`fix(frontend): isolate account state and remove runtime mocks`), parent `b432838`. Phase 1 verified the 45 accepted CLEAN-01 hashes (0 mismatches), staged only accepted T01/T01.1/CLEAN-01 code, tests, planning documents, reports and sanitized evidence (119 files, no secrets or temp files), recorded acceptance in `docs/P3_FINAL_IMPLEMENTATION_HANDOFF.md` and `docs/FDI-00_REMEDIATION_PLAN.md`, and committed locally; not pushed. No tests were rerun for the checkpoint.
- **Exact implementation baseline:** HEAD `361ce1f`, clean tree at the start of Phase 2.
- **Results:** affected suite **378 passed, exit 0**; `flutter analyze` **no issues, exit 0**; `persistent_header_test` + `unit_test` show exactly the 3 known baseline failures (41 passed / 3 failed). 14/14 mutations detected. Evidence: `docs/evidence/FDI/BATCH-02/`.

## Changed-file inventory

New production (2): `lib/core/utils/vnd_amount.dart` (input validator), `lib/core/utils/api_fields.dart` (strict response readers and `ApiDataException`).

Modified production (18, +278/-289 against `361ce1f`):
- Adapters and entities (T06): `api_transaction_repo`, `api_wallet_repo`, `api_budget_repo`, `api_template_repo`, `api_trip_repo`, `api_auth_repo`; entities `transaction`, `wallet`, `trip`.
- Input paths (T02): `wallets_page`, `record_expense_page`, `add_transaction_sheet` (a second manual expense path found while reviewing scope), `budgets_page`, `personal_finance_page` (budget limit field only), `add_trip_sheet`, `trip_detail_page`, `add_custom_template_sheet`, plus `budget_controller` (save guard).

New tests (3 files, 83 tests): `test/vnd_amount_test.dart` (33), `test/financial_boundary_test.dart` (44), `test/financial_form_validation_test.dart` (6). No existing test needed changes. Untouched: `api_client.dart`, `api_constants.dart` and all FE-SEC files, the T01 controllers (except the budget save guard), UI layout/materials/typography, `pubspec.yaml`.

## T02 implementation

`VndAmount.parse` validates the ORIGINAL text: trimmed, plain ASCII digits only (leading zeros allowed). Signs, decimals, exponents, shorthand ("40k"), grouping punctuation, non-ASCII digits and any other character are rejected, never stripped; empty is "missing", not zero. The safe bound 9007199254740991 is checked on the digit string (length, then lexicographic comparison) before `int.parse`, so no double conversion or truncation establishes validity. Zero and optional fields are endpoint-specific (`allowZero`, `required: false`; an empty optional field is "omitted", bad text is still an error). Results carry localized messages.

Applied to: wallet opening balance (zero allowed, required) and transfer amount (> 0), in dialogs that now keep the typed text, show an inline error and neither close nor submit; expense amount (record page and the add-transaction sheet, > 0); budget total limit (dialogs and controller guard); event total limit; optional event limit and optional template suggestion (empty omitted, otherwise > 0). Repository submission boundaries (`VndAmount.requireValid`) refuse unsafe, negative or disallowed-zero amounts with zero requests for: transfer, wallet opening balance (zero allowed), transaction create/update, budget total (> 0) and category limits (zero allowed), template suggestion, event total and category limits.

**Finding beyond the contract text:** eight money fields used `FilteringTextInputFormatter.digitsOnly`, which silently rewrote pasted `1,000`, `40000.9` or `5000000.5` into another amount before validation could see it (the same class of defect as FDI-002; it surfaced in the budget-dialog widget test). I removed that formatter from the in-scope money fields (budgets, personal-finance limit, template suggestion, expense amount, add-transaction sheet, event limit sheets). Behavior change: letters can now be typed and are rejected with a message instead of disappearing.

## T06 implementation

`ApiFields` provides strict readers: positive integer IDs (also bounded by the safe maximum), exact money (a JSON integer in 0..9007199254740991; signed only where documented), required and optional dates (an absent optional stays null, a present malformed one is an error), and object/list shape (every list row must be an object; nothing is skipped). `ApiDataException` is an explicit data error; for write responses it carries `writeOutcomeUnknown` and says the result is undetermined, so a committed write with an unusable response is neither shown as success nor as a definite failure and, with the one-send transport, is never replayed.

- **Transactions** (also event transactions): `id`, `userId`, `categoryId`, `amount`, `date` required and exact; `walletId`, `tripId`, `paidByUserId` nullable; list, summary, by-id, create and update strict; the duplicate adapter was merged into `Transaction.fromJson`. The summary total must be present (a real 0 stays 0); an absent `categorySpending` is the documented empty map.
- **Wallets:** `id`, `userId` (no fallback owner 1) and `balance` required; malformed rows fail the read.
- **Budgets:** required `id`, `userId`, `year`, `month` (1-12), `totalLimit`; optional `categoryLimits` (absent means none; each needs a valid category and limit, zero kept); 204 for a month without a budget stays `null`.
- **Templates:** `id` and `categoryId` (no fallback 1) required; `suggestedAmount` and `description` nullable.
- **Profile:** a malformed 2xx no longer returns the submitted user as confirmed.
- **Events:** member-summary money is exact (negative allowed only for `netBalance`; an absent figure keeps the existing documented 0); non-list or malformed rows are errors; event and limit values are bound-checked; the existing strict trip ID/date parsing is kept.

**Deliberately not enforced** (not pinned by the contract; T06 says to pin with Sonnet B first): `createdAt` on transactions/budgets (still falls back only when ABSENT; a present malformed value is an error), `updatedAt`, and non-financial defaults (wallet name/type/currency, template name/emoji, title). Event `tripId` and GroupBudget `groupBudgetId` remain separate integer fields; no new ID mixing was introduced.

## Closure mapping

| Finding | Source | Evidence |
|---|---|---|
| **FDI-002** wallet text rewritten | `wallets_page` dialogs, `vnd_amount.dart` | Unit matrix (rejected `-1 +1 1.5 1e3 40k 1,000 1.000`, empty, letters); widget tests: `40000.9`, `-500`, `abc`, `1,000`, empty and overflow keep the dialog and text, show an error and send nothing; zero opening balance is sent as 0; an exact transfer amount is sent unchanged |
| **FDI-028** safe-integer boundary | validator, repository guards, `ApiFields` | `9007199254740991` accepted and sent as a JSON integer with unchanged IDs; `...992` and `...993` rejected before conversion; 64-bit and huge strings rejected; the same bound on every response money field and ID |
| **FDI-013** invented money/identity/dates/empty success | adapters and entities above | Per-DTO matrices: missing, fractional, unsafe, negative or string money; missing or zero IDs; bad dates; non-list and non-object bodies; non-JSON; rows never skipped; profile 2xx; unknown write outcome with exactly one request; valid canonical, zero, nullable and empty responses remain accepted |

## Validation rules and contract references

Main contract "Exact VND inputs and session decision" (manual fields plain digits with surrounding whitespace only; adapters reject non-integer, negative and out-of-range money; safe range 0..9007199254740991; out-of-range responses show a data error) and section 1 (server-issued IDs; zero valid only where allowed, such as a split or opening balance; 204 for a month without a budget); financial contract (transfer `amount`; PUT wallet sends no balance). Conversational AI shorthand is out of scope and unchanged.

## Regression assertions

Zero-request assertions (recording stub transport) for invalid wallet balance, transfer, transaction, budget, template and event amounts; exact JSON integer payloads; documented zero (opening balance, category limit) and null (template suggestion, event limit clear) accepted; controllers: an invalid transfer or budget save returns false with no request and unchanged state; a malformed create returns false with an "outcome unknown" message, one request and no invented wallet; the account-isolation, FE-SEC and API-wiring suites still pass. Mutation checks M1-M14 each make a targeted test fail and restore the file byte for byte.

## Remaining limitations

- Not rendered: the expense page, add-transaction sheet, event limit and template forms; their wiring is covered by source review, the shared validator and repository guards, not widget tests. The budgets page test uses a wide surface because that page overflows at 390 px under the test font (pre-existing).
- Transfer and wallet-delete response bodies are not validated (they return void); the `createdAt` fallback above; the personal-finance goal fields (local only, no request) still parse leniently; AI shorthand and `groupBudgetId` money fields are out of scope; wallet `PUT` still sends `balance` (T04) and transfers still lack an idempotency key (T05).
- A malformed 2xx on a write now reports an unknown outcome, but controllers do not yet reload to reconcile (T07). Flutter Web precision was not exercised in a browser.
- Not run: full suite, live backend, browser. The 3 baseline failures remain (date dependence unconfirmed).

## Notes

- Formatting was applied only to the new files; modified existing files were not reformatted.
- Nothing from this batch is committed. Stop for the combined Sol A review.
