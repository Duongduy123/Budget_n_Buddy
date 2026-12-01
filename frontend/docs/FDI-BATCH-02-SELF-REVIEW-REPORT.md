# FDI-BATCH-02-R — Combined independent review of T02 and T06

Written for the Human Owner and Sonnet A.

**Verdict: PARTIAL (scoped).** T02 input validation and the core T06 response decoding are sound and well tested. Three concrete defects remain (one against the newly clarified timestamp contract), so no local checkpoint is recommended yet. The corrections are small.

Reviewed: `361ce1f` plus the uncommitted batch; `docs/FDI-BATCH-02-IMPLEMENTATION-REPORT.md`; T02/T06 contracts; `docs/evidence/FDI/BATCH-02/`; the backend clarification `docs/group-budget/FDI-CONTRACT-CLARIFICATION-T06-B02.md` (backend `d4f2b2b`, read-only, source-based, not live). Note: the reviewer is the same agent that implemented the batch, so this is not an independent-author review; the diagnostic below and the mutation logs are the objective evidence.

## Dispositions

| Finding | Disposition | Basis |
|---|---|---|
| **FDI-002** wallet text rewriting | **CLOSED (scoped)** | Original-text validator; the lossy `digitsOnly` formatter is gone from every in-scope money field (remaining occurrences: two local-only goal fields and the VAT note text); wallet and budget dialogs keep text, show an error and send nothing (widget tests); exact JSON integers; zero only where documented. Expense/add-transaction/trip/template forms are verified by source and shared validator, not rendered. |
| **FDI-028** safe-integer boundary | **PARTIALLY CLOSED** | Input side closed. Defect M3 (trip creation sends an unsafe limit). Response side is native-only evidence; the Flutter Web decoding boundary is open (see Precision). |
| **FDI-013** invented money/identity/dates/empty success | **PARTIALLY CLOSED** | Money, IDs, shapes, rows and profile are closed. Defects M1 (fabricated timestamps, against the clarified contract) and M2 (unknown write outcome lost at controllers). |

## Mandatory corrections

**M1 — Timestamp contract non-compliance (confirmed by diagnostic).**
- `api_transaction_repo.dart:136-137` and `api_budget_repo.dart:119-120` SEND `createdAt`/`updatedAt` in write requests. The clarification says transaction writes must not send them (the server echoes client values in the response).
- A POST response with `"createdAt": null` (the clarified expected state) produces a model `createdAt` equal to the current time: an invented authoritative timestamp. Same fallback for budgets (`api_budget_repo.dart:96-98`), whose DTO has no timestamp fields at all, and in `Transaction.fromJson`. `Transaction.createdAt` and `Budget.createdAt` are non-nullable, which forces the fabrication.
- Offset-free audit strings are UTC; `DateTime.parse` without `Z` treats them as local.
- Needed: make `Transaction.createdAt/updatedAt` nullable and remove them from `Budget` (or make nullable), drop both fields from write bodies, parse present values as UTC tolerating 0-6 fraction digits, and update constructors/fixtures. No production consumer of these fields was found outside notifications (unrelated), so blast radius is small. Do not require them anywhere. The batch report's "createdAt falls back only when absent" is exactly the behavior the clarification forbids.

**M2 — Unknown write outcome is not preserved to the user (confirmed).** `ApiDataException(writeOutcomeUnknown: true)` is distinct at the repository, but `TransactionController` (add/update), `BudgetController.saveBudget` and the template controller replace it with "Không thể ... Vui lòng thử lại." The diagnostic: a 201 with a malformed body yields `ok=false` and message "Không thể thêm giao dịch. Vui lòng thử lại." Transaction creation has no idempotency key (financial contract), so this invites a duplicate manual retry. Needed: controllers must surface the unknown-outcome message (and not suggest an immediate retry) when the error is `ApiDataException` with `writeOutcomeUnknown`; add a controller regression. `WalletController` already passes the message through.

**M3 — Unsafe trip limit bypasses the submission boundary (confirmed).** `ApiTripRepo.addTrip` sent `totalLimit: 9007199254740992` (one request). The UI validates, but the repository guard added elsewhere is missing here; `updateTrip` should be checked the same way. Needed: `VndAmount.requireValid` for a non-null `budgetLimit` in `addTrip`/`updateTrip`, plus a zero-request test.

## Verified (T02 and T06)

- Validator: trimmed plain ASCII digits only; leading zeros accepted; `-1 +1 1.5 1e3 40k 1,000 1.000 1_000`, non-ASCII digits and empty rejected without becoming a value; bound compared on the digit string (max accepted, max+1/+2 and Java Long values rejected); zero/optional rules endpoint-specific. 33 unit tests pass; mutations M1-M3 break them.
- Submission boundaries: zero-request tests for wallet balance, transfer, transaction, budget, template and event limits; integer JSON verified (`"amount":9007199254740991`, IDs unchanged).
- Responses: required IDs/money/dates, nullable `walletId`/`tripId`/`suggestedAmount`/`description`, zero limits, 204 month budget, empty lists, non-list/non-object/non-JSON bodies, rows never skipped; malformed profile 2xx no longer returns the submitted user. Write-response errors carry `writeOutcomeUnknown` and one request is made (no replay); confirmed HTTP failures remain different exceptions. Transport timeouts after a committed write are still untyped (pre-existing, T07).
- Remaining in-scope paths inspected: no other `int.tryParse`/strip-and-parse money input remains in the touched forms; personal-finance goal fields are local-only (no request); Buddy proposals use server payloads.

## Precision boundary: native vs Flutter Web

- Native Dart: `jsonDecode` keeps integers up to 64 bits exact; larger or fractional tokens decode to `double` and fail the `is int` check, so all bound and fractional cases are genuinely exercised.
- Flutter Web (dart2js): JSON numbers are JavaScript numbers decoded BEFORE `ApiFields` runs. Consequences, from reasoning (not executed): any integer token above 2^53-1 rounds to a value >= 2^53 and is still rejected as out of range (safe); but an integral-valued token such as `40000.0` or `5000000.0000000001` decodes to an int-typed `40000`/`5000000` and is accepted, so the "fractional token" rule cannot be enforced on Web; the Web value is exact only for the backend's actual integer tokens. Input text is parsed from digit strings, so request-side values are exact on both. No browser result exists and none is claimed; the native tests do not certify Web. Recommendation: record as a limitation (backend sends long tokens; raw-token parsing would be a separate design), and require an isolated Web round trip in T22.

## Timestamp contract compliance

| Clarified fact | Current code | Status |
|---|---|---|
| Transaction GET timestamps populated | parsed when present | OK |
| POST/PUT timestamps may be null/stale | fabricated `DateTime.now()` when absent | **Non-compliant (M1)** |
| Writes must not send timestamps | sent for transactions and budgets | **Non-compliant (M1)** |
| Personal Budget DTO has no timestamps | fabricated `createdAt`, field required by the model | **Non-compliant (M1)** |
| Offset-free audit values are UTC | parsed as local | Needs correction (M1) |
| Do not use as ordering/concurrency | no such use found | OK |

## Evidence verified

HEAD `361ce1f`; all 23 manifest hashes match current files (0 mismatches); `commands.txt` lists the two test commands and analyze; direct statuses `affected-suite exit=0`, `analyze exit=0`, `baseline-files exit=1` (the 3 known baseline failures); 14 mutation logs each record `restored sha256 matches original: True`, a failing test and `exit=1`; 83 new tests (33 + 44 + 6) are present. Not re-executed: the 378-test suite. One targeted diagnostic was run (temporary file `.dart_tool/b02r_probe_test.dart`, deleted afterwards, one test, exit 0): it confirmed M1 (request keys `[createdAt, updatedAt]`, fabricated response timestamp), M2 (message above) and M3 (one request with `totalLimit` 9007199254740992). No implementation, Git or backend change was made.

## Deferred limitations (not blockers)

Web precision (above); unrendered expense/add-transaction/trip/template forms; transfer and wallet-delete response bodies unvalidated (void); wallet PUT still sends `balance` (T04); no transfer idempotency key (T05; the clarification confirms resend-with-same-key is the only recovery); reconcile-by-reload after unknown outcomes and untyped transport timeouts (T07); AI shorthand and non-money defaults (wallet name/type/currency, template emoji) unchanged.

## Recommendation

**Do not create the local checkpoint yet.** Run a small T06.1 remediation (M1-M3 above, each with a narrow regression and mutation check), then re-review only that delta and commit the whole batch. No full-suite rerun is needed beyond the affected suites that construct `Transaction`/`Budget`.

Stop at the acceptance gate.
