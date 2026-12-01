# FDI-02-T01-R — Combined independent acceptance review

**2026-12-01, Asia/Saigon — PARTIAL (scoped). No local checkpoint recommended.**

T01 substantially improves cookie-only logout and account cache clearing, but mandatory lifecycle defects remain. The retained **251/251** passing affected tests and clean analysis are verified for matching source; they do not cover the counterexamples below.

## Scope, baseline and decisions

Verified repository `D:/HCMUT/K261/dath-cnpm/ass/fe`, branch `refactor/duy/theme`, HEAD **b432838a3bd0878292305add572b078bf8c8b2f3**. The tracked delta is exactly **11 authorized production files, +737/-203**:

- app.dart; ApiAuthRepo, MockAuthRepo and AuthRepo.
- AuthController and BuddyController.
- WalletController, TemplateController, DashboardController, BudgetController and TransactionController.

Three new permanent tests are present: account_logout_test.dart (15), account_state_isolation_test.dart (16), buddy_account_isolation_test.dart (13). Total **44**. Planning, audit, reports and evidence remain untracked alongside the candidate. No Git mutation was performed.

Read: implementation/readiness reports, T01 contract, original FDI-006/007/024, and the recorded D1–D4 approvals. The approved implementation record supersedes the readiness document's proposed clear-after-remote timing: D1 exposes confirmed/notAttempted/unverified; D2 retains owner-stamped histories while rejecting ambiguous legacy entries; D3 immediately ends app authentication/clears financial state while preserving cleanup credentials and preventing new actions; D4 promotes three providers to explicitly owned app fields. Approval records were inspected, not independently re-obtained.

No accepted FE-SEC file is modified against b432838. Its five transport/config/test hashes remain in the matching execution manifest. FE-SEC transport behavior, backend architecture and the complete FDI audit were not reopened.

## Finding dispositions

| Original finding | Disposition |
|---|---|
| FDI-024 | **PARTIALLY CLOSED.** Cookie-only remote POST and honest outcomes are corrected. New auth-state/persistence and logout action-entry defects prevent complete lifecycle acceptance (T01-R1/R2). |
| FDI-007 | **PARTIALLY CLOSED.** App-lifetime financial caches now clear and common cross-account/read races are fenced. Logout action entry and budget progress arbitration remain incomplete (R2/R4). |
| FDI-006 | **PARTIALLY CLOSED.** Actor capture, null refusal, per-owner history and stale reply isolation work in the reviewed paths. Late-success replay and unordered disk operations prevent complete closure (R3/R5). |

“CONFIRMED” below distinguishes traced source behavior from actual diagnostic execution. All diagnostic accounts, tokens and operations were dummy/mocked. No live financial mutation is claimed.

## Mandatory findings

### T01-R1 — P1 STATE: stale auth completion overwrites repository identity and persisted credentials

**Locations:** `lib/data/repos/api_auth_repo.dart:46–58,64–76,82–94,159–163`; `lib/features/auth/presentation/controllers/auth_controller.dart:61–73,102–129`.

Controller operation sequencing is checked **after** repository login has already installed a Bearer, awaited token persistence and assigned _currentUser. ApiAuthRepo has no corresponding revision fence. _discardStale deliberately skips cleanup when a newer account is authenticated, leaving the repository's late side effects intact.

**Independently reproduced with actual ApiAuthRepo/AuthController, MockClient and a controllable preferences store:**

1. A's login receives its response and enters a delayed token-a persistence write.
2. B logs in and completes, installing token-b and controller/repository user B.
3. Release A's storage completion.
4. Controller correctly rejects A's result, but repository cache becomes A and durable storage becomes token-a. Client RAM still holds token-b.

Assertions observed: controller user2; repo.getCurrentUser user1; client token-b; backing preferences token-a. Diagnostic **passed, direct exit0** confirming the inconsistency.

**Impact:** cache restoration can select A and an app restart can recover A's credential while the controller had accepted B. FE-SEC HTTP-generation protection cannot fence post-HTTP preferences work. The “newer login vs slower restore” permanent test checks the controller only and its fake restore does not simulate these repository/persistence side effects.

**Minimal correction:** fence repository identity, credential installation and persistence across auth operation revisions; invalidate pending work at logout start while retaining only credentials needed for the captured cleanup. Prevent old token writes/removals from overtaking newer account storage. Do not clear B's valid credentials to repair A. Add held-storage and actual-repository tests in both completion orders. This is within T01, not a transport refactor.

### T01-R2 — P1 STATE: new authenticated writes can start during logout

**Locations:** `auth_controller.dart:35,195–245,259–267`; `app.dart:325–330`; unchanged callers `profile_page.dart:22–24,65–70,524–530`, `wallets_page.dart:47–55,199–217`, `record_expense_page.dart:569–614`; financial write entry points including `wallet_controller.dart:76–81`.

isAuthenticated becomes false immediately, but user remains nonnull until cleanup finishes. Existing forms gate on **user != null**, not isAuthenticated. updateProfile has no entry guard and calls the repository before its post-await guard. Financial controllers clear their epoch at logout start but still accept newly started writes afterward. A later same-epoch completion can repopulate cleared state or issue a reload.

**Independently reproduced:** hold the pre-logout hook, call logout, verify isLoggingOut=true, then call updateProfile with the retained user. The actual ApiAuthRepo issues **one authenticated PUT while logout is in progress**. The post-await guard merely suppresses the result; it does not prevent the write. Diagnostic passed, exit0.

The Profile logout handler awaits logout before navigating away; its other controls remain sourced from nonnull user in that interval. Thus changing isAuthenticated alone does not establish the approved D3 action barrier.

**Minimal correction:** make authenticated actor/action entry unavailable at logout start, including existing user-based form checks and controller/repository entry paths, without destroying the captured remote cleanup credential. Add a small held-logout app/form test asserting zero new profile/financial requests and no state repopulation. No full browser/platform test is necessary.

**Widget boundary assessment:** no exploratory widget run was needed to prove this defect: the real controller/repository diagnostic proves dispatch, and the inspected form guards/navigation establish why the existing wiring test is insufficient. A controller flag assertion cannot certify a UI that does not consult that flag.

### T01-R3 — P1 STATE: late successful Buddy action is restored as executable and can be submitted twice

**Locations:** `buddy_controller.dart:72–87,336–364,380–394,398–428`; `buddy_action_card.dart:19–24,30,71–75`.

On account departure, A's conversation is serialized while a pending action still has isExecuted=false. A late success marks the detached original action object true but does not update A's persisted snapshot because the epoch changed. Returning A loads a new action object from the saved false flag; the card enables confirmation again.

**Independently reproduced:** deliver a CREATE_TRANSACTION proposal to A, start execution, switch to B and let A's snapshot save, return success for the old execution, then return to A and restore history. The restored proposal has isExecuted=false. Executing it records a second identical-owner action call: **[1,1]**.

Diagnostic output:

```text
CONFIRMED: same stored A action offered unexecuted and submitted a second time after late success.
00:00 +1: All tests passed!
```

This demonstrates duplicate submission eligibility, **not two live committed transactions**. For action types lacking backend creation idempotency, it is a concrete duplicate-execution risk. The existing late-action test verifies only that B's chat stays empty; its proposal is not restored and retried as A.

**Disposition of reported limitation:** cannot safely defer this path wholesale to T16. Minimal T01 containment must prevent an already-submitted restored proposal being offered as a fresh executable action, or reconcile a known late success under the correct owner. Do not implement full financial journals, invent idempotency support or broaden AI architecture in this task. General unknown-outcome/receipt recovery can remain T16 after this concrete replay path is contained.

### T01-R4 — P2 STATE: Budget progress refresh can overwrite newer post-save progress

**Locations:** `budget_controller.dart:70–105,108–116,159–163`.

Full load uses _writeSeq to reject pre-mutation budget-list reads. refreshProgress captures only _epoch and _progressSeq. saveBudget neither invalidates that progress sequence nor checks it before assigning its own progress response.

**Source-confirmed schedule, not separately executed:** start refreshProgress and hold its old progress result; complete saveBudget and its post-save progress read; release the old refresh. Epoch and progress sequence still match, so line115 replaces new progress with old progress. Conversely, independent load/refresh/save progress writers do not share complete latest-request arbitration.

**Minimal correction:** apply one coherent progress revision/mutation fence to every path that assigns _currentProgress. Preserve confirmed write outcome and bounded GET correction. Add held refresh-versus-save and load-versus-refresh tests; existing “pre-save read” test covers load(), not this path.

### T01-R5 — P2 STATE: owner capture does not order Buddy persistence within an account

**Locations:** `buddy_controller.dart:157–166,380–394,430–432`.

_persist captures the correct key and JSON before awaiting, fixing cross-account attribution. It has **no per-key serialization or revision**, however. Independent setString operations may complete in reverse order, and resetSession starts an asynchronous greeting save then independently removes the same key. Expired-history removal likewise has no ordering fence with newer same-owner saves.

**Source-confirmed missing guarantee:** older snapshot completion is not prevented from replacing a newer snapshot under the same key when storage completion order inverts. The reviewer did not execute a disk-order inversion or claim it occurs on every installed storage implementation. The task explicitly requires this guarantee; plain capture of owner/epoch cannot supply it. The 13 Buddy tests use ordinary mocked preferences and do not hold/reorder setString/remove operations.

**Minimal correction:** order save/remove operations per captured account key or use an equivalent monotonic snapshot policy. Capture reset/load epoch and mutation revision where needed so an older reset/load cleanup cannot erase newer same-account history. Add controlled storage-completion tests. Preserve D2's owner attribution and legacy rejection; no new persistence framework is required.

## S1/S2/S3 and lifecycle assessment

- **Logout transport/outcomes:** ApiAuthRepo now attempts the existing endpoint when either a Bearer or restored user indicates a session. Bearer and cookie-only fixtures assert one POST; cookie-only fixture checks CSRF, not actual browser cookie delivery. 2xx maps to confirmed; rejection/network/timeout maps to unverified; no known session maps to notAttempted. Acknowledgement is not proof that every remote credential/device is revoked.
- **Bounded cleanup/reentrancy:** pre-hook is capped at3s; production repo POST at3s; _loggingOut prevents ordinary duplicate controller logout and the 401 callback recursion. Hook → remote → local order is preserved. The fake-repo stale-auth tests expect a second cleanup call after a stale completion; “one POST” is not a blanket count across stale reauthentication cleanup.
- **Restoration/profile:** controller user clears on current failed restoration/login; stale controller completions are checked. Repository side effects remain R1. The profile test's fake returns immediately and is not a controlled delayed repository/cache/persistence test.
- **Five financial controllers:** all provide clear()/owner state; app clear invalidates pending epochs on real auth transitions. Wallet and Dashboard have latest-read sequence fences; Transaction/Template/Budget full loads additionally reject pre-write snapshots and bound corrective GETs to at most two rereads. These are GET corrections, not mutation replay. R4 is a separate unguarded progress path. Epoch checks do not authorize writes started after logout (R2).
- **App ownership:** the three promoted controllers are fields, supplied with .value and disposed explicitly. Injected Auth/Category/Trip/Notification ownership conventions remain. Same-account wallet/template load suppression is present in source. The new wiring test compares currentUserId before/after clearError, not a repository request counter, so that assertion alone does not prove absence of duplicate loads.
- **Compatibility:** Category/Trip/Notification and push implementation files are unchanged. Their existing guards remain. Notifications/push are intentionally cleared after bounded remote cleanup to retain device token availability; that approved exception does not justify new authenticated financial/profile writes.
- **Buddy positives:** explicit actor and epoch; null actor refuses init/send/recommend/action; account changes clear messages/timers and reset initialization; captured payload/key avoids writing A history under B; owner stamp rejects legacy ambiguous history. Load/reply guards protect B memory. Same-owner disk ordering and late-action restoration are not covered by those guards.
- No full page rendering/account-switch visibility claim follows from controller-only tests. The one app test validates provider clearing after logout; it does not hold logout open, interact with still-visible forms, render B loading/failure across tabs, or verify restored action affordances.

## Evidence verification and assertion coverage

Inspected `docs/evidence/FDI/T01/` commands, raw output, direct statuses, manifest and post-run hash checks. **All32 execution-time entries independently match current files**: 11 production, 3 new tests, 5 accepted FE-SEC files and 13 other existing test files. No FE-SEC tracked delta exists against b432838.

Retained window: **2026-12-01 04:57:56–04:59:03 UTC / 11:57:56–11:59:03 +07:00**.

| Evidence | Verified result |
|---|---|
| Affected suite: 18 explicitly named test files in commands.txt | **251 passed**, unfiltered terminal summary; direct status **exit=0** |
| flutter analyze | Clean, direct **exit=0** |
| persistent_header_test.dart, separate command | **24 passed / 2 failed**, direct **exit=1** |
| Execution input manifest | **32 matched, zero mismatches**; accepted FE-SEC hashes preserved |

The exact affected command is retained in `docs/evidence/FDI/T01/commands.txt`: three new T01 files, three FE-SEC files and12 other affected files. The thirteenth other manifest test is the separately executed persistent-header file. No full-suite acceptance is inferred.

### What the 44 new tests actually cover

| New file | Count | Meaningful assertions / limits |
|---|---:|---|
| account_logout_test.dart | 15 | Five actual-repo/mockHTTP outcome cases: cookie-only, Bearer, no session,5xx,timeout. Five controller lifecycle cases: flag/reentrancy, cleanup on throw, uncertainty,401 recursion, hook order. Five stale/controller cases: restore/login after logout, failed restore, profile after logout, newer login versus restore. They do not control actual repo token storage ordering or block updateProfile entry during logout. |
| account_state_isolation_test.dart | 16 | Wallet4 (A/B ordering, failed B visibility on notifications, latest read, late write); Template2 (A/B, pre-write reread); Dashboard2 (A/B failure, latest); Budget2 (A/B, pre-save full load); Transaction5 (A/B, filters, pre-add reread, late write, latest); App1 (cleared providers/same-owner flag). These are meaningful but not all per-controller combinations or budget progress refresh races. |
| buddy_account_isolation_test.dart | 13 | Four reply/history/action isolation cases; four history restoration/owner-stamp/load cases; two null/logout cases; timer transition, actor self-sync and same-actor no-op. “Slow disk” exercises getInstance scheduling, not controlled storage-write completion. Timer test cancels before switching; it does not advance a real20s interval. Late action test checks B only and does not replay A's restored proposal. |

Thus251/251 is a real affected regression result for matching source, but not adequate coverage of the required lifecycle invariants. It is not rerun merely to reproduce the same passing assertions.

### Persistent-header baseline comparison

The two current failures match the retained earlier baseline names: Personal Finance fixed-header (Bad state: No element) and1280×800 proportions (current50.704374216513784 versus <50). Earlier FE-SEC evidence records the same named baseline failures in a **two-file** comparison. That supports keeping them separate from authentication regressions; it is not a complete baseline source-hash attestation or proof of date causality. No UI remediation or full-suite rerun was undertaken. The separate demo-total baseline failure was not rerun by this review.

## Actual additional executions

Only two temporary diagnostics were run; both used dummy/mocked services/preferences and contacted no backend:

1. `flutter test --no-pub --reporter expanded .dart_tool/t01_review_probe_test.dart`: **1 diagnostic passed, direct exit0**. Confirmed late-success proposal restored false and submitted twice.
2. `flutter test --no-pub --reporter expanded .dart_tool/t01_auth_review_probe_test.dart`: **2 diagnostics passed, direct exit0**. Confirmed stale actual-repo/persistent-token overwrite and new profile PUT during held logout.

These tests asserted observed defects; their “passed” status is not acceptance. Temporary files were removed. No permanent test was changed. Budget progress and Buddy same-account disk-order findings are source-based, not represented as executed diagnostics.

No backend/Docker operation, browser/platform run, full-suite run, Git mutation or implementation change occurred. Only this report was intentionally retained from the review.

## Gate and minimal correction scope

**Mandatory:** close R1–R5 within the existing architecture and allowed lifecycle scope; add narrow regressions for actual repository/storage ordering, logout action entry, restored submitted actions and competing progress writers. Re-review exact changes and use matching-source affected evidence.

**Deferred:** full financial journals/idempotency/receipt architecture in T16, live cookie-only logout/reload and remote revocation checks, mobile/browser/platform acceptance, chat-image privacy/storage design and unrelated header/demo failures. Deferred work does not excuse the demonstrated T01 replay path.

**Final verdict: PARTIAL (scoped). FDI-006/007/024 remain partially remediated. No local checkpoint recommendation. Stop at the combined human acceptance gate.**

## T01-R.1 — Combined closure review (2026-12-01, Asia/Saigon)

**Closure verdict: PARTIAL (scoped). R2–R5 are closed; R1 is closed for ApiAuthRepo but remains open in the shared mock/demo authentication path. No local checkpoint recommended.** This section supersedes the earlier finding dispositions only to the extent stated below. It reviews T01.1 against the five mandatory findings, rather than repeating T01 or FE-SEC acceptance.

### Remediation boundary and source identity

HEAD remains `b432838a3bd0878292305add572b078bf8c8b2f3`, branch `refactor/duy/theme`. The cumulative tracked T01 + T01.1 delta is 13 production files, +1169/-307. The earlier T01 was uncommitted: a standalone prior source tree is unavailable, so these totals must not be described as a standalone T01.1 Git diff. The earlier report/source locations, retained manifests and current source establish the following remediation changes:

- ApiAuthRepo revision checks now precede identity/credential installation; token reads, writes and removal share one queue. AuthRepo gains logout-start invalidation; AuthController invokes it before notifying listeners and removes stale-completion logout cleanup.
- AuthController hides the actor during logout and guards profile entry. All five financial controllers close on clear, refuse new work while closed and reopen through app.dart's authenticated path. Cleanup credentials remain held internally until the remote step.
- Buddy actions serialize an ID and submitted marker. Dispatch waits for successful marker persistence; submitted actions cannot dispatch again. Late success updates the original owner's matching action. The card exposes an unresolved status instead of confirmation.
- All budget progress writers share a revision, including mutation completion. Confirmed saves remain confirmed if only the follow-up read fails. Corrective full reads remain bounded.
- Buddy storage reads, saves, removals and action updates share a per-account queue. Expiry removal compares the stored value; reset replaces history with one snapshot.

The two production scope extensions (Buddy action model/card) directly support R3; the controlled preferences helper is test-only. No new dependency or transport modification is present. The disclosed formatter cleanup is not a reviewer execution. Current tracked scope matches the retained 13-file inventory. All **34/34 execution-manifest SHA-256 entries match current bytes**, checked before and after the additional diagnostic. The five accepted FE-SEC entries match the retained values; their behavior is reused, not reviewed anew.

### Individual closure dispositions

| Finding | Disposition and source basis | Counterexample coverage inspected |
|---|---|---|
| **R1** | **PARTIALLY CLOSED.** Actual API path corrected: `api_auth_repo.dart:31–44,49–100,149–188,194–213,233–263`; controller invalidation at `auth_controller.dart:181`. MockAuthRepo's no-op invalidation leaves a concrete stale-identity path (finding below). | `account_logout_test.dart:433–565`: controlled backing-store completion, repo identity, client Bearer and durable token, both auth response orders, stale restore failure and logout's captured Bearer. These test side effects, not just controller state. |
| **R2** | **CLOSED (scoped).** `auth_controller.dart:40,169–182,252–267`; API profile entry at `api_auth_repo.dart:194–197`; five controllers' clear/entry guards and `app.dart:275–305,332–336`. No new authenticated profile/financial dispatch starts during held logout; original cleanup credential remains available. | `account_logout_test.dart:302–313,522–547,580–625`: zero new requests, one cleanup POST with A's Bearer. `account_state_isolation_test.dart:589–677,814–882`: closed controllers refuse entry, reopening works, real ProfilePage edit control becomes disabled and opens no dialog. Some fake mutators are not individually counted, but their actual entry guards were inspected. |
| **R3** | **CLOSED (scoped).** `buddy_controller.dart:346–429`; serialized model state and card guard. Successful storage precedes dispatch, duplicate entry is refused, and unknown outcomes remain submitted. | `buddy_account_isolation_test.dart:412–565`: restore A after late success and attempt execution again; restore before reply; timeout/non-success; duplicate confirmation; persistence failure; departure during marker write; card visibility. Assertions include actual repository dispatch list `[1]`, and zero dispatch on persistence failure. |
| **R4** | **CLOSED (scoped).** `budget_controller.dart:87–142,151–216`: shared progress revision across load/refresh/save, write fence and at most two corrective re-reads. Confirmed write/read-failure distinction is preserved. | `account_state_isolation_test.dart:681–812`: controlled progress completion in competing orders, both load/refresh orders, write failure versus read failure and exactly three reads under repeated writes. |
| **R5** | **CLOSED (scoped).** `buddy_controller.dart:433–575`, reset path: all operations for one key serialize; immutable snapshot/key capture precedes awaits; conditional expiry deletion cannot erase a newer snapshot. | `buddy_account_isolation_test.dart:588–704`: held backing-store writes, second operation not started early, final durable content, save/reset in both orders, expiry/save and removal/save races, owner-stamp rejection. |

### Remaining mandatory finding — R1-M: mock/demo repository can restore a logged-out actor

**P2 STATE, mandatory for combined closure.** Exact locations: `lib/data/repos/mock_auth_repo.dart:23–29,33–45,49–52,56–62,65–67`; `lib/features/auth/presentation/controllers/auth_controller.dart:92,120,148`; reachable mock application wiring at `lib/main.dart:13,24–26`.

The controller now relies on repository invalidation rather than performing stale-completion logout cleanup. ApiAuthRepo fulfills that contract, but MockAuthRepo implements `invalidatePendingAuth()` as a no-op. Its delayed login/register/demo/profile methods still assign `_currentUser` after logout has cleared it. The stale controller result is discarded, leaving the repository repopulated. A later restoration accepts that actor. This is limited to the supported mock/demo path; it does **not** demonstrate leakage of production credentials or a backend session.

**Independently reproduced using actual MockAuthRepo and AuthController:** start `loginDemo()` without awaiting it; await `logout()`; await the original login; controller remains unauthenticated, but `repo.getCurrentUser()` is nonnull. Then `await controller.checkAuth()` returns true and the controller is authenticated again. The diagnostic asserts every step. Its passing result means the defect was observed, not that lifecycle acceptance passed. Production auth assertions do not cover this repository implementation; the existing stale fake tests now deliberately allow its repository side effects.

**Minimal correction required:** honor the same invalidation/revision contract in MockAuthRepo, fencing delayed identity installation and rejecting new work during logout while preserving the shared controller's protection of a newer session. Add a narrow actual-MockAuthRepo regression that asserts the repository stays empty after stale completion and restoration fails. Check its shared delayed login/register/demo/profile paths. Do not restore indiscriminate controller-side logout cleanup, which can clear a newer API session. This requires no FE-SEC or AI architecture change.

### Regression evidence and direct statuses

Inspected `docs/evidence/FDI/T01.1/commands.txt`, all 34 manifest entries, post-run hash recheck, unfiltered suite/analyzer output and their separate direct-status files. Recorded main-run window: **2026-12-01 07:43:43–07:44:12 UTC / 14:43:43–14:44:12 +07:00**.

| Evidence | Independently checked result |
|---|---|
| Exact affected command in commands.txt, same 18 named files as T01 | Terminal `+286: All tests passed!`; direct `exit=0`. This is retained execution evidence for matching current source, not a reviewer rerun. |
| `flutter analyze` | `No issues found!`; direct `exit=0`. |
| Three account-isolation test files | 24 auth + 28 financial/lifecycle + 27 Buddy = 79 cases; 35 additions over T01's 44. New assertions and relevant changed old assertions inspected. |
| Source integrity | 34 matched, zero mismatches on both reviewer checks; producer post-run recheck also records zero mismatches. |
| Mutation output | **13 named mutation logs**, each contains actual assertion failures and a failed-test terminal summary. M1b detects early durable-write dispatch; M1c detects B's token removal; M3a shows duplicate `[1,1]`; M4a/b show stale progress values; M5a/b detect early writes/removal. |

The README says “14 mutations,” but enumerates 13 and only 13 logs are present. This is a documentation count error. The mutation logs do not retain separate direct exit statuses or exact mutation patches, so their assertion output is supporting sensitivity evidence, not a reproducible historical source snapshot or independently verified mutation exit code. The main passing suite/analyzer do retain direct exit statuses. No historical mutation was reconstructed or rerun for this review.

The old fake stale-result expectations were changed from a second cleanup logout to one logout. That is correct for the production repository's new ownership contract, but does not establish conformance of MockAuthRepo. The six `activate()` additions reflect real app reopening. The permanent tests meaningfully detect the original production, progress, replay and storage-order counterexamples; the missing mock implementation assertion is the remaining gap.

### Actual additional executions

One temporary offline test source, `.dart_tool/t011_mock_review_probe_test.dart`, was created and removed after use. Its post-execution SHA-256 was `715347ad29949a8410063353357dbda161381470a2060af21f5b66de9db849ce`. The 34 production/permanent-test input hashes matched the recorded manifest both before and after execution.

Command: `flutter test --no-pub --reporter expanded .dart_tool/t011_mock_review_probe_test.dart`. **1 diagnostic passed, direct exit 0**, confirming R1-M. Raw output: `docs/evidence/FDI/T01.1/review-mock-probe.stdout-stderr.txt`; direct status: `review-mock-probe.exit-status.txt`. The diagnostic used only MockAuthRepo and AuthController, with no backend or remote request. Its assertion sequence is recorded above for reproduction.

An initial restricted invocation produced no captured output and did not finish; it was interrupted (wrapper exit 1). No test completion or Flutter exit status is inferred from that attempt. The single completed invocation used SDK-cache access outside the workspace. No full suite, affected-suite rerun, browser/platform run, backend/Docker operation, implementation/permanent-test change, commit or push occurred.

### Original audit dispositions, limits and gate

| Original audit item | Current disposition |
|---|---|
| **FDI-006** | **CLOSED within T01 scope:** R3/R5 now contain the demonstrated replay/storage races. General unknown-outcome recovery remains T16. |
| **FDI-007** | **CLOSED within T01 scope:** R2/R4 complete the five-controller action/read/mutation boundary. This is not acceptance of unrelated financial semantics. |
| **FDI-024** | **PARTIALLY CLOSED for combined lifecycle acceptance:** API cookie/Bearer cleanup and outcomes remain accepted; mock/demo stale-identity restoration prevents unqualified shared authentication closure (R1-M). |

Reuse unaffected accepted T01/FE-SEC evidence under their existing limits. Historical native/Chrome results are not T01.1 snapshot executions. Persistent-header baseline comparison remains as previously qualified; neither it nor the full suite was rerun. Live remote revocation/cookie reload, platform coverage, general T16 recovery and unrelated audit items remain deferred. Submitted unknown outcomes intentionally lose retry eligibility until later recovery work. Intermediate unaccepted T01 histories lack the new markers; no migration guarantee is established for those development snapshots. Nothing here certifies storage durability under platform failure or multiple independent processes.

**Final closure verdict: PARTIAL (scoped). Mandatory remaining correction: R1-M only. R2–R5 closed; FDI-006/007 closed within T01 scope; FDI-024 partially closed. No local checkpoint recommendation. Stop at the combined human acceptance gate.**

## FDI-CLEAN-01-R — Final T01 closure (2026-12-01)

**PASS (scoped).** The API-only cleanup removes the runtime MockAuthRepo, selection flags and demo authentication chain. R1-M is **resolved by removal**, rather than by repairing the remaining test-only fake. Production R1 and R2–R5 protections are preserved. FDI-006/007/024 are **closed within T01 scope**, with the previously stated live/platform and T16 limitations retained.

The combined [FDI-CLEAN-01 independent review](FDI-CLEAN-01-INDEPENDENT-REVIEW-REPORT.md) records source reachability, regression preservation, 45 matching execution hashes, retained 295 passing affected tests (direct exit 0), clean analysis (direct exit 0), and the separately retained three baseline failures (direct exit 1). No additional runtime diagnostic was needed. That report supersedes the preceding PARTIAL verdict for the reviewed cleanup snapshot.

**Local checkpoint recommended, subject to human approval.** No implementation, backend operation, commit, push or next-milestone execution was performed. Stop at the combined acceptance gate.

