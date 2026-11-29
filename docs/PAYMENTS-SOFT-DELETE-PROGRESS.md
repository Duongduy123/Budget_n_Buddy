# Payments and soft deletion implementation

## Plan and AI simulation follow-up — 2026-11-29

- Implemented the approved one-plan/user/day model: CREATE/APPEND/REPLACE, explicit
  consent, user-row locking, version checks, per-request idempotent receipts and
  detail/receipt read APIs. V15 fails on historical duplicates without deleting them.
- Parser checks Gemini completion/blocked states and strict JSON; local HTTP
  simulation covers transport/fallback/timeouts. Blank image HTTP validation now
  returns the same INVALID_IMAGE contract as service validation.
- Minimal Flutter dialog asks append/replace, freezes/retries exact pending request,
  and does not trust model-provided request keys. Picker preserves original by default
  and rejects unsupported formats with a message; >1 MiB compression remains for the new frontend.
- Final backend: 88 tests / 15 suites, zero failures/errors/skips; PostgreSQL 55432
  and offline loopback provider. Full Flutter: 153 tests passed. See
  docs/CHECKPOINT-PLAN-AI-SIMULATION.md and docs/DAILY-PLAN-FRONTEND-CONTRACT.md.
- Checkpoint scope is automated backend/integration acceptance. Live AI/OCR,
  compression quality, browser/device walkthrough and live FCM remain unverified.

## Approved decisions

Internal VND balances only. Direct member transfers and individual debt payments.
Sender selects the source wallet; creditor configures a receiving wallet per debt,
otherwise the current default is used. At most three successful payments per debt;
the third must clear the remainder. Bilateral offsets require both parties' consent.
Account closure preserves recorded wallet balances. No restore or reversal workflow.

## Step 1 — source review completed

- Baseline contains 265 dirty/untracked status entries; preserve all existing work.
- Migrations currently end at V9. Never rewrite V1–V9.
- Existing wallet transfers only allow wallets owned by the same user.
- Existing settlement marks every outstanding share of a member, without moving money.
- Notifications require a budget-alert source; payment sources need an additive change.
- Existing mutation paths acquire event/expense locks in different orders. Lock-order
  unification must precede enabling payment endpoints or soft deletion.
- Reports include native SQL as well as JPA queries. Entity filtering alone is insufficient.
- Legacy manual settlements must retain provenance, with no retroactive wallet movement.

## Execution checklist

- [x] Step 1: map existing behavior and compatibility constraints.
- [x] Step 2: additive schema and migration verification.
- [x] Step 3: unified debt calculation and legacy settlement provenance.
- [x] Step 4: consistent locks and authorization across existing mutation paths.
- [x] Step 5: direct transfers, idempotent receipts and durable notifications.
- [x] Step 6: partial debt payments and receiving-wallet configuration.
- [x] Step 7: bilateral offset proposals and consent.
- [x] Step 8: soft deletion and historical-resource protection.
- [x] Step 9: Flutter flows and retirement of manual settlement.
- [ ] Step 10: automated PostgreSQL/HTTP/Flutter acceptance passed; manual browser/device acceptance pending.

Backend and Flutter implementation now includes steps 8–9. Automated acceptance
has passed; manual browser/device acceptance is pending. Earlier sections below
record historical checkpoints and are superseded by the final lifecycle section.

## Step 2 review

- Isolated PostgreSQL container `bb-payments-acceptance`, localhost:55432; application
  database on port 5433 was not used or migrated.
- Fresh-schema Flyway V1–V10 passed through the existing integration suites.
- Dedicated test upgrades an isolated V9 schema containing real user/wallet records;
  verifies balances, legacy settlement provenance, unique request keys and notification source constraints.
- Clean Maven review: 13 tests, zero failures/errors/skips (migration, finance,
  group allocations, push fencing). Log: `backend/payments-foundation-clean-review.log`.
- An earlier incremental Maven test compilation failed on missing cached feature classes;
  clean compilation and execution resolved it. Earlier failure log retained.
- V1–V9 unchanged. No payment API, account-deletion behavior or Flutter flow enabled yet.

The last statement above records the step-2 checkpoint, not the current API state.

## Step 3 review — unified debt read model

- V11 adds `event_debt_balances`: original, paid, applied offset, historical manual
  settlement, remaining and payment-count values. Self-funded shares are excluded.
- Event summaries and `GET /api/events/{id}/debts` use that read model. Historical
  group members may read their event; unrelated accounts cannot.
- Invalid/overpaid debt data fails closed rather than silently clamping to zero.
- Fixed existing null validation on immutable participant lists (`contains(null)`
  could throw even when every participant was valid).
- Clean step-3 review passed 11 PostgreSQL tests.

## Step 4 review — concurrency and fresh state

- FinancialMutationGuard acquires user rows sorted by ID, then event rows sorted by
  ID, before existing expense/wallet locks. Includes historical members and payers.
- Applies to transaction mutations, wallet mutations, membership/ownership changes,
  event mutations and account deletion. Changed participant discovery aborts with
  a conflict before writes; account state is checked while its row is locked.
- Mutation services refresh locked JPA entities so request-local cached data does
  not overwrite committed balances/expense changes.
- Independent PostgreSQL connections verify both member and event rows are locked.
  Opposing transfers and duplicate requests exercise the shared lock order.
- Expanded step-4 review passed 25 PostgreSQL/HTTP tests.

## Steps 5–6 review — transfer and debt payment

- New payment service/controller support direct member transfers, per-debt payment,
  receipts, request-key lookup, history and creditor-controlled receiving wallets.
- Recipient lookup requires an exact registered email. Returns receiving-wallet
  identity, never another user's wallet balance or private wallet list.
- Sender selects source wallet; default is supported. The submitted destination
  must match current routing. Debt version detects changes between review and pay.
- User locks protect default/receiving-wallet selection; wallet locks are ordered.
  Receipt, both balances, obligation state and two notifications commit together.
- Unique sender/request key plus a payload fingerprint handles retry and key misuse.
  Successful payment slots are unique per debt, numbered 1–3; slot 3 clears remainder.
- Payment and offset notification sources reuse the existing fenced delivery queue;
  failed delivery cannot roll back committed money movement.
- Manual event settlement now returns HTTP 409 after ownership validation. Existing
  service/HTTP acceptance tests now repay through the actual wallet-payment flow.
- Expenses with even partial payment cannot be edited, detached or deleted.
- Step-6 combined clean review passed 34 tests, including competing final payments,
  opposing transfers, notification-write rollback and worker compatibility.

## Step 7 review — bilateral offsets

- Two parties agree to a proposal; proposer consent is recorded by creation, only
  counterparty may accept/reject, only proposer may cancel. No owner override.
- Allocation follows oldest obligations first, uses the smaller reciprocal total,
  updates no wallet balance and consumes no payment slots.
- V12 preserves superseded split rows and uses an active-only unique index. Proposal
  history retains its references after edits instead of preventing legitimate edits.
- Version or active-allocation changes make acceptance STALE. Repeated resolution
  cannot apply the offset or notifications again.
- New tests cover consent, replay, offset after partial payment, stale-on-payment,
  stale-on-expense-edit and retained proposal allocation history.
- Review found and fixed rollback-only propagation when catching a missing debt
  from a transactional service. Stale detection now uses a non-throwing lookup.
- Final combined clean review: 37 tests, zero failures/errors/skips. Evidence:
  `backend/payments-step7-final-review.log` and `backend/target/surefire-reports/`.
  Includes real HTTP, migration upgrade, authentication, finance, group debt,
  payment/offset and push-lease tests. No claim of full-project acceptance yet.

## Remaining work at the step-7 checkpoint (historical)

- Step 8 must replace existing hard deletes before this feature is considered ready.
  In particular, new payment/proposal foreign keys intentionally retain history;
  current account/event/wallet hard-delete paths can hit those constraints.
- Implement account closure eligibility, soft transaction deletion, owner-only
  group cancellation, archived resources, active-account authentication filtering
  and the corresponding reporting/AI filters.
- Step 9 must replace the Flutter manual-settlement UI and implement transfer,
  installment, receiving-wallet, offset-consent and deletion-check flows.
- Flutter/manual browser/device acceptance and live FCM delivery have not been run
  for this change. Only the dedicated acceptance database has received V10–V12.

## Review corrections for steps 1–7

The following corrections supersede the corresponding implementation descriptions
above. Wallet registration, wallet edit forms and steps 8–10 remain deferred by the
user's instruction.

- Former members receive only debt rows where they are debtor or creditor. Active
  members retain the event-wide list. Party-only receipt/history access is retained.
- Offset creation requires an exact preview containing amount and ordered allocation
  rows with debt IDs, allocated amounts and obligation versions. Validation takes
  place under the existing mutation locks, before proposal/notification inserts.
- Preview API is `GET /api/events/{id}/debt-offset-proposals/preview?counterpartyUserId=...`.
  Clients copy its response into `expectedPlan` on proposal creation. A different
  total, different allocation IDs or different versions produces HTTP 409. Replays
  compare consent with the stored proposal.
- Payment `amount` accepts only integral JSON numbers. Fractional and coerced textual
  input fails deserialization with HTTP 400. This applies to both payment endpoints.
- V13 adds independent receiving-route revisions on users and expense splits. Wallet
  routing changes advance the user revision through a database trigger. Configuring
  a debt receiving wallet advances only its routing revision. Balance movements do
  not advance routing revisions.
- Destination responses now include `routingVersion`. Payment requests must copy it
  into `expectedRoutingVersion`, alongside the destination wallet ID. The version is
  included in the idempotency fingerprint. X → Y → X invalidates the old request.
  `expectedDebtVersion` continues to protect the obligation itself.
- Group summaries use a REPEATABLE_READ transaction at their service entry point.
  Account-closure scope discovery uses EXISTS branches. Proposal lists load proposal
  rows and allocation rows in two bulk queries after membership authorization.
- Offset allocation and resolution logic now has explicit preview, comparison,
  authorization and stale-detection helpers. The read-model APPLIED fixture has
  reciprocal allocation rows of equal value.

### Verification of corrections

- Initial regression after access/consent/routing changes passed 21 tests.
- Expanded regression passed 27 tests before the final additional consent case.
- Final clean Maven run passed **44 tests with zero failures, errors or skips** across
  eight PostgreSQL/HTTP suites. Evidence is in `backend/payments-review-fixes-final.log`
  and `backend/target/surefire-reports/`.
- Added coverage for former-member privacy and own receipts, changed preview amount,
  unchanged total with replaced allocation IDs, receiver X → Y → X, routing changes
  preserving an offset proposal, reject/cancel authorization and repeat resolution.
- Real HTTP tests send `40000.9` to both payment endpoints and verify unchanged wallet
  balances, debt remainder, payment count and financial notifications.
- Concurrent payment and offset acceptance use separate executor threads and a start
  latch. The test waits for both, then checks both wallets, both debt directions,
  payment count, proposal state and notification counts for the committed outcome.
- `git diff --check` passed on the scoped source/test changes. Test execution used
  the dedicated localhost:55432 acceptance database. V13 was also exercised by the
  isolated-schema V9 upgrade test.
- No dedicated deterministic concurrent-writer summary test or performance benchmark
  was added. Snapshot isolation and bounded query counts were checked in source and
  through the existing HTTP summary regressions. Browser/device and live FCM delivery
  verification remain pending in the later acceptance work.

## Concurrent departure debt-read correction

- `listForMember` now evaluates active membership and debt-party visibility in the
  same SQL statement as the debt read. It no longer caches an `active` flag before
  reading newer debt rows. The statement also checks that the account is active.
- The earlier membership check remains for forbidden-access errors, but does not
  authorize the subsequent result by itself. No schema or write-lock change is needed.
- A PostgreSQL regression pauses the reader immediately before the debt query,
  commits the member's departure and a new expense between two other members, then
  resumes the reader. It checks only the departed member's own debt is returned,
  their old receipt remains accessible, active members see both debts, and an outsider
  is denied. Latches coordinate the ordering without sleeps.
- Before the fix, the regression failed with two debt IDs instead of the expected
  own-debt ID: `backend/debt-read-race-before-fix.log`.
- An intermediate regression run failed because its query interception did not match
  the new SQL's four parameters. The matcher was corrected; the intermediate evidence
  is retained in `backend/debt-read-race-final-review.log`.
- Final clean run on the dedicated localhost:55432 database passed **45 tests, zero
  failures/errors/skips** across the eight PostgreSQL/HTTP suites, including the new
  coordinated regression. Evidence: `backend/debt-read-race-verified.log` and Surefire
  XML reports. Wallet forms and steps 8–10 remain deferred.

## Steps 8–10 lifecycle implementation and final review

The user subsequently authorized steps 8–10 and remediation of the remaining Astra
findings, including the previously deferred wallet balance overwrite problem.

### Lifecycle and authorization

- Account deletion sets `users.deleted_at`, retaining the user, wallets and all shared
  financial records. Closing is blocked while the user owns an active group/event or
  has any outstanding payable/receivable. Recorded wallet balances are retained.
- Closure revokes bearer credentials, makes session identity checks fail, marks
  memberships as departed, removes push subscriptions and makes pending bilateral
  proposals STALE with notifications for both parties. Login rejects closed accounts.
- Login, profile updates and password changes acquire the same user lock as closure.
  User entity updates use DynamicUpdate so unchanged lifecycle fields are not written
  back from stale entities. Regression also rejects profile/password writes after closure.
- `GET /auth/users/{id}/closure-eligibility` provides an advisory preflight for the
  profile confirmation; DELETE repeats eligibility checks under financial locks.
- Transaction deletion sets the V10 audit fields and retires allocations, preserving
  FK references. The previous wallet deduction is refunded in the same transaction.
  Repeated deletion cannot refund twice. Group cancellation requires an active OWNER
  in the backend; private cancellation requires the transaction owner. Existing guards
  still block cancellation after any payment, offset or legacy settlement.
- JPA transaction reads and aggregates exclude deleted rows. The debt view already
  excludes deleted expenses. V14 updates the native financial-data-review view too;
  AI/report paths using transaction repositories inherit the JPA restriction.
- Event deletion now archives the event/group, retaining transactions, allocations
  and receipts. Outstanding debts block archive; settled history does not. Event
  mutation entry points reject archived events.
- Wallet deletion now archives a zero-balance wallet, retaining its history. Active
  expense references and explicit outstanding-debt receiving routes must be resolved
  first. Archived wallets are excluded from normal wallet operations.
- All schema columns used here already exist in V10. The only new migration is V14;
  V1–V13 were not rewritten in this phase. Only the dedicated test DB was migrated.

### Flutter and wallet correction

- The wallet page links to member transfers. The group finance panel links to debt
  payments, receipt history, receiving-wallet choice, offset preview/consent and
  owner cancellation. The manual-settlement button and its dead request were removed.
- A payment preview binds the server destination, obligation/routing versions and
  request key. A lost response retains the exact request for retry, including after
  leaving/reopening the screen, using a journal scoped to account and event. Pending
  unknown outcomes cannot be replaced via the preview controls. Definite 400/403/404/
  409 responses release the journal so the user can review again.
- Users can see their 100 most recent receipts independently of event membership.
  Backend receipt filtering remains party-only. Proposal acceptance shows allocated
  debt amounts; the backend remains authoritative for roles and STALE detection.
- Profile closure shows eligibility and confirms the retained-history behavior.
- Wallet metadata updates omit balance in Flutter and reject a non-null balance in
  the backend. The balance input is disabled for existing wallets. Renaming cannot
  overwrite money committed since the form opened.

### Acceptance and Astra finding disposition

- Routing regression creates Y before taking the old token, verifies the user routing
  revision stays unchanged during per-debt X → Y → X, rejects the old payment and
  verifies offset consent remains usable.
- Concurrent debt payments and payment/offset acceptance assert the expected stale
  obligation error, both wallet balances, remainders and financial notifications,
  including zero payment notifications when the competing payment fails.
- New lifecycle tests cover blocked/allowed account closure, retained wallet balance
  and receipts, pending-proposal invalidation, group owner authorization, physical
  audit-row retention, exactly-once refund, wallet/event archive and stale metadata.
- Final clean Maven run: **53 tests, zero failures/errors/skips**, eight dedicated
  PostgreSQL/HTTP suites. Raw evidence: `backend/lifecycle-final-reviewed.log` and
  Surefire XML. V9-to-latest migration upgrade includes V14.
- Full Flutter suite: **142 tests passed** in `frontend/lifecycle-flutter-final.log`.
  The new widget test loses a response, reopens the screen and verifies the retry
  keeps the same request key, amount and routing token.
- Scoped Flutter analyzer: **No issues found**, `frontend/lifecycle-final-analyze.log`.
- Web compilation succeeded to the separate `frontend/build/payments-review-web`
  output, `frontend/lifecycle-web-build.log`. This is compile evidence, not a manual
  browser walkthrough. No live bank/provider transfer or live FCM claim is made.
- Intermediate failed runs are retained: the old HTTP fixture expected settled
  history to block deletion; a new test initially expected the wrong closed-account
  exception type; the Flutter fake initially omitted the optional timeout argument.
  These were corrected and superseded by the passing runs above.
- Step 10 remains open for manual browser/phone walkthrough and live-device delivery.
  Automated acceptance is complete for the suites listed; legacy suites fixed to
  other PostgreSQL ports and the entire backend test catalog were not executed.

## Backend-first follow-up and frontend handoff

- Added actor-aware expense guard: actor is included before sorted user/event locks,
  then checked active under those locks. HTTP updates pass authenticated actor
  explicitly; update/delete and both transaction/event attach/detach entry points
  use the guard. Internal allocation checks retain their data-scope guard, so historical
  participants need not all remain active for an authorized actor to act.
- Coordinated PostgreSQL regression pauses update/delete before acquiring expense
  scope, commits account closure, then resumes. Both operations are rejected and
  leave the expense and wallet untouched.
- Added `GET /api/debts/mine`: actor-only obligations across events, independent of
  active memberships. Regression leaves a group with unpaid debt, creates another
  member's debt, verifies no leak and pays the former member's own obligation.
- Existing payment/proposal idempotency was retained. No duplicate-debit defect was
  established. One key identifies one business operation; retry keeps key/payload.
- Minimal Flutter changes invalidate unsent preview on source/email/amount edits,
  freeze the form during unknown outcome, show source in the confirmation and
  restore its saved label. Journal entries now include the individual request key;
  completion removes only that entry. Legacy single-entry journals can be recovered.
- The wallet payment page loads own debts from the new endpoint; offset creation uses
  the debt's real event ID. This is a minimal bridge, not a redesign for the new frontend.
- New integration document: `docs/FRONTEND-FINANCIAL-ACTION-CONTRACT.md` covers endpoints,
  real IDs, multi-selection consistency, amounts, versions, confirmation/recovery,
  idempotency scopes and unsupported bulk/retry assumptions.
- Backend regression: **55 tests passed**, no failures/errors/skips, eight PostgreSQL/
  HTTP suites on localhost:55432. Evidence: `backend/backend-contract-verified.log`.
  The earlier run failed only because Mockito stubbing invoked the transactional
  MANDATORY proxy outside a transaction; stubbing the underlying spy fixed the fixture.
- Two targeted Flutter tests passed: source/email/amount changes invalidate preview;
  a new send uses selected Y/60000; response loss and reopening retain the request.
  Multi-tab UI coordination and manual device acceptance remain for the new frontend.
- Final full Flutter regression: **143 tests passed**, `frontend/payment-contract-full-flutter.log`.
  Scoped analyzer: no issues, `frontend/payment-contract-final-analyze.log`.

## Approved plan completion: backend contracts and bounded UI

- Retained the actor-aware mutation guards and own-debt API already implemented;
  no additional schema or framework was required.
- Added coordinated coverage for mutation commit before account closure, for both
  update and delete. Closure retains the resulting wallet state and expense audit.
  Existing reverse-order tests reject old mutations when closure commits first.
- Real HTTP coverage now verifies own debts after departure, ignores a forged userId,
  denies unauthenticated access, excludes another member's new debt, repays the own
  debt and protects the resulting receipt against outsiders.
- Extended rollback regression to retry the same key after the synthetic notification
  failure is removed: one successful receipt/payment slot and two notifications.
- Minimal UI correction separates confirmation from mutable status messages and
  journals that confirmation. Failures produce a SnackBar as well as inline status.
- New Flutter regression runs two independent payment screens alive together with
  shared storage; both lose responses, keep distinct keys, then retry their exact
  payloads. Finishing A preserves B's journal, and finishing B clears only B.
- Final backend run: **57 tests, zero failures/errors/skips**, eight suites on the
  dedicated port 55432 DB; `backend/plan-acceptance.log` and Surefire XML.
- Full Flutter run: **144 tests passed**, `frontend/plan-final-flutter.log`.
  Scoped analyzer: **No issues found**, `frontend/plan-final-analyze-clean.log`.
- Updated `docs/FRONTEND-FINANCIAL-ACTION-CONTRACT.md` with confirmation behavior
  and acceptance evidence. Manual browser multi-tab/device/live FCM acceptance and
  the legacy backend catalog remain unverified; step 10 retains that boundary.
# AI action/parser and payment refresh follow-up — 2026-11-29

- Closed the five contract-review findings in the approved scope: exact integer AI
  action money, retained and validated plan items, sanitized DB constraint errors,
  payment-page refresh with separate GET-failure handling, and explicit image parse
  failure codes. No migration was required; existing dirty-worktree changes retained.
- Final clean backend acceptance: 77 tests across 13 suites, zero failures/errors/
  skips; dedicated PostgreSQL localhost:55432. Evidence: backend/ai-contract-fixes-final.log
  and Surefire XML. Full Flutter 150 tests passed; scoped analyzer no issues.
- Frontend compression remains a handoff requirement: trigger above 1 MiB, target
  1 MiB, show quality-warning toast when compressed and preview the result. Backend
  byte/pixel ceilings are independent configurable safety limits, not measured OCR targets.
- Details and remaining live/manual boundaries: docs/AI-ACTION-PARSER-FIXES-2026-11-29.md.
  Current wire/UI requirements: docs/FRONTEND-BACKEND-CONTRACT.md and the financial contract.



## Review remediation 2026-11-29

- Plan journal retains SUCCEEDED + receipt before chat cache updates; legacy pending
  records are supported. Retry/restart does not create a new operation from a
  completed matching record. Successful records currently have no automatic TTL.
- SAVE_PLAN rejects non-text/null/blank/oversized titles before mutation.
- Text/image AI output shares strict whole-array validation, no fractional/string/
  overflow amounts, partial output or trailing JSON. Real AI text failures do not
  silently fall back to regex; offline text rules remain available.
- Image validation now decodes after size/dimension checks and rejects truncated
  PNG pixel data as INVALID_IMAGE before provider processing.
- Evidence and limits: see REVIEW-REMEDIATION-2026-11-29.md.


## Money/transfer follow-up 2026-11-29

Cookie session persistence after password change accepted by user. Exact money
validation extended across tool/HTTP inputs and Flutter monetary decoding/forms.
57 backend tests and 155 Flutter tests passed; full Flutter analyzer clean.
AI own-wallet transfer confirmation remains incomplete (inspect-only scope).
User-to-user transfers exist, but direct receiving wallet is recipient default,
not a per-transfer selection. Full findings and evidence:
MONEY-AND-TRANSFER-REVIEW-2026-11-29.md.
