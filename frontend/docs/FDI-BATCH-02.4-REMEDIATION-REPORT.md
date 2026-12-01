# FDI-BATCH-02.4 — Authoritative event identity: remediation report

**Candidate verdict: PASS (scoped)** for R.3 finding R4.3. Nothing committed or pushed; independent review documents untouched.

**Fix (ApiTripRepo only, using existing `ApiFields.id`):** `updateTrip` now requires the PUT response to carry a positive, exact, safe integer `id` that equals the requested event id, checked before the full `Trip.fromJson` validation and before the budget PUT. Missing, null, zero/negative, string, fractional, unsafe or another event's id raises `ApiDataException(writeOutcomeUnknown: true)`; no rollback or definite failure is claimed. `getTripById` applies the same id requirement and match. Existing guards confirmed consistent: list (`getTrips`) and create (`addTrip`) already require a strict positive id; unsaved draft `Trip` keeps a nullable id (Trip entity unchanged).

**Regression (`financial_response_boundary_test.dart`, actual `ApiTripRepo` + recording MockClient):** eight invalid update ids (missing, null, 0, -3, "5", 5.5, 9007199254740993, other event 6) each yield unknown outcome and exactly one PUT; the correct id keeps the two-PUT behavior and returns id 5; detail with missing/other id is a data error. Reverting the guard makes the identity tests fail (`mutation-identity-guard.*`, file restored, hashes recheck 0 mismatches).

**Results:** targeted Event/response-boundary tests (5 files) 173 passed, exit 0; `flutter analyze` clean, exit 0. Unaffected 02.2/02.3 native and compiled-Web evidence reused (ApiClient, ExactJson, ApiFields, Web entry unchanged). Evidence: `docs/evidence/FDI/BATCH-02.4/`.

Stop for final narrow closure review.
