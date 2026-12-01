# FDI-BATCH-02-R.1 — Independent combined closure review

**Independent reviewer: Codex (Sol A), not Sonnet A, the implementer. Date: 2026-12-01, Asia/Saigon. Verdict: PARTIAL (scoped). No local checkpoint recommended.**

This is the authoritative replacement closure report for Batch 02.1. It supersedes earlier acceptance/disposition statements at this path and conflicting statements in `FDI-BATCH-02-SELF-REVIEW-REPORT.md` and the implementation/remediation reports. It does not claim that the lost original report's bytes were recovered. The original seven-finding numbering below is preserved from the independent report retained in this review conversation, corroborated by its retained diagnostics. Seven diagnostic cases are not seven finding definitions: the implementer's F1–F7 test labels regroup the original findings and omit the original personal-category-limit mismatch.

The remediation report discloses that Sonnet A overwrote the untracked original independent report without reading it, then moved its own three-item review to the self-review path. That file is an implementer self-review, not independent acceptance. This replacement explicitly restores the independent finding/disposition record without representing the self-review as independent evidence.

## Reviewed boundary and current evidence

Reviewed only Batch 02.1 against the original seven findings and retained `docs/evidence/FDI/BATCH-02/review-*` diagnostics. Baseline remains `361ce1f9c32eed0e2677d09e8f9d07a31ab811d1`, branch `refactor/duy/theme`; Batch 02 and 02.1 remain an uncommitted cumulative worktree. No standalone committed Batch 02 snapshot exists. Compared its retained input hashes to current source to identify remediation changes and reuse unaffected behavior.

Read `FDI-BATCH-02.1-REMEDIATION-REPORT.md`, the self-review disclosure, the new regression file, modified paths, canonical frontend contracts and the source-based backend clarification at `../Budget_n_Buddy/docs/group-budget/FDI-CONTRACT-CLARIFICATION-T06-B02.md`. That clarification references backend `d4f2b2b`; it is not live-runtime evidence. No backend operation was performed.

All **29/29 execution-manifest SHA-256 entries match current files**, independently checked before the additional diagnostics. The earlier native 378-test execution applies only to its matching old inputs; the new 408-test evidence covers changed inputs. Unchanged input validation/forms and accepted T01/CLEAN-01/FE-SEC behavior are reused. No accepted transport review was repeated. ApiClient, ApiConstants and the three FE-SEC test files have no diff against the accepted baseline.

## Individual mandatory finding dispositions

| Original finding | Closure status | Independently verified basis |
|---|---|---|
| **B02-R1 — Unknown successful-write outcomes lost or reported as success (P1)** | **PARTIALLY CLOSED; mandatory residual defects.** | Profile field readers now carry write context. Transfer JSON shape/financial-field validation and immediate-repeat guards are implemented and meaningfully tested. Transaction/template/budget errors preserve typed unknown messages in covered paths. Non-JSON successful bodies still bypass that classification, and a pre-write GET can clear the new guard. See R1 detail below. |
| **B02-R2 — Invalid date normalization (P2)** | **PARTIALLY CLOSED.** | Calendar/day/clock overflow is rejected; the original February 30 counterexample is now a permanent failing-on-mutation regression. Field-specific syntax is still not enforced: the generic parser accepts forbidden business-date offsets and event date-time forms. An additional diagnostic confirms financial day conversion remains. |
| **B02-R3 — Unsafe event-create amount dispatched (P2)** | **CLOSED in scope.** | `api_trip_repo.dart:137–138,186–187` validates nonnull limits before the first POST/PUT. Tests assert zero total requests for invalid create/update limits, permit null tracking-only creation and preserve max-safe JSON. No unsafe amount is sent in the covered counterexample. |
| **B02-R4 — Empty/partial success from malformed financial responses (P2)** | **PARTIALLY CLOSED.** | Event list/member/category-limit list methods now use strict object-list parsing, including embedded member rows in getTrips. Detail, post-create member and absent-body paths remain permissive. These were part of the original finding and were not retired by relabeling it “malformed event list.” |
| **B02-R5 — Unsafe common financial IDs (P2)** | **CLOSED in scope.** | `ApiFields.id:32–40` enforces positive and <=9007199254740991; optionalId delegates. Boundary tests assert max acceptance and next-value rejection, including actual wallet-owner/transaction-ID responses. The original VM diagnostic no longer describes current acceptance. |
| **B02-R6 — Web numeric token loss before validation (P2)** | **OPEN; mandatory blocker.** | No raw-token/exact-representation correction exists. Producer-retained compiled Flutter Web output confirms the same fractional-to-integer acceptance seen in the earlier Node diagnostic. An implementation-scope restriction on editing accepted ApiClient does not close this correctness gap. |
| **B02-R7 — Personal category-limit zero contradicts supplied contract (P2)** | **OPEN; mandatory contract mismatch.** | `api_budget_repo.dart:100–102` still uses allowZero:true for personal category submissions; the original test still asserts zero is sent. Main contract section 3, line 114 requires “từng limit dương.” The new timestamp/transfer clarification does not change this rule. Align implementation/tests or obtain an approved clarification and update the canonical rule. Do not infer this personal-budget rule from group limits or reject legacy response zero solely because a write must be positive. |

### R1: the covered immediate-repeat fix is real, but incomplete

The new transaction regression sends malformed object 201, checks the unknown message/flag, attempts a second create and verifies only one POST. Wallet and template cases exercise analogous dispatch-count guards. Transfer response tests validate the contracted source/destination WalletDto list, reject non-list/empty/missing-wallet/invalid-wallet/no-body JSON cases as unknown and verify one request. The old false-success diagnostic is addressed for those response shapes. No transfer receipt/replay protocol is invented.

Two material counterexamples remain, independently executed with actual ApiTransactionRepo and TransactionController plus MockClient:

1. **Non-JSON 201 bypasses containment.** `<html>unusable</html>` throws FormatException in the existing JSON decoder before a repository ApiDataException is produced. The controller sets writeOutcomeUnknown=false, displays “Vui lòng thử lại,” and a second confirmation sends a second POST. Locations: `api_transaction_repo.dart:35–39`, existing `api_client.dart:320–323`, `transaction_controller.dart:178–187`. The unchanged transport is traced as a dependency, not reopened for security acceptance. Equivalent successful-body decoding must be classified honestly at the financial boundary. A malformed field that escapes as an ordinary type error also must not become a definite-write failure.
2. **An older GET clears the new barrier.** Start loadTransactions and hold its response; complete a create with malformed object 201; observe the new unknown flag; release the earlier GET with []; flag becomes false and a second create sends another POST. Locations: `transaction_controller.dart:110–122,178–182`. Unknown completion does not advance the write fence or invalidate the earlier read. Wallet (`wallet_controller.dart:77–83,114–116`) and template (`template_controller.dart:76–84,144–146`) use the same unconditional successful-read clearing pattern; those analogous paths are source-confirmed, not separately executed.

These diagnostics establish two eligible submissions, not two live committed transactions and not automatic HTTP replay. Required containment is narrow: preserve unknown classification for malformed successful bodies, and prevent a read begun before that uncertain outcome from being treated as the user's subsequent verification reload. No T05 key recovery or T07 reconciliation architecture is required or implemented by this review. A freshly requested reload still must not be advertised as proof that a transfer did or did not execute; the backend clarification explicitly rules out balance comparison as reconciliation.

### R2: real calendar validity is fixed; business-date shape is not

`ApiFields.isValidIso:83–112` checks real calendar and clock components. However, its regex permits offsets and the same helper is used for local transaction dates and event dates. `ApiFields.date:115–124` then invokes DateTime.tryParse, which converts offsets.

**Independently reproduced:** `2026-12-01T00:30:00+07:00` is accepted as `2026-11-30T17:30:00Z`. Main contract section 1 requires transaction LocalDateTime without an offset and event `YYYY-MM-DD`; Trip.fromJson still uses the same broad helper (`trip.dart:59–63`). The new tests verify an offset-free valid business date, not rejection of an offset-bearing one. Preserve local business-date semantics and apply field-specific syntax; do not confuse audit UTC parsing with business-date parsing.

### R4: unclosed original cases

- `api_trip_repo.dart:86–122`: getTripById still returns null for non-object 2xx, skips malformed member rows with whereType and can interpret malformed budget shape as no limit.
- `api_trip_repo.dart:145–169`: addTrip still skips member rows and falls back to submitted members on its follow-up GET failure. Its malformed successful event response is not consistently an ApiDataException carrying unknown-write status. The remediation report acknowledges the member fallback as unchanged; that acknowledgement does not close its original mandatory disposition.
- `api_budget_repo.dart:35–36` and `api_transaction_repo.dart:27–28`: decoded null still becomes normal absence without distinguishing contracted no-budget 204 from malformed empty 200. ApiClient currently collapses empty successful bodies to null. Preserve legitimate absence through contract-aware handling rather than accepting any malformed success as absence.

These residuals are established by source; no new live or broad test run was needed. The permanent strict-list cases genuinely close the tested list methods but do not cover all these previously identified boundaries.

## Timestamp compliance against the new clarification

**Transaction/personal-budget timestamp correction: CLOSED at source and focused-test level.** The backend clarification resolves the previous ambiguity:

- Transaction createdAt/updatedAt are nullable; mutation responses can be null/stale. Offset-free audit strings represent UTC with variable 0–6 fractional digits. They must not drive ordering, concurrency or financial date selection.
- Personal BudgetDto has no audit timestamp fields. Its adapter no longer constructs fabricated timestamps. Transaction/budget write serializers omit both audit keys, regardless of local entity values.
- Transaction.fromJson uses optionalUtc for audit values; absent/null stays null. optionalUtc adds Z only to offset-free input and returns UTC. Business date remains separately parsed. There is no DateTime.now fallback for authoritative metadata.

Inspected all eight timestamp regression cases: POST nulls, read omission, representative 0/1/6-digit UTC strings, malformed present values, local business-date preservation, absent audit keys in transaction and budget requests, personal budget without timestamps and profile omission. Assertions inspect request keys and nullable/isUtc values, rather than merely successful controller return. Calendar validity is checked, and the relevant T1/T2/T3 mutations fail. Fraction parsing is source-supported; tests sample 0/1/6 digits rather than asserting every fraction precision/microsecond value. Runtime null/stale behavior remains source-based backend clarification, not an exercised backend round trip.

Trip/User createdAt was also made nullable and no longer fabricated. No production consumer requiring those metadata values was identified; existing analysis/tests remain clean. The provided clarification establishes transaction/group-budget audit timezone semantics, not a separate definitive TripDto/UserDto timezone contract. Any assertion that offset-free Trip/User metadata is UTC should be pinned separately; do not invent required presence or use it for financial ordering. This does not reopen accepted authentication transport/lifecycle behavior.

## Native, Node and compiled Flutter Web evidence

| Evidence class | What it establishes and its limits |
|---|---|
| Native Flutter tests | Retained **408 passed**, direct exit 0, matching 29-file input manifest. Exercises VM integer decoding, exact input, corrected guards/rows/timestamps and new containment cases. It does not establish Web JSON token preservation. |
| Earlier independent Node diagnostic | JSON.parse turns 9007199254740990.5 into integer-valued 9007199254740990 within the safe range. This is numeric behavior, not a Flutter browser test. It remains relevant and was not rerun. |
| Producer-retained compiled Flutter Web probe | Source imports the actual VndAmount/ApiFields, initializes Flutter and prints kIsWeb=true. Console records max-safe input accepted, next input values rejected, unsafe integer response tokens rejected, but 40000.0/1e3/9007199254740990.5 accepted as int-typed values; 150.5 rejected. The last fractional case demonstrates an incorrect monetary value entering acceptance. Source, driver, stdout and exit=0 are retained under web-compiled-probe.*. This supports the still-open defect, not Web acceptance. |

Compiled evidence is not the earlier Node-only diagnostic. It is also not an application login/financial round trip. The driver prints requests only for port 62546: `REQUESTS []` establishes no observed requests to that port, not exhaustive network isolation. Its source itself contains no backend calls. The driver can exit 0 after timeout without asserting expected output, so the complete expected console lines and RESULT marker, not exit alone, are the evidence inspected here.

**Compiled provenance limitation:** commands.txt retains only the three native test/analyze commands, not the exact Flutter Web build, static-host or Chrome-driver invocation. The 29-file manifest contains production/test inputs, not the temporary Web entry/driver/build output at compile/execute time. Current source hashes therefore do not independently attest the historical compiled artifact. Retained console/source evidence corroborates a known open gap, with this qualification; no compiled-Web rerun was needed to close an uncertainty because no correction is claimed. No browser execution was performed by this independent reviewer.

## Matching-source regression verification

Evidence: `docs/evidence/FDI/BATCH-02.1/`. Main retained execution window: **2026-12-01 09:34:06–09:34:53 UTC / 16:34:06–16:34:53 +07:00**.

| Check | Independently verified result |
|---|---|
| Exact 23-file affected command in commands.txt | Terminal +408, all tests passed; separate direct exit=0. No reviewer rerun of the affected suite. |
| flutter analyze | No issues found; direct exit=0. |
| Baseline-files command | 41 passed / 3 failed; direct exit=1. Same qualified fixed-header, 1280x800 proportions and seeded-dashboard-total failures. No unrelated UI remediation. |
| Input manifest/recheck | 29 entries match current files; producer post-run recheck also reports zero mismatches. |
| Closure assertions | 30 cases inspected in financial_boundary_closure_test.dart: valid-calendar/ID boundaries, profile unknown flag, immediate-repeat guards, event zero-request guards, list rows, transfer shape and timestamp rules. They address real original counterexamples but leave the residual cases above unasserted. |
| 13 mutation logs | Each contains assertion failures, failed-test terminal summary, retained mutated-run exit=1 and restored-hash=True. F1/F2/F3/F4a–c/F5a–b/F6/F7/T1–3 match the implemented guards. They predate final formatting and do not provide exact historical mutation patches/build manifests; no stronger reconstruction is claimed. |

The original financial_boundary_test transfer fixture was changed from [] to the two contracted wallets; its payload assertions remain. That is justified by transfer response validation, not suppression of a regression. Unchanged input/form tests and accepted behavior are reused under matching hashes or current passing focused evidence. The unchanged zero-personal-category assertion remains a contract issue under R7, not valid endpoint proof merely because it passes.

## Actual additional executions

Only one narrow offline invocation was added:

`flutter test --no-pub --reporter expanded .dart_tool/batch021_review_probe_test.dart`

**3 diagnostic cases passed, direct exit 0**, asserting the non-JSON 201 repeat path, pre-write GET barrier bypass and offset-bearing business-date conversion. All used dummy data and mocked HTTP; passing means defects confirmed, not acceptance. Output/status/source copy: `docs/evidence/FDI/BATCH-02.1/review-closure-probe.stdout-stderr.txt`, `.exit-status.txt`, `review-closure-probe-source.txt`. The temporary executable source was removed. The retained source copy's post-run SHA-256 is `84762a8939c474d4a8f60745c0ab1034aeb6651512554258766ccdc8cfc003bf`; this is not represented as an original producer execution-time manifest entry.

No implementation or permanent test changed. No backend/Docker operation, full-suite/affected-suite rerun, browser run, Git mutation, commit, push, T05 recovery or T07 reconciliation implementation occurred. Only this independent report and diagnostic evidence were written.

## Final audit dispositions and gate

| Finding | Final scoped disposition |
|---|---|
| **FDI-002** | **CLOSED** within the original manual-input scope; previously accepted original-text validation is preserved. |
| **FDI-013** | **PARTIALLY CLOSED**: timestamp core compliance, common IDs, calendar overflow and transfer JSON validation improve substantially, but R1/R2/R4 residuals remain mandatory. |
| **FDI-028** | **PARTIALLY CLOSED**: exact input, event submission guards and common ID bound corrected; R6 Web fractional-token correctness remains open. |

**Required before a local checkpoint recommendation:** close residual R1/R2/R4, resolve R7's canonical contract mismatch and implement an approved exact Web response boundary for R6. Any need to coordinate an accepted shared transport file is an implementation authorization boundary, not correctness acceptance. This review asks for no implementation permission and performs no such change.

**Final verdict: PARTIAL (scoped). R3/R5 closed; R1/R2/R4 partially closed; R6/R7 open. Transaction/personal-budget timestamp compliance closed at source/focused-test level. No local checkpoint recommended. Stop at the human acceptance gate.**

## FDI-BATCH-02-R.2 — Residual closure review (2026-12-01)

**Independent reviewer: Codex (Sol A), not the implementer. Verdict: PARTIAL (scoped). R1/R2/R6/R7 are closed in their reviewed residual scope; R4 remains partially closed. No checkpoint recommended.** This appended section supersedes earlier closure dispositions for the Batch 02.2 snapshot while preserving the preceding independent report and its original finding definitions. It does not supersede historical execution facts or claim that earlier tests ran against current source.

### Scope and source identity

Reviewed only Batch 02.2 against residual R1/R2/R4/R6/R7, its remediation report, new assertions, retained native/Web/mutation evidence and the bounded ApiClient diff against accepted `361ce1f`. Batches 02/02.1/02.2 remain cumulative uncommitted changes. Accepted R3/R5, FDI-002 and timestamp behavior are reused; no complete FE-SEC or FDI audit was repeated.

Independently verified **35/35 execution-manifest SHA-256 entries match current files**, including the new financial decoder/wrapper, response-boundary regression, Web entry and runner. The producer post-run recheck reports zero mismatches. The recorded native/build/run window is **2026-12-01 10:29:25–10:30:58 UTC / 17:29:25–17:30:58 +07:00**. Existing independent prose before this append was 19,184 bytes, SHA-256 `0085f3e550b87049349f624534bf0e5bace986dff672675bb553047da46e6b94`; preservation is checked separately from production source integrity.

### Individual residual dispositions

| Finding | Current disposition and verified evidence |
|---|---|
| **R1: non-JSON successful writes and stale-read barriers** | **CLOSED for the reviewed residual counterexamples.** Opted-in financial responses now classify malformed UTF-8/empty/non-JSON/JSON-null successful bodies as ApiDataException, with writeOutcomeUnknown and HTTP status. decodeWrite preserves unknown state for malformed parsed fields. All three repeat guards record the current read ticket and only allow a later-started read to release uncertainty. Tests assert the unknown message, absence of retry wording, exactly one POST after a second confirmation, and old-GET survival for transaction/wallet/template; native mutations detect each guard. Event field-validation sequencing remains under R4 below. |
| **R2: field-specific business dates** | **CLOSED.** Transaction.fromJson now uses localDateTime, which rejects offsets before parsing; event start/end require a real YYYY-MM-DD date. Tests cover +07:00, Z, +0700, -05 and date-with-Z, valid offset-free input, impossible calendar dates, and forbidden event date-time/space forms. Audit optionalUtc remains distinct and supports nullable UTC metadata. No financial-day conversion is accepted in the former offset counterexample. |
| **R4: event detail/create validation and status-aware absence** | **PARTIALLY CLOSED; mandatory blocker.** Non-object/empty/null detail successes, malformed budget shapes, member rows and absent-body status handling are corrected in tested cases. Submitted members are no longer substituted after create. Three event-budget/validation counterexamples remain, independently reproduced below. |
| **R6: exact numeric response boundary on compiled Flutter Web** | **CLOSED for the token-preservation defect.** ExactJson parses numeric syntax before int conversion; decimal/exponent tokens that would normalize to integers and unsafe integer tokens remain markers. Financial integer readers reject markers/doubles. Matching compiled-Web evidence exercises actual ApiClient → ExactJson → repository → ApiFields, with 24 passing checks and a seven-failure plain-decoder mutation. The separate R4 defect can bypass event field validation even when a token was decoded correctly; it is not a failure of ExactJson's token preservation. |
| **R7: positive personal category submissions** | **CLOSED.** Both budget write methods use a positive/safe category-limit guard; BudgetController rejects invalid legacy resubmission before requests. Tests assert zero requests for zero/negative/unsafe add/update, exact positive JSON and preserved legacy-zero reads. Group-limit rules remain separate. The contradictory earlier request assertion was corrected, rather than retaining zero as a valid personal write. |

### R4 — three remaining concrete counterexamples (P2, mandatory)

All three were independently executed with actual ApiTripRepo/Trip and a recording MockClient. These are unresolved cases of the existing event-response finding, not a new audit expansion or claims about live backend corruption.

1. **An explicit tracking-only budget is overwritten by embedded detail metadata.** Detail returns a valid event with `totalLimit:900000`; the subsequent `/budget` GET returns `{"totalLimit":null}`. `getTripById` passes null into Trip.fromJson, whose nullable argument cannot distinguish an explicit authoritative null from “no override supplied.” The model falls back to the embedded 900000. **Observed result: budgetLimit=900000**, although the later budget response explicitly says tracking-only. Locations: `api_trip_repo.dart:96–115`; `trip.dart:75–85`. The permanent null-limit test uses a detail without an embedded limit and therefore misses the conflict.
2. **Submitted create values mask malformed response money.** POST returns a valid event object except `totalLimit:1.5`; the submitted draft has limit 1000. addTrip passes the submitted limit into Trip.fromJson, which selects that value and never validates the present response limit. **Observed result: successful Trip with budgetLimit=1000 after one POST; malformed 1.5 is accepted.** Locations: `api_trip_repo.dart:148–174`; `trip.dart:75–85`. The exact decoder correctly preserves this genuinely fractional value; the problem is that the event adapter does not validate it. The same override pattern can ignore an inexact-number marker. Existing numeric regressions validate wallet/transaction/summary paths, not this event override case.
3. **A malformed update object permits the next mutation before field validation.** The event PUT returns valid JSON with id/dates but `name:5`. updateTrip checks only that the body is a map, sends the budget PUT, then validates Trip fields and reports an unknown outcome. **Observed requests: event PUT and budget PUT, then ApiDataException(writeOutcomeUnknown=true).** Locations: `api_trip_repo.dart:199–237`. The permanent “budget PUT is not attempted” assertion uses broken JSON, which the transport rejects earlier; it does not cover a parseable object with invalid fields. This is a second distinct request, not replay of the first, and is not a live committed-write claim.

**Minimum correction:** distinguish an explicit null authoritative budget from an absent override; validate present financial response fields independently of a submitted/derived override; fully validate a successful event update object before issuing its next mutation. Retain the corrected status/row/unknown classification and confirmed-create/follow-up-read distinction. Add these specific overlapping-value and valid-JSON-invalid-field assertions. No T05 transfer recovery, T07 reconciliation or full-suite run is required to address these cases.

### ApiClient boundary and relevant FE-SEC evidence

Inspected the actual current `git diff 361ce1f -- lib/core/services/api_client.dart` and retained `api_client-transport-diff.patch.txt`. The change adds default-false per-call financial mode and a strict 2xx response branch. The opt-in travels through existing get/post/put/patch dispatch; FinancialApi is a thin wrapper. JSON syntax/UTF-8/null-body errors are now classified for financial calls; ordinary calls retain their prior decoder/empty-body behavior. HTTP non-2xx/401 handling is unchanged.

Origin rejection still precedes credential acquisition/attachment. The send/redirect/bootstrap, generation checks, cookie/CSRF state and one-send logic have no semantic diff. Native FE-SEC session/unauthorized/persistence tests are included in the matching 447-pass command; those test files and ApiConstants have no diff from accepted baseline. The new regression additionally asserts that an off-origin session-managed financial request sends zero requests. This establishes relevant preservation without claiming a new live/browser FE-SEC integration run. Previously accepted unaffected security evidence remains historical, not execution of the modified snapshot.

### Matching native and compiled-Web evidence

| Evidence | Independently inspected result |
|---|---|
| Native affected command, 24 explicitly named files in commands.txt | **447 passed**, unfiltered terminal +447; direct **exit=0**. No reviewer rerun of this suite. |
| flutter analyze | No issues found; direct **exit=0**. |
| Separate baseline-files command | **41 passed / 3 failed**, direct **exit=1**; same qualified fixed-header, proportions and seeded dashboard-total failures. No unrelated remediation. |
| Current input manifest and post-run check | **35 matches**, zero mismatches; source includes Web entry and driver. |
| Flutter Web build | Raw output identifies `test/web/exact_number_web_entry.dart`, successful dart2js Web build and final scratchpad output; direct **exit=0**. Commands include --no-pub, --no-web-resources-cdn, explicit target/output, local static host and Node runner. Node/Flutter/Dart versions are retained. |
| Compiled Web execution | **24/24**, SUMMARY pass=24 fail=0, RESULT OK, runner PASS; foreignRequests=[] and pageErrors=[]; direct **exit=0**. This is headless Chrome executing compiled Flutter, not a Node-only arithmetic probe. |
| Mutation logs | **13 logs**, each with retained direct exit=1 and restored-hash=True. R6web reports build exit=0 followed by **17 passes / 7 failures**, RESULT FAILED and runner FAIL under plain jsonDecode. The report/README says 12 but enumerates 13; this is a documentation count error, not absent mutation evidence. |

Compiled provenance is materially improved over Batch 02.1. The final `main.dart.js` still exists at the absolute scratchpad path recorded in `web-build-identity-sha256.txt`; independently hashed it and confirmed **`f486ff49854446ee103beec1de51d9e16ec5a7159ba3d258268a4539c1c1011b`**. Entry and runner hashes also match that identity file and the current input manifest. The build output identifies the same final directory; the mutation build uses a separate `web_b22_mut` directory. The commands' `<scratchpad>` placeholder is resolved by those retained absolute output/artifact paths. No rebuild or browser rerun was necessary for a provenance uncertainty.

Inspected the actual entry and runner assertions: the entry first verifies kIsWeb and ordinary-decoder normalization, then rejects formerly rounded decimal/exponent/unsafe tokens through production financial repositories, accepts canonical/max/zero/null/signed fields and preserves number-like strings. It also exercises unknown successful writes, absence status and date rules. The runner fails on missing completion/summary, wrong pass count, FAIL, page errors, non-local HTTP(S) requests or timeout. Complete console output plus direct status establishes the result, rather than exit=0 alone. This is a local stub-transport regression, not live app/backend acceptance or exhaustive testing of every DTO.

Reviewed all **39 added native response-boundary cases**, including loop-generated variants, the strict-JSON/escape/malformed-number matrix and meaningful request-count/state assertions. Tests demonstrate the prior raw-body/stale-read/date/null-status failures are caught. Their R4 coverage lacks the three combinations above. Necessary earlier fixture changes preserve assertions while supplying contracted transfer/budget responses. Accepted R3/R5/input/timestamp evidence is reused with current focused coverage; no required timestamp or unrelated enum rule was invented.

### Additional independent execution

Only this targeted offline command was added:

`flutter test --no-pub --reporter expanded .dart_tool/batch022_review_probe_test.dart`

**3 diagnostic cases passed, direct exit 0**, asserting the observed R4 defects, not acceptance. Raw output/status and readable source copy are retained under `docs/evidence/FDI/BATCH-02.2/review-event-probe.*` and `review-event-probe-source.txt`. Source post-run SHA-256: `bbb5ca4743370fbff4529a2f53a43020d23d1ff1a810470ba736bc32dd44b90b`; not claimed as an original producer manifest entry. The temporary executable source was removed. All HTTP was mocked with dummy data; no backend operation or live financial mutation occurred.

### Final dispositions and gate

| Item | Final disposition |
|---|---|
| **R1 / R2 / R3 / R5 / R6 / R7** | **CLOSED within reviewed scope**; R3/R5 reused, the other residuals verified above. |
| **R4** | **PARTIALLY CLOSED**; three independently confirmed event response cases remain mandatory. |
| **FDI-002** | **CLOSED in scope**, accepted exact original-text input behavior preserved. |
| **FDI-013** | **PARTIALLY CLOSED** because R4 still accepts/substitutes invalid authoritative financial state and validates an update too late. |
| **FDI-028** | **PARTIALLY CLOSED overall**: the actual compiled-Web token-loss defect is closed, but malformed event response money can still bypass field validation through R4's override path. This is the same defect, not an extra finding. |
| **Timestamp compliance** | Accepted transaction/personal-budget nullable/UTC/no-request-audit-field protections preserved; earlier live-runtime and unpinned Trip/User timezone qualifications remain. |

No implementation/permanent-test change, backend/Docker operation, full-suite/affected-suite rerun, Git mutation, commit, push or next milestone was performed. No additional Node or browser execution was performed by this reviewer. Existing T04/T05/T07 and platform/live limitations remain deferred; they do not excuse the scoped R4 defects.

**Final Batch 02.2 verdict: PARTIAL (scoped). Mandatory remaining blocker: R4 only, as specified above. No local checkpoint recommendation. Stop at the human acceptance gate.**

## FDI-BATCH-02-R.3 — Final R4 closure review (2026-12-01)

**Independent reviewer: Codex (Sol A). Verdict: PARTIAL (scoped). R4.1/R4.2 are closed; R4.3 remains partially closed. No local checkpoint recommended.** This appended verdict supersedes earlier dispositions for the Batch 02.3 snapshot, while preserving all previous review sections and historical execution qualifications.

### Narrow delta and preserved evidence

Reviewed only the three R4 corrections from R.2: explicit authoritative null, validation of response money despite submitted overrides, and full Event validation before the next budget mutation. Read the 02.3 remediation report, changed Trip/ApiTripRepo code, five new permanent regressions and retained evidence. Baseline remains `361ce1f9c32eed0e2677d09e8f9d07a31ab811d1`, branch `refactor/duy/theme`; the batch worktree remains uncommitted.

Compared all 35 earlier 02.2 manifest entries with current source: **only Trip, ApiTripRepo and financial_response_boundary_test.dart changed**. All **7/7 entries in the new 02.3 execution manifest match** current bytes; the retained post-run recheck also reports zero mismatches. R1/R2/R3/R5/R6/R7, FDI-002 and timestamp acceptance are reused for unaffected behavior. ApiClient, ApiFields, ExactJson, the Web entry/runner and relevant FE-SEC sources/tests retain their accepted 02.2 bytes. No complete batch, Web or FE-SEC review was repeated.

The earlier 447-native/24-compiled-Web executions remain evidence for unaffected behavior, not whole-suite executions of the changed Trip snapshot. The new targeted execution supplies matching-source coverage of these changes.

### Three correction dispositions

| Correction | Disposition | Source and regression assessment |
|---|---|---|
| **R4.1: explicit authoritative null overrides embedded metadata** | **CLOSED in scope.** | Trip.fromJson gains an explicit budgetLimitOverride flag (`trip.dart:59,85–91`), allowing a supplied null to remain null. Detail passes it (`api_trip_repo.dart:116`). The permanent regression reproduces embedded 900000 followed by budget totalLimit:null and asserts tracking-only, rather than using a fixture without the conflicting embedded value. The detail mutation R41b fails that assertion. |
| **R4.2: submitted values cannot mask malformed response money/markers** | **CLOSED in scope.** | Trip validates the present embedded monetary value before selecting an override (`trip.dart:78–95`). Creation uses the submitted limit only if the response omits the monetary field entirely; present values/null retain precedence. The permanent test exercises six raw tokens despite a valid submitted 1000: 1.5, 1e3, 9007199254740990.5, string "7", zero and negative. It requires an unknown-write error and one POST. The exponent/rounding cases exercise ExactJson markers, not only ordinary doubles. Separate assertions cover present null and omission. R42 fails the malformed-limit case. No monetary bypass remains in the three reviewed counterexamples. |
| **R4.3: full Event response validation before a subsequent mutation** | **PARTIALLY CLOSED; mandatory residual.** | updateTrip now calls Trip.fromJson before updateBudgetLimit (`api_trip_repo.dart:208–215`). The original name:5 case correctly stops after one PUT and reports unknown; a valid response still permits both PUTs. However, the decoder allows a missing response ID, so validation is not yet complete. See the independently confirmed case below. |

### Remaining mandatory R4.3 case — missing server Event ID passes validation

**P2, concrete response-validation defect within the third correction.** Locations: `lib/domain/entities/trip.dart:70` uses `_parseStrictNullablePositiveInt` for response id; `lib/data/repos/api_trip_repo.dart:208–215,235–241` treats a successful Trip decode as permission to issue the budget mutation and later return the decoded object.

**Independently reproduced with actual ApiTripRepo and a recording MockClient:** submit update for Event 5, limit 1000. Return a 200 object containing valid name, createdBy, startDate and endDate, but **omit id**. The pre-mutation Trip parse succeeds because its ID reader is nullable. The client then sends the budget PUT; after its 204 acknowledgement, updateTrip returns normally with **id=null**. Observed: **two PUT requests and successful return**, rather than an unknown-outcome data error after only the first request.

This is not an objection to nullable IDs on unsaved draft entities. A successful authoritative Event response must have its server identity; list/create repository paths already enforce a positive response ID. The new permanent ordering regression tests a malformed name, which Trip.fromJson rejects, but does not test the missing-ID case its nullable reader permits. The response-validation call is now in the right place; its validation predicate remains incomplete.

**Minimum correction:** require a valid server Event ID at this successful-response boundary before the budget PUT, preserving draft nullability where needed. Missing/null/invalid response identity must raise ApiDataException(writeOutcomeUnknown=true) without the second mutation or confirmed return. Add an actual-repository request-count regression, and retain the valid-update two-PUT case. No backend operation, T05 recovery or T07 reconciliation is required. No implementation correction was made by this reviewer.

### Retained evidence verification

Evidence root: `docs/evidence/FDI/BATCH-02.3/`. Recorded run-start: **2026-12-01 10:45:39 UTC / 17:45:39 +07:00**. No separate run-end file is retained, so no exact end time is inferred.

| Evidence | Independently verified result |
|---|---|
| Exact focused command in commands.txt | Five named files: response-boundary, trip API, boundary-closure, financial-boundary and event-workspace. Unfiltered terminal **163 passed**, direct **exit=0**. Not the full affected/full suite. |
| flutter analyze | **No issues found**, direct **exit=0**. |
| Input manifest and recheck | **7 matching SHA-256 entries**, zero mismatches; comparison with 02.2 confirms the narrow three-file delta. |
| New permanent assertions | Five cases inspected: explicit null against conflict, six malformed response tokens, present-null/omission precedence, invalid-name update request ordering and valid-update sequencing. Assertions inspect monetary values, error classification and actual request method/count; they are meaningful counterexample regressions. |
| Mutations | R41b/R42/R43 retain **exit=1**, actual failing regression output and restored-identical=True. R41 list-path mutation retains **exit=0**, with restored-identical=True; it is not a detected regression. |

The undetected list-path mutation is not represented as four successful mutation checks. In the current list implementation a nonnull embedded totalLimit is selected without fetching another budget value; otherwise no conflicting embedded amount is available. Removing the explicit override there does not reproduce the conflicting-detail schedule. Source inspection supports equivalence for that modified path; the separate detail mutation exercises the actual former defect. None of these mutation results covers the missing required response ID.

No new Web build/run was needed: the accepted exact decoder/financial boundary and runner remain unchanged, and the new native raw-token cases exercise the corrected event field selection. No broad platform acceptance is inferred. Previously stated timestamp, live-runtime, T04/T05/T07 and unrelated audit limitations remain unchanged.

### Additional execution and report preservation

One targeted offline diagnostic only:

`flutter test --no-pub --reporter expanded .dart_tool/batch023_review_probe_test.dart`

**1 diagnostic passed, direct exit 0**, asserting the observed missing-ID/two-PUT defect, not acceptance. HTTP was fully mocked with dummy data. Raw output/status: `docs/evidence/FDI/BATCH-02.3/review-id-probe.stdout-stderr.txt` and `review-id-probe.exit-status.txt`; readable source: `review-id-probe-source.txt`, post-execution SHA-256 `4e3c446f866a89832c2b0a3692cda217381ca2b5c1e357610fbe3d47eafbab1b`. The temporary executable source was removed. No permanent test or implementation changed.

Prior report prefix: **33,338 bytes**, SHA-256 `7634d17ae5d355e505f133e7362c04d38df98b6811a525701da6ac0de340d8ea`; preserved byte-for-byte by this append. No backend/Docker operation, Git mutation, full-suite/affected-suite rerun, browser execution, commit, push or milestone implementation occurred.

### Final scoped dispositions

| Item | Final disposition |
|---|---|
| **R1/R2/R3/R5/R6/R7** | **CLOSED in scope**, accepted evidence reused. |
| **R4** | **PARTIALLY CLOSED**: R4.1/R4.2 closed; full pre-budget-mutation Event validation still accepts missing identity under R4.3. |
| **FDI-002** | **CLOSED in scope**; exact original-text input behavior preserved. |
| **FDI-013** | **PARTIALLY CLOSED** because a malformed authoritative update response still permits another mutation and confirmed return. |
| **FDI-028** | **CLOSED in reviewed scope**: prior exact-input/numeric-boundary evidence plus corrected event response monetary validation now address the remaining monetary bypass. This does not claim full application/platform financial acceptance. |
| **Timestamp compliance** | Prior source/focused-test acceptance preserved, with its existing contract/runtime qualifications. |

**Final Batch 02.3 verdict: PARTIAL (scoped). Mandatory remaining correction: required Event response identity in R4.3 before the budget mutation. No local checkpoint recommended. Stop at the human acceptance gate.**

## FDI-BATCH-02-R.4 — Final Event identity closure (2026-12-01)

**Independent reviewer: Codex (Sol A). Final Batch 02 verdict: PASS (scoped). R4.3 and R4 are CLOSED. Local checkpoint recommended, subject to human approval.** This appended section supersedes prior acceptance dispositions for the current snapshot; previous sections and historical evidence remain intact.

Reviewed only the authoritative Event response identity correction. Comparison with the 02.3 manifest identifies changes only in ApiTripRepo and financial_response_boundary_test.dart. Trip's nullable draft identity remains unchanged. All **6/6 entries in the 02.4 execution manifest independently match current SHA-256 values**; retained post-run recheck reports zero mismatches. Accepted R1/R2/R3/R5/R6/R7, monetary validation, explicit-null handling and timestamp evidence are reused, without repeating their reviews or executions.

### Identity correction and meaningful assertions

`api_trip_repo.dart:218–226` now calls ApiFields.id on the successful update response, requires equality with the requested Event ID, and fully parses the Event inside decodeWrite **before** updateBudgetLimit. ApiFields.id rejects missing/null, nonpositive, non-integer and out-of-safe-range identities. ExactJson markers remain rejected by this existing integer reader. A mismatched ID also produces an unknown-write data error; no rollback, definite failure or successful return is invented. Detail applies the required-ID/equality checks at `api_trip_repo.dart:96–100`; ordinary 204 absence remains handled before them.

Inspected the ten added permanent cases in the actual-repository/recording-MockClient group. Eight update cases cover missing, null, zero, negative, string, fractional, unsafe and another Event's ID. Every case asserts ApiDataException, writeOutcomeUnknown=true and **exactly one PUT**, proving no subsequent budget request. The valid-ID control asserts returned id=5 and two PUTs. Detail tests reject null and mismatched IDs; despite its title saying “missing,” its fixture uses explicit null. Missing detail identity follows the same required reader, verified by source. No additional diagnostic is necessary to resolve that distinction.

The original missing-ID counterexample is therefore directly covered and corrected. Server response identity is required at the authoritative boundary; unsaved draft IDs remain nullable. Requested-ID consistency uses the requested Event ID, without mixing Event and GroupBudget namespaces.

### Matching-source execution evidence

Evidence root: `docs/evidence/FDI/BATCH-02.4/`. Recorded start **2026-12-01 10:58:30 UTC / 17:58:30 +07:00**; no exact end time is inferred.

| Evidence | Verified result |
|---|---|
| Exact five-file targeted command in commands.txt | Response-boundary, trip API, closure, financial-boundary and event-workspace tests: **173 passed**, unfiltered terminal summary, direct **exit=0**. |
| flutter analyze | **No issues found**, direct **exit=0**. |
| Mutation output | Removing the identity guard makes the missing/null update cases fail; retained terminal reports two failures and **mutated exit=1**. Post-run source recheck matches current inputs. |
| Input integrity | **6 matching current hashes**, zero mismatches; only the two scoped files differ from 02.3's recorded inputs. |

These are independently inspected retained executions, not reviewer reruns. Earlier native/Web results are reused only for unaffected behavior, not described as whole-suite executions of this new snapshot. No additional diagnostic, browser or backend execution was needed.

### Final dispositions and gate

| Item | Final disposition |
|---|---|
| **R1–R7** | **CLOSED within reviewed Batch 02 scope**, including the final R4.3 identity residual. |
| **FDI-002** | **CLOSED in scope.** |
| **FDI-013** | **CLOSED in scope.** Required Event identity now blocks further mutation on malformed responses; previous response/timestamp corrections remain accepted. |
| **FDI-028** | **CLOSED in scope**, with previously verified exact input, monetary bounds and compiled-Web numeric-boundary evidence. |

Previously disclosed live/platform, opt-in decoding, Trip/User timestamp-contract and unrelated T04/T05/T07 limitations remain; this is not full application or release acceptance. No implementation/permanent-test changes, backend operations, Git mutations, commit, push or next-milestone work occurred during this review.

The preceding report was **43,021 bytes**, SHA-256 `5ac44837567b9f20e8ae328122848c0c2a66e650a79503b70886831305d28043`; this append preserves that prefix byte-for-byte.

**Final verdict: PASS (scoped). No mandatory Batch 02 blocker remains. Recommend the local checkpoint for human approval; no checkpoint operation was performed. Stop at the acceptance gate.**
