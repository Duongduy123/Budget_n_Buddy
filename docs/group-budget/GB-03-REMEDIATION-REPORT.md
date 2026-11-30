# GB-03.1 targeted remediation report

Prepared 2026-11-30, Asia/Saigon. **Implementation recommendation: PASS candidate for independent remediation closure review.** This report does not replace the independent GB-03 review verdict or human acceptance. Public standalone finance remains OFF; no GB-03R/GB-04, commit, push, deployment or production migration was performed.

## 1. Baseline and bounded delta

Branch `feat/ai-interface`, HEAD `90af7f12f695619a3fe3ac4efcc3cc4ef0d1fe5e`. Started from the reviewed uncommitted GB-03 candidate, not a clean GB-02 checkout. Preserved existing changes, handoff/task contract and original review evidence.

The remediation changes only these five backend source/test files relative to the reviewed manifest:

- `GroupFinancialReadService.java`: historical participant union and resource/authorization distinction.
- `V18__canonical_group_settlement_scope.sql`: specifically named audit trigger suspension, authorized for the unaccepted V18 candidate.
- `GroupSettlementMigrationPostgresTest.java`: valid explicit V17 payment/offset effects and exact migration/replay assertions.
- New `GroupSummaryRemediationPostgresTest.java`: permanent historical summary, real-filter HTTP, mixed-ledger and disable-after-use recovery tests.
- New `GroupSettlementRollbackPostgresTest.java`: promoted late-DDL rollback probe, with additional whole financial-table comparisons.

Documentation: Technical Design §4.4 records the approved M3-only audit exception; both FE/BE contracts clarify historical summary participants and broad-read HTTP status codes; this report records evidence. No Domain Contract change. Original implementation/review reports remain historical records.

## 2. Closure matrix

| Finding | Correction | Executed evidence | Implementation status |
|---|---|---|---|
| R1: historical financial participants disappear without membership | Distinct union of membership, live current-scope payers and active current-scope allocation participants; left join membership; absent membership -> inactive MEMBER presentation, no persisted row/access grant | `GroupSummaryRemediationPostgresTest.historicalParticipantWithoutMembershipMustRemainInEventSummary` | PASS candidate |
| R2: invalid historical route/APPLIED fixture | Derive actual V17 route and obligation state, record exact immutable request/hash, reproduce wallet/receipt/notification/version effects, validate exact bilateral preview before proposal insertion and correct APPLIED transitions | `GroupSettlementMigrationPostgresTest.historicalReceiptConsentAndProvenanceSurviveM3AndReplay` | PASS candidate |
| F1: archived/missing summary returns 403 | Check active resource first, then active actor/membership, within existing RR transaction; historical recovery paths unchanged | `GroupSummaryRemediationPostgresTest.broadReadHttpResourceAndAuthorizationMatrix` | PASS candidate |
| M3 audit policy discrepancy | Suspend/re-enable only `trg_event_expense_splits_audit`; no proposal trigger operation; no blanket USER/FK/integrity suspension | Positive migration exact timestamps/enabled states; `GroupSettlementRollbackPostgresTest.failedViewCreationRollsBackColumnsConstraintsTriggersAndBackfill` | PASS candidate; approved exception documented |

## 3. R1: exact summary behavior

Participant identity now comes from a SQL UNION of:

1. Every membership record, including `left_at` history.
2. `coalesce(paid_by_user_id,user_id)` on nondeleted transactions in the current canonical group.
3. Users of nonretired splits joined to those same live scoped expenses.

Membership is left joined. Existing role/left_at semantics remain; a missing membership is represented as inactive with legacy MEMBER presentation. It does not recreate membership, confer owner identity or authorize a broad read. Canonical debt balances and existing paid/share/count/unallocated calculations are reused. Both the group read bean and Event outer method retain REPEATABLE_READ.

Permanent regression constructs a historical payer B and split-only participant C, removes their membership rows to represent legacy retained financial data, and retains a separate `left_at` member. It also creates retired allocation history and a deleted expense. Both canonical and Event member-summary services must return the same participant IDs and exact values:

| Participant | Paid | Share | Net | Outstanding | Count | Unallocated | Active |
|---|---:|---:|---:|---|---:|---:|---|
| Historical payer B | 125000 | 30000 | 95000 | Receivable 90000, payable 0 | 2 | 5000 | false |
| Split-only C | 0 | 70000 | -70000 | Payable 70000, receivable 0 | 0 | 0 | false |

Displayed paid totals equal live spending 125000. Retired/deleted-only participant is excluded; existing left_at member remains inactive; owner role remains OWNER. Reads leave the financial snapshot unchanged and create no membership rows. Historical participants, former members and outsiders cannot use their history to obtain broad group/Event summaries. Existing management tests continue checking role-derived ownership DTO flags.

The promoted mixed-ledger probe also executes two payments and two APPLIED offsets on the same obligation: original 100000 = paid 20000 + offset 20000 + remaining 60000; payment count 2, obligation version 4. Each offset leaves both wallet rows unchanged. Spending remains 240000, limit 500000 -> remaining 260000; group debt 60000 counted once. Event/group projection and member totals remain compatible.

## 4. R2: valid explicit V17 fixture

Compared accepted GB-02 MemberPaymentService and DebtOffsetService with the fixture transitions. The accepted fingerprint string remains `debtId:recipientUserId:fromWalletId:toWalletId:amount:expectedDebtVersion:expectedRoutingVersion`, SHA256 UTF-8. Production payment/offset code and historical fingerprints were not changed.

This uses the explicitly allowed **faithful explicit fixture** approach, not a claim that the accepted V17 application binary was executed. Flyway first creates a disposable schema at target V17. The test then derives and checks pre-request eligibility from its actual rows:

- Creditor's active default VND wallet identity.
- User routing version plus split routing version: actual `1:0` after wallet creation.
- Obligation version 0, remaining 50000, successful installment count 0.
- Positive payment 10000, below remaining amount, with available source funds.

It stores the original immutable PaymentRequest, key and fingerprint before the transition. One transaction writes installment 1 receipt, debits B 10000, credits A 10000, increments the obligation version to 1, keeps partial settlement flags, and writes PAYMENT_SENT/PAYMENT_RECEIVED notifications with their financial event keys. Assertions verify balances 140000/160000 immediately after payment, count 1 and remaining 40000.

A reciprocal expense creates a 10000 reverse debt. Self shares are represented as well. The exact consent plan is 10000 in each direction at expected versions 1/0. A fixture helper reads the V17 debt view in accepted ordering, derives the maximum reciprocal amount, and verifies the exact sorted allocation identities, amounts and versions before inserting proposals. It creates one PENDING proposal and another proposal with the same valid plan; the latter is APPLIED transactionally. Both affected split versions increase to 2/1; reverse debt becomes settled, forward remaining becomes 30000; both APPLIED notifications are written. Wallet rows remain identical across application. A pending proposal with older consent is a valid retained state after another operation changes its debt; it is not silently applied or repaired.

A separate Event in the same schema provides a valid 100/100 reciprocal pending proposal. Its forward unpaid allocation is retired before moving the parent expense, retaining original Trip provenance. This avoids referencing an already settled reverse debt for the retired-history consent case. Legacy manual settlement coverage is retained.

The actual V17->V18 upgrade compares:

- Existing split/proposal rows exactly, excluding only the new group column: IDs, Trip provenance, timestamps, flags and versions preserved.
- Wallets, receipts/keys/fingerprints, proposal allocations and notification rows exactly.
- User rows (including route versions) and transaction rows exactly.
- Every Event debt-view row before/after.
- Retired split canonical group derived from its own historical Trip, despite moved parent.
- Required trigger enabled states after successful migration.

Replay returns the original receipt and pending proposal ID using the immutable original request/key/exact expectedPlan. Rows remain unchanged. Changed payment amount with original key and changed proposal plan with original key both reject; wallet/receipt/split/proposal/allocation/notification comparisons remain unchanged. Production replay checks are not weakened.

## 5. Audit policy and late failure

Inspected accepted V17 migration sources: V7 installs `trg_event_expense_splits_audit`; the V17 proposal table has no audit trigger. V18 now disables only that named split audit trigger around schema-normalization backfill and re-enables it in the same transaction. No trigger is disabled on proposals. Foreign-key and financial integrity triggers remain enabled.

Technical Design §4.4 records the user's GB-03.1 bounded exception: preserve historical updated_at during M3 normalization, never use blanket USER suppression or establish a general audit bypass. V1–V17 remain byte-identical. No Flyway history deletion, repair or checksum workaround occurred.

Promoted late-DDL regression introduces a view-name collision after creating a clean V17 fixture. V18 fails at view creation **after** column/FK/trigger/backfill operations. The test compares exact columns, constraints, trigger definitions/enabled states and financial rows (users, expenses, splits, wallets, payments, proposals, allocations, notifications). No V18 history row is committed. The expected failure is asserted and is not counted as a failing test. Successful migration separately compares timestamp-bearing rows exactly and verifies triggers enabled.

## 6. F1 HTTP and historical recovery

Real security-filter MockMvc coverage runs authorized owner/member, outsider, missing and archived cases for all three routes:

- `/api/group-budgets/{id}/summary`
- `/api/group-budgets/{id}/members/summary`
- `/api/group-budgets/{id}/transactions/{transactionId}/splits`

Active authorized -> 200; active outsider -> 403 GROUP_ACCESS_DENIED; missing/archived -> 404 GROUP_NOT_FOUND. A departed member is denied broad access. That member can still pay their own debt, retrieve/replay the receipt and read own group debt after archive. Existing proposal-history/archive tests remain green. Historical recovery endpoints were not given the new broad-read resource gate.

## 7. Commands, environment and results

Docker Java 17.0.11/Maven 3.9.6 image `bb-gb01-maven-cache-v2`; dedicated PostgreSQL 16.15 container `bb-gb01-postgres`, no host port bindings. Created fresh disposable **gb031_test**, preserving original `gb03_*`/review evidence. AI/push simulated and schedulers disabled. Standalone enablement is test-local only. Host Maven installation was not needed.

Initial `createdb` immediately after container start failed because PostgreSQL had not yet opened its socket; retry after startup succeeded. No database repair or fallback developer URL was used. A documentation script hit Windows default decoding on UTF-8; rerun explicitly used UTF-8. Neither was reported as a test failure.

```powershell
docker inspect bb-gb01-postgres --format '{{.State.Status}} {{json .HostConfig.PortBindings}}'
docker start bb-gb01-postgres
docker exec bb-gb01-postgres createdb -U bb_test gb031_test
docker run --name bb-gb031-focused --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -w /work -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb031_test bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && mvn -B -Dtest=GroupSummaryRemediationPostgresTest,GroupSettlementMigrationPostgresTest,GroupSettlementRollbackPostgresTest test'
docker run --name bb-gb031-final --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -w /work -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb031_test -e BB_ACCEPTANCE_DB_URL=jdbc:postgresql://localhost:5432/gb031_test bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && mvn -B -Dtest=GroupSummaryRemediationPostgresTest,GroupSettlementRollbackPostgresTest,GroupSettlementPostgresTest,GroupSettlementMigrationPostgresTest,GroupScopeMigrationPostgresTest,GroupTransactionScopePostgresTest,GroupBudgetManagementPostgresTest,GroupBudgetRemediationPostgresTest,GroupMetadataMigrationPostgresTest,GroupScopeRemediationPostgresTest,MemberPaymentPostgresTest,GroupExpensePostgresAcceptanceTest,AiAgentWorkflowTest,TransactionWalletAnalyticsTest,AgentMoneyValidationTest test'
```

Focused run: **7/7 pass**, zero failures/errors/skips, BUILD SUCCESS at `2026-11-30T11:59:41Z`. Then strengthened fixture self-share/route/transaction/changed-plan and rollback financial-table assertions; final run includes those changes.

Final: **77 tests, 0 failures, 0 errors, 0 skips**, BUILD SUCCESS at `2026-11-30T12:00:51Z` / **19:00:51 Asia/Saigon**, container exit 0.

| Suite | Passed |
|---|---:|
| GroupSummaryRemediationPostgresTest | 4 |
| GroupSettlementRollbackPostgresTest | 1 |
| GroupSettlementMigrationPostgresTest | 2 |
| GroupSettlementPostgresTest | 6 |
| MemberPaymentPostgresTest | 28 |
| GroupScopeRemediationPostgresTest | 5 |
| GroupTransactionScopePostgresTest | 3 |
| GroupScopeMigrationPostgresTest | 2 |
| GroupBudgetManagementPostgresTest | 9 |
| GroupBudgetRemediationPostgresTest | 6 |
| GroupMetadataMigrationPostgresTest | 2 |
| GroupExpensePostgresAcceptanceTest | 2 |
| AiAgentWorkflowTest | 4 |
| AgentMoneyValidationTest | 1 |
| TransactionWalletAnalyticsTest | 2 |

New empty-database migration was exercised when the focused context started on gb031_test; final migration tests separately rebuilt disposable V17 schemas and upgraded with the final V18. Accepted same-scope/no-op, stale-source, payment/move and lifecycle regressions remain in the final run. No valid previous assertion was weakened.

## 8. Evidence and preservation

Retained:

- `backend/target/gb031-focused-reports/`, `gb031-focused.log`: intermediate seven-test run.
- `backend/target/gb031-final-reports/`, `gb031-final.log`: final XML and full log.
- `backend/target/gb031-tested-src/`: exact `/work/src` from final container.
- `backend/target/gb031-source-hashes.json`: sorted 271-file SHA256 manifest, digest **e03e7ac6379b9f90ad3b6d05caf5b5f49e361adce47e652a6e18e7b189fd8ac1**.

Each current source/test/resource matches the tested copy, zero mismatches. Comparing the original GB-03 manifest yields precisely the five backend delta files listed in section 1. All 17 accepted migration hashes match the baseline. SecurityConfig SHA256 remains **9d8d49ed46dcf33d92fb047c86e1ff30368f150f887478793ecfb297a7b0b177**. Index remains empty and `git diff --check` passes. Original evidence directories and manifests remain unchanged.

Evidence capture used `docker cp bb-gb031-final:/work/target/surefire-reports/. backend/target/gb031-final-reports`, corresponding `/work/src/.` copy, and full `docker logs bb-gb031-final` output. These are machine-local ignored artifacts; do not confuse them with committed portable evidence.

After final checks, `docker stop bb-gb01-postgres` succeeded and restored the dedicated container to its original stopped state. Test containers/databases/evidence were retained. Git's host-global ignore-file permission warning did not prevent repository status/diff/hash verification.

## 9. Remaining limits and gate

R2 is a bounded faithful explicit V17 fixture, not an old-binary or restored-production execution. No exhaustive concurrency/production-scale proof is claimed. Existing raw SQL Trip hard-delete, release security, query/lock scale, GB-04 worker/alerts and GB-06 frontend/activation concerns remain at their approved gates. Unrelated legacy test fixture maintenance was not expanded.

**Recommend PASS as the GB-03.1 implementation candidate. Stop for independent remediation closure review and human acceptance.** No accepted checkpoint or GB-03R/GB-04 authorization is inferred from this result.
