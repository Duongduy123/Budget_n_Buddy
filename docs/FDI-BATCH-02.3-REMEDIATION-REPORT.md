# FDI-BATCH-02.3 — Final event response closure (R4): remediation report

Written for Sol A (narrow R4 closure review).

**Candidate verdict: PASS (scoped)** for the three R4 counterexamples in FDI-BATCH-02-R.2. Nothing is committed or pushed. Reviewer reports and evidence were not modified.

Results: directly affected tests (5 files: response-boundary, trip API, closure, boundary, event workspace) **163 passed, exit 0**; `flutter analyze` clean, exit 0; 7 source hashes recheck 0 mismatches. Mutations: 3 of 4 detected, the fourth (list-path override) is equivalent (see below). Evidence: `docs/evidence/FDI/BATCH-02.3/`. Matching-source native (447) and compiled-Web (24/24) evidence from 02.2 is reused: `ExactJson`, `ApiFields`, `ApiClient` and the Web entry are unchanged (hashes in the manifest), so no Web rebuild.

## Corrections (only `Trip` and `ApiTripRepo`)

- **R4.1 explicit null:** `Trip.fromJson` gained `budgetLimitOverride`. When true, the supplied `budgetLimit` (including an explicit authoritative `null`) wins over the embedded detail limit. `getTripById` and `getTrips` (limits resolved from the budget answer) pass it, so detail `totalLimit=900000` with budget `{"totalLimit":null}` stays tracking-only.
- **R4.2 validate present response fields:** every present `totalLimit`/`budgetLimit` in an event response is now validated as an exact positive integer regardless of overrides, so `1.5`, `1e3`, `9007199254740990.5` (an `InexactJsonNumber`), strings, zero and negatives are rejected. `addTrip` no longer passes the submitted limit over a present response value: a present value (even `null`) is authoritative; only when the response omits the field entirely is the submitted limit used (an accepted existing test relies on this; the 2xx confirms it). Rejection is an unknown-write outcome after exactly one POST.
- **R4.3 validate before the next mutation:** `updateTrip` fully parses the PUT response (`Trip.fromJson`) before the budget PUT. An object with `name: 5` yields an unknown-write outcome after one request (the PUT); the budget PUT is not sent, and no rollback or definite failure is claimed. A valid update still sends the budget PUT and returns the confirmed limit.

## Regressions (`financial_response_boundary_test.dart`, group R4.1-R4.3, 5 tests)

Explicit null over embedded 900000 (and the list path unchanged); six malformed response limits despite a valid submitted 1000, each one POST and unknown; present-null wins and an omitted field falls back; invalid parseable update object with exactly one PUT and no `/budget` request; valid update sends both PUTs with limit 1000. Mutations `R41b`, `R42`, `R43` fail their tests and restore byte for byte; `R41` (list path) is equivalent because an embedded limit already equals the fallback there.

## Documentation correction

The Batch 02.2 evidence README and report now state 13 mutations (R1a-e, R2a-b, R4a-c, R7, R6n, R6web), matching the 13 retained logs.

## Limitations

Unchanged from 02.2 (opt-in exact-token scope, T05/T07, form wiring review-only). `updateTrip` still returns the submitted members after a confirmed update. Compiled-Web evidence is reused, not rerun.

Stop for narrow R4 closure review.
