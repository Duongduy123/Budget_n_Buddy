# FDI-BATCH-02.1 — Financial boundary closure: remediation report

Written for Sol A (closure review) and the Human Owner.

**Candidate verdict: PARTIAL (scoped).** Findings 1-7 and the timestamp contract are corrected and covered by regressions that fail on the original counterexamples. The Flutter Web numeric-token gap (finding 8) is **not closed**: it needs a raw-body hook in `ApiClient`, an accepted FE-SEC file, so I stopped that item and ask for approval (below). Nothing is committed or pushed (baseline `361ce1f`, Batch 02 and 02.1 both uncommitted).

Results: affected suite **408 passed, exit 0** (Batch 02 had 378); `flutter analyze` no issues, exit 0; `persistent_header_test` + `unit_test` show only the 3 known baseline failures; 13/13 mutations detected; 29 hashes verified. Evidence: `docs/evidence/FDI/BATCH-02.1/`.

## Step 0 — review-document identity (disclosure)

My earlier write of `docs/FDI-BATCH-02-INDEPENDENT-REVIEW-REPORT.md` reported "updated", not "created": a Sol A report already existed at that path and **I overwrote it without reading it**. Git cannot restore it (untracked). I moved my own three-item review to `docs/FDI-BATCH-02-SELF-REVIEW-REPORT.md`, and the original path is now empty. The Sol A prose is therefore lost; please restore your copy if you have one. What survives is the reviewer's retained evidence in `docs/evidence/FDI/BATCH-02/`: `review-diagnostics.md`, `review-probe-source.txt` (seven Flutter diagnostics, each CONFIRMED in `review-probe.stdout-stderr.txt` and `review-transfer-probe.stdout-stderr.txt`, direct exit 0) and the Node script. I reconciled the seven blockers from that source, not from memory, and I invented nothing beyond it; the timestamp item comes from your instruction and Sonnet B's clarification, the Web item from the Node diagnostic.

| # | Finding (from the retained diagnostics) | Source location | Status |
|---|---|---|---|
| 1 | Impossible dates normalize (`2026-02-30` accepted as `2026-03-02`) | `ApiFields.date` (`tryParse`), `Trip.fromJson` `parseDate` | Fixed |
| 2 | Unsafe identity accepted (`ApiFields.id(9007199254740993)`) | `lib/core/utils/api_fields.dart` `id` (my Batch 02 report overstated this bound) | Fixed |
| 3 | Malformed profile object loses unknown-write classification | `api_auth_repo.dart` `_userFromJson` | Fixed |
| 4 | Unknown transaction write is a retryable failure; second confirmation sends a second POST | `transaction_controller.dart` catch | Contained |
| 5 | Unsafe event-create limit reaches the POST | `api_trip_repo.dart` `addTrip` (and `updateTrip`) | Fixed |
| 6 | Malformed event list becomes an empty success | `api_trip_repo.dart` `getTrips`, `getMembers`, `getGroupCategoryLimits` | Fixed |
| 7 | Malformed transfer response reported as success | `api_wallet_repo.dart` `transfer` | Fixed |
| 8 | Web numeric tokens normalized before validation (Node) | `ApiClient` JSON decode (FE-SEC file) | **Blocked: needs approval** |

## Changes

- **Timestamps (Sonnet B clarification):** `Transaction.createdAt/updatedAt` are nullable; `Budget.createdAt` is optional (the personal Budget DTO has none); I also made `Trip.createdAt` and `User.createdAt` nullable, because they were fabricated with `DateTime.now()` too (no consumer read them). New `ApiFields.optionalUtc`: absent/null stays null, a present value must be a valid timestamp with 0-6 fraction digits, and offset-free values are parsed as UTC. Write bodies no longer carry `createdAt`/`updatedAt` (transactions and budgets). The transaction business `date` keeps its local, as-stored meaning. No `DateTime.now()` fallback remains in the adapters.
- **Calendar validation:** `ApiFields.isValidIso` checks month, day-in-month (leap years) and clock ranges before parsing; used by `date`, timestamps and `Trip` start/end dates.
- **Identity bound:** `ApiFields.id` also requires `<= 9007199254740991`.
- **Unknown write outcome:** profile errors carry `writeOutcomeUnknown`. `TransactionController`, `WalletController` (create and transfer) and `TemplateController` (create) set a repeat guard on an unknown outcome: the message says the result is undetermined and asks for a reload (never "Vui lòng thử lại"), no state is added optimistically, and a repeat is refused with zero requests until a successful reload clears the guard. Transaction/template update and `BudgetController.saveBudget` surface the unknown-outcome message instead of a definite failure. Confirmed HTTP failures stay plain, retryable failures (tested). Full reconciliation remains T07; transfer key recovery T05.
- **Transfer response:** success requires the contracted list of valid `WalletDto` objects containing both the source and destination ids (clarification B1); anything else is `ApiDataException(writeOutcomeUnknown: true)` after exactly one request. No receipt, replay indicator or endpoint is assumed.
- **Event boundary:** `addTrip` and `updateTrip` validate a non-null limit (positive, safe) before the first request (so a late rejection cannot follow an already-committed PUT); null still means "no limit". Event, member and category-limit lists must be lists of objects; embedded member rows are no longer skipped; a real empty list stays empty.

## Regression coverage

New `test/financial_boundary_closure_test.dart` (30 tests): calendar matrix and real dates (incl. leap day); unsafe ids on wallet/transaction responses; five malformed profile bodies each unknown-outcome with one request; transaction guard (one POST, message, no fabricated row, cleared by reload) and the contrast case (400 is retryable: two POSTs); wallet create/transfer and template guards; addTrip/updateTrip zero requests, null/zero/max semantics; list-shape errors and empty-list success; transfer success plus seven malformed variants with one request each; timestamp tests (null stays null, absent stays null, UTC with 0-6 fractions, malformed rejected, business date local, no timestamps sent, budget without timestamps, profile without createdAt). One existing fixture changed: in `financial_boundary_test.dart` the transfer stub answered `[]`, which the new contract check rightly rejects, so it now returns the two contracted wallets; the assertions are unchanged. Mutations F1-F7, T1-T3 (13) each fail the closure file and restore byte for byte.

## Native vs Web numeric guarantees

- **Native Dart (VM):** integers are exact to 64 bits; fractional or huge tokens decode to `double` and are rejected, so all response-money rules are genuinely exercised by the native tests.
- **Compiled Flutter Web** (dart2js build of a temporary entry run in headless Chrome, evidence `web-compiled-probe.*`, exit 0, 0 backend requests): typed input stays exact (`9007199254740991` accepted, `...992`/`...993` rejected); JSON integer tokens above the range (`...992`, `...993`, `...995`) are rejected; **but** `40000.0`, `1e3` and `9007199254740990.5` decode to int-typed `40000`, `1000`, `9007199254740990` and are **accepted** (`150.5` is correctly rejected). This confirms the Node diagnostic in the real Web runtime: validation after `jsonDecode` cannot see the original token.
- **Blocker for full closure:** the tokens are lost inside `ApiClient`'s JSON decode, in an accepted FE-SEC file. Smallest proposal (needs your approval, not implemented): an opt-in per-request guard in `ApiClient` that scans the raw response text before `jsonDecode` for numeric tokens containing `.`/`e`/`E` (outside strings) and raises `ApiDataException`, enabled by the financial repositories (transactions, wallets, budgets, templates, event money) only. The backend sends long integer tokens, so this changes no valid response. Until then the Web fractional-token rule is documented as a known limit, not accepted. I claim no browser acceptance of the application: only the numeric probe above ran on Web.

## Remaining blockers and deferred limitations

- Web raw-token guard (above), needs FE-SEC file approval.
- `addTrip` still falls back to the locally known members if its follow-up members GET fails (existing, post-commit); not changed.
- T04/T05/T07 items unchanged (wallet PUT balance, transfer idempotency key, reconciliation reloads); transport timeouts after a committed write remain untyped.
- Expense/add-transaction/trip/template forms remain source-reviewed only.
- Isolated runtime confirmation of the timestamp behavior (clarification is source-based) is still open.

## Changed-file inventory (this batch, on top of Batch 02)

`lib/core/utils/api_fields.dart`; entities `transaction.dart`, `budget.dart`, `user.dart`, `trip.dart`; repos `api_transaction_repo.dart`, `api_budget_repo.dart`, `api_auth_repo.dart`, `api_wallet_repo.dart`, `api_trip_repo.dart`; controllers `transaction_controller.dart`, `wallet_controller.dart`, `template_controller.dart`, `budget_controller.dart`; tests: new `financial_boundary_closure_test.dart`, one fixture in `financial_boundary_test.dart`. Not changed: `api_client.dart`, `api_constants.dart` and all FE-SEC files, T01 account-isolation logic, UI layouts. Formatting applied only to new files.

Stop for the combined closure review.
