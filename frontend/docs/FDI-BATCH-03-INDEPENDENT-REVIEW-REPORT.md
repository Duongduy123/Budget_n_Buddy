# FDI-BATCH-03-R — Financial mutation safety independent acceptance

**Independent reviewer: Codex (Sol A), distinct from Sonnet A, the implementer. 2026-12-01, Asia/Saigon. Verdict: PARTIAL (scoped). No local checkpoint recommended.**

T04's metadata boundary is corrected. T03's real-identity submission is corrected but its asynchronous membership result is not account-fenced. T05 implements meaningful stable-key persistence/recovery behavior, but recovery classification, restoration ordering and actor binding still permit loss or misattribution of unresolved operations.

## Scope and dispositions

Verified HEAD `6571d3b53d3986b09ac4e252ff96270a68886664`, branch `refactor/duy/theme`; Batch 03 remains uncommitted. Read the implementation report, T03/T04/T05 contracts, relevant canonical member/wallet/transfer contracts, backend timestamp/transfer clarification T06-B02 and retained evidence. Bounded read-only inspection of WalletService.transfer confirmed its replay/error ordering. No backend runtime operation occurred. Accepted T01/CLEAN-01/Batch 02/FE-SEC were reused rather than reopened.

| Task / audit item | Disposition |
|---|---|
| **T03 / FDI-001** | **PARTIALLY CLOSED.** Email/real-ID submission and canonical membership reload work; late membership completion can overwrite the next account's state (B03-R4). |
| **T04 / FDI-030** | **CLOSED in scope.** Metadata allowlist excludes balance even when the caller supplies one, edit balance is read-only, and canonical reload remains. No new bank-sync guarantee is claimed. |
| **T05 / FDI-003** | **PARTIALLY CLOSED.** Stable same-key explicit recovery, persist-before-send and normal account restoration work, but B03-R1–R3/R5 prevent acceptance of the full lifecycle. |

## Mandatory findings

### B03-R1 — P1: recovery HTTP 400 discards the earlier uncertain operation

**Location:** `wallet_controller.dart:297–305`, `_dispatchTransfer`.

The definitive-rejection predicate special-cases recovery 404, but treats **every 400** as definite even during recovery. That response only rejects the current recovery attempt; it does not prove an earlier uncertain send never executed. The backend clarification says ownership/currency checks precede key lookup. Bounded inspection of `../Budget_n_Buddy/backend/src/main/java/com/budgetbuddy/wallet/WalletService.java:176–211` confirms currency mismatch raises a 400-producing IllegalArgumentException before consulting the persisted key. This can occur after an earlier transfer applied; no balance inference resolves its history.

**Independently reproduced, actual controller/repository and MockClient:** first POST times out; explicit same-key recovery returns 400 “Wallet currencies must match”; the pending record is deleted and the message says the transfer was not performed. Another confirmation sends a **third POST with a new key**, while the first two used the original key. This proves replacement-key eligibility after uncertainty, not live duplicate balance movement.

**Required correction:** classify first-send and recovery errors separately. Preserve the original operation/key/payload when recovery 400/404 does not establish its historical result; do not claim nothing moved. Keep first-send definite rejection and valid same-key confirmation distinct. Add recovery-400 state/storage/request-count assertions, not just the existing recovery-404 case.

### B03-R2 — P1: a fresh transfer can overtake pending-record restoration

**Locations:** `wallet_controller.dart:99–112,177–189,194–240`; `transfer_operation_store.dart:49–55`.

Wallet loading starts `_restorePending` concurrently, publishes wallets and clears isLoading before awaiting restoration. transfer checks `_pending`/busy/closed, but does not wait for restoration or check the durable record. A slow read therefore leaves a window for a fresh intent to save over the account's unresolved record and dispatch. The eventual restore is discarded because a newer in-memory pending operation exists. This is a single-controller race, not a request for distributed multi-tab coordination.

**Independently reproduced:** hold the account's pending-operation load while wallet GET completes; start a new transfer; its save and POST occur before the old read returns, replacing the existing intent. Releasing the old read does not restore the original operation. The pending panel and entry guard only consult in-memory state, so do not close this window.

**Required correction:** establish restoration readiness before permitting a new intent, and prevent overwriting an unresolved durable record merely because it has not reached memory. Test slow restore versus new confirmation and preservation of the original key/body. Also fence delayed conflict-state saves conditionally by operation identity: the current unconditional `_store.save(conflict)` at controller line 308 is not protected by compare-key semantics, unlike clear. A late old completion must not overwrite a newer same-account operation. This latter ordering risk is source-based; it was not separately executed.

### B03-R3 — P1: new operation owner and wallet identities are not validated at entry

**Locations:** `wallet_controller.dart:194–238`; `wallet_transfer_operation.dart:42–63`; `api_wallet_repo.dart` transfer submission boundary.

The transfer factory validates amount but copies owner/source/destination integers without checking validity. The controller does not require userId to equal currentUserId, or validate positive/safe distinct wallet IDs, before saving and dispatching. The strict stored-record decoder cannot protect a newly created operation that bypasses it.

**Independently reproduced:** controller loads account 2, then transfer is called with owner 9 and wallet IDs 1/3. One POST goes out with userId=9; the controller still belongs to 2 and displays a pending operation owned by 9. An HTTP userId parameter does not bind credentials to that owner; the backend uses its authenticated actor. This is not proof of a live cross-account money movement, but is a concrete broken actor/record boundary and can make recovery inaccessible (`recoverTransfer` subsequently checks owner equality).

**Required correction:** bind new intent to the active account and reject mismatched/no actor and invalid wallet identities before persistence/network. Validate applicable wallet membership/distinctness at the authorized boundary without inventing identities. Add zero-request tests for stale caller owner, invalid IDs and same-wallet input. Preserve the correct captured owner across awaits, including departure during persistence (the existing epoch check after save is useful).

### B03-R4 — P2: membership reload has no account-generation fence

**Location:** `trip_controller.dart:222–246`, `_addMemberVia`.

The existing load method uses a request guard, but the newly changed membership flow does not capture/check account identity or generation around POST/GET. It finds the current list entry by tripId after the await and replaces its members, even after clear/account switch. Its error completions also notify the current controller without a fence.

**Independently reproduced:** start account A's add/member GET for Event 5 and hold the GET; clear and load account B's Event 5; release A's old member result. Current user remains B, but its Event members become the old response. Same Event IDs across accounts are legitimate for shared Events, so resource-ID matching alone is insufficient. No user directory or new endpoint is required.

**Required correction:** fence membership completions by captured actor/session and Event context before editing/notifying current state. Preserve confirmed add versus failed reload semantics. Test late success/error across clear/account switch. For lost add responses, retain honest uncertainty rather than interpreting a generic failure as evidence no membership mutation occurred; no blind automatic repeat POST.

### B03-R5 — P2: new stored-operation decode path can normalize malformed Web numbers

**Locations:** `transfer_operation_store.dart:41,64`; `wallet_transfer_operation.dart:88–113`.

The new store uses ordinary jsonDecode, then validates decoded `int` types. On compiled Flutter Web the ordinary decoder normalizes tokens such as `1e3` or `9007199254740990.5` into int-typed values before that check. A syntactically valid stored record carrying such an invalid monetary token can therefore become dispatchable under a different integer amount. The earlier accepted Batch 02 compiled probe already demonstrated these precise ordinary-decoder semantics; this finding concerns the **new local persistence path**, not a reopening of its corrected HTTP boundary.

This is a source-derived Web correctness gap, not an additional executed Batch 03 browser diagnostic. The retained nine checks test canonical save/load, max+1 rejection and a directly supplied fractional 1.5, not adversarial stored raw numeric text that rounds to an integer. Their success does not cover this case.

**Required correction:** validate persisted financial numeric tokens before lossy decoding (reuse the accepted exact-number boundary where appropriate). Regress raw stored exponent/near-boundary fractional amount and ID tokens through the real compiled-Web store and explicit recovery; malformed records must cause zero financial requests. Do not repair a corrupted operation by generating a replacement key.

## Positive verification and remaining lifecycle limits

T03 sends trimmed email only to the contracted member endpoint; the dialog no longer manufactures identity or collects a name as proof. Real server-ID submission remains. Confirmed add triggers authoritative member reload, reload failure stays confirmed with a separate message, and no submitted member is optimistically appended. Event/GroupBudget namespaces remain distinct. The defect is the asynchronous application of those results, not the removal of simulated identity.

T04 `Wallet.toMetadataJson` allows name, walletType, optional provider/maskedAccount and defaultWallet only. The repository uses it independently of UI restrictions; balances/currency/linked/owner IDs cannot bypass the boundary through the old create serializer. Controller rejects changed cached balance with zero requests; valid metadata updates reload authoritative balances. Opening balance, exact amount handling and actual transfer responses remain available. Existing sync limitations were not expanded into unrelated UI remediation.

T05 generates one short random key per new intent and retains immutable payload fields; ordinary concurrent confirmations are single-flight. A successful save precedes dispatch, save failure sends nothing, and departure during save causes an epoch check before dispatch. Explicit recovery reuses the original payload/key; no automatic replay or invented receipt/lookup exists. Timeout/network/5xx/malformed success normally retain the record. First-send 400/404, recovery 404, 409 conflict, restart restoration after awaiting load, and late-success isolation have meaningful positive tests. R1–R3 identify untested schedules outside those positive cases.

Per-store FIFO and compare-key clear protect the tested ordered-save/removal scenarios. They do not implement cross-tab ownership: multiple instances share one account key, and can overwrite another tab's operation. This conflicts with the draft contract's separate-tab wording; the reported MVP limitation must be explicit in acceptance, not described as satisfied by account scoping. It is deferred here per the requested MVP boundary, rather than requiring a distributed framework. The single-controller restoration loss above remains mandatory regardless.

409 is persisted as conflict and cannot automatically recover or mint a key. Acknowledgement explicitly deletes it; it is not proof that money did not move. The panel's “check balances then acknowledge” wording should explicitly preserve this uncertainty, since balance inspection cannot resolve history. Store clear ignores failed removal/exception, so a confirmed record can reappear after reload/restart. Replaying that record with the same key is supported by the backend; this review does not claim that clear failure alone automatically creates a new-key transfer. Cleanup-failure and late-conflict persistence deserve controlled-storage regressions during correction; current 9/9 storage checks are not failure-injection coverage.

## Tests, evidence and preserved foundations

Evidence root: `docs/evidence/FDI/BATCH-03/`. Independently verified **22/22 execution-time input hashes match current files**. Recorded window: **2026-12-01 11:18:03–11:19:05 UTC / 18:18:03–18:19:05 +07:00**.

| Evidence | Verified result and limits |
|---|---|
| Exact 18-file affected command | Unfiltered **425 passed**, direct **exit=0**. Inspected the 33 new safety cases and relevant migrated assertions. This is retained evidence, not a reviewer suite rerun. |
| flutter analyze | Clean, direct **exit=0**. |
| Separate unit baseline command | 17 passed / one known seeded-dashboard-total failure, direct **exit=1**. No full suite or unrelated UI remediation. |
| Compiled-Web execution | **9/9**, RESULT OK, runner PASS, foreignRequests=[]/pageErrors=[], direct **exit=0**. Entry uses real SharedPreferences/localStorage and checks key generation, exact canonical amount round trip, owner-separated keys, compare-key clear, state and ordered saves. It does not execute transfer HTTP recovery or late controller lifecycle races. |
| Web provenance | Exact target/build/host/runner command templates retained. Actual final build artifact still exists and independently matches recorded SHA-256 `88497374552d3f74ca1ba070288be946ff781152fe2cccbd6ace63bf2f5ed6b1`; entry and reused runner hashes also match. This is compiled Flutter in Chrome, not Node-only arithmetic. No reviewer Web rerun. |
| Mutations | Twelve final logs contain actual failing assertions and direct exit=1. Summary records both T05f attempts: initial exit=0 undetected, corrected case exit=1 detected. Current T05f raw file contains the corrected run only; initial unfiltered output is not separately retained, so that initial attempt is implementer-reported in the summary, not independently inspectable raw execution. Never count it as detected. |

The two Batch 02 transfer assertions were strengthened correctly: neither an older nor later balance GET resolves the pending transfer, and explicit recovery must resend the same key/body. The old unrelated create-after-transfer blocking assertion was removed as the transfer guard became operation-specific; the create-wallet unknown-response guard remains in source. Other interface/import updates do not justify weakening unrelated assertions. The new restoration/recovery-400/foreign-owner cases are absent from the passing suite.

ApiClient, ApiFields, ExactJson and accepted FE-SEC tests have no diff against 6571d3b. FinancialApi/VndAmount and ApiDataException remain in the HTTP financial path. The new persistence decoder exception is specifically R5. App supplies the durable transfer store. Existing T01 account clear/activate wiring is unchanged; B03-R4 is a new unfenced membership flow, not a reopened accepted controller review.

## Additional independent executions

Only `flutter test --no-pub --reporter expanded .dart_tool/batch03_review_probe_test.dart` was added: **4 diagnostic cases passed, direct exit 0**, asserting observed recovery-400 replacement-key eligibility, restoration overwrite, foreign-owner submission and late member overwrite. Passing confirms defects, not acceptance. All HTTP was mocked with dummy data.

Raw output/status/source: `docs/evidence/FDI/BATCH-03/review-probe.stdout-stderr.txt`, `review-probe.exit-status.txt`, `review-probe-source.txt`. Source post-run SHA-256 `e6656d809c4619c305984273c738876f52555ff7f72ffb8049c3369a3057c194`. Temporary executable source removed; no permanent tests or implementation changed. No backend/Docker operation, full affected/full-suite rerun, browser run, Git mutation, commit, push or next milestone occurred. Backend inspection was read-only and bounded to transfer validation/replay ordering, not runtime verification.

**Final verdict: PARTIAL (scoped). T04/FDI-030 closed; T03/FDI-001 and T05/FDI-003 partially closed. Mandatory corrections: B03-R1–R5. No local checkpoint recommendation. Stop at the human acceptance gate.**
