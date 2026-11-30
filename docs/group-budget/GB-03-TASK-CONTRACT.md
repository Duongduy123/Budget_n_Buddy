# GB-03 — Canonical Allocation, Debt, Settlement and Financial Lifecycle

## 1. Role and Authorization

You are Sol, the backend implementation engineer for Budget&Buddy.

Astra owns architecture and independent review. You own implementation decisions within the approved architecture and task contract.

GB-01 and GB-02 have been accepted and checkpointed.

GB-03 implementation is authorized upon execution of this task.

Do not repeat architecture planning or reopen accepted milestones without concrete evidence of a regression.

## 2. Accepted Baseline

Expected branch:

`feat/ai-interface`

Accepted commits:

- GB-01: `949cb402b078d79f5cac19d3d6eec4362d474d0a`
- GB-02: `90af7f12f695619a3fe3ac4efcc3cc4ef0d1fe5e`

Expected starting HEAD:

`90af7f12f695619a3fe3ac4efcc3cc4ef0d1fe5e`

Latest accepted Flyway migration: V17.

Latest accepted focused regression evidence: 61/61 tests PASS, with zero failures, errors or skips.

The only expected unrelated working-tree modification is:

`backend/src/main/java/com/budgetbuddy/config/SecurityConfig.java`

Preserve this file byte-for-byte.

Do not stash, restore, modify or include it in GB-03 changes.

Verify the actual repository baseline before implementation.

## 3. Authoritative Documents

Read AGENTS.md and the relevant sections of:

- `docs/group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md`
- `docs/group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md`
- `docs/group-budget/GROUP_BUDGET_IMPLEMENTATION_PLAN.md`
- `docs/group-budget/GB-02-REVIEW-REPORT.md`
- `docs/FRONTEND-BACKEND-CONTRACT.md`
- `docs/FRONTEND-FINANCIAL-ACTION-CONTRACT.md`

The approved v1.1 architecture and GB-03 implementation contract are authoritative.

Use this prompt as the execution contract, not as a replacement for the detailed approved specifications.

If a genuine architectural conflict is discovered, report concrete evidence rather than silently changing an approved business rule.

## 4. Objective

Generalize the existing financial engine so Event-linked and standalone GroupBudgets share the same:

- Expense allocation.
- Debt calculation.
- Member payments.
- Debt offsets.
- Financial authorization.
- Archive and account-closure lifecycle.

GroupBudget becomes the canonical financial scope throughout these operations.

Trip remains the existing Event representation and compatibility context.

Do not introduce a second financial engine, synthetic Trips, duplicate accounting or speculative entity inheritance.

## 5. M3 — Schema and Historical Data Migration

Verify the latest migration version and implement M3 using the next available Flyway version, expected V18.

Implement the approved schema changes:

- Required INTEGER group_budget_id on event_expense_splits.
- Required INTEGER group_budget_id on debt_offset_proposals.
- Nullable Trip compatibility/provenance fields on these records.
- Approved foreign keys, indexes and deferred consistency checks.
- Canonical group_debt_balances view.
- Backward-compatible event_debt_balances projection.

Retain the existing transactions.trip_id column and valid Event mirrors.

Backfill expense splits and offset proposals from their own stored historical Trip associations.

Never infer a retired split's historical scope from its parent transaction's current group.

Preserve:

- Existing record IDs.
- Active and retired allocations.
- Monetary amounts.
- Payment receipts and associations.
- Payment request keys and exact fingerprints.
- Proposal statuses and allocation identities.
- Exact consent plans.
- Obligation and receiving-route versions.
- Historical timestamps.

Implement the approved deferred scope checks.

Active splits must match their current non-deleted parent transaction's canonical group.

Retired splits retain their original historical group.

Proposal allocations must reference splits from the same historical group as their proposal, including retired history.

Validate both child and relevant parent mutations.

Do not duplicate group scope onto member_payments or other records where the approved design derives it through existing associations.

Do not introduce financial arithmetic or wallet mutations into database triggers.

Stop on inconsistent or unmappable historical data. Report affected record IDs and reasons.

Do not automatically repair financial history.

Do not edit V1–V17.

## 6. Shared Expense Allocation

Generalize the existing EventExpenseAllocationService and TransactionService.

Reuse one financial writer for Event and standalone group expenses.

Support standalone allocation in the authorized isolated test environment.

Preserve:

- Equal and manual allocation.
- Exact whole-VND arithmetic.
- Allocation sum equal to expense amount.
- Unique valid participants.
- Active membership validation.
- Recorder/payer authorization.
- Wallet ownership and eligibility.
- Existing category restrictions.
- Paid, applied-offset and legacy-settled mutation guards.
- Historical allocation retirement.
- Existing transaction rollback behavior.

Preserve all accepted GB-02 invariants:

- Same-scope attachment is a no-op after locking and authorization.
- Explicit allocation updates remain distinct from attachment.
- Route-specific detach validates expected source under lock.
- Omitted and explicit-null scope inputs remain distinct.
- Association-only changes do not mutate wallet balances.
- Retired split scope remains immutable.
- Event-linked transactions retain valid Trip mirrors.
- Standalone transactions have null Trip.

Do not introduce separate standalone expense creation or allocation engines.

## 7. Canonical Debt Calculation

Implement group_debt_balances as the single authoritative live-debt calculation.

Reuse the approved V12 preaggregation approach.

Aggregate payments and applied offsets per split before joining.

Exclude:

- Retired allocations.
- Deleted expenses.
- Self-funded shares.
- Zero obligations.

Preserve the financial invariant:

originalAmount = paidAmount + offsetAmount + legacySettledAmount + remainingAmount

Remaining obligations must be nonnegative.

Preserve existing installment counts and obligation versions.

Implement event_debt_balances as a compatibility projection rather than a second debt calculation.

Retain existing Event view column names, types and ordering required by compatible callers.

Do not count payments or offsets as group spending.

Do not replace personal expense reporting with fair-share calculations.

Preserve authorized historical debt access for former members.

## 8. Member Payment Generalization

Generalize MemberPaymentService and related debt queries to canonical GroupBudget scope.

Reuse existing payment and wallet mutation logic.

Preserve:

- Request-key uniqueness.
- Historical request fingerprints.
- Exact idempotent replay behavior.
- Receiving-wallet eligibility.
- Receiving-route versions.
- Obligation versions.
- Maximum three installments.
- Third installment must clear the remaining obligation.
- Atomic debit and credit.
- Receipt persistence.
- Durable notification creation.

Acquire required split locks before wallet locks.

Do not add groupBudgetId to historical payment fingerprints.

Do not change historical request-key uniqueness semantics.

Verify historical payment replay after M3 using the original request payload and key.

The replay must return the original receipt without additional money movement, receipt creation, version changes or notifications.

Do not rewrite payment arithmetic unnecessarily.

## 9. Debt Offset Generalization

Generalize DebtOffsetService to canonical GroupBudget scope.

Preserve:

- Existing proposal IDs and request keys.
- Proposal allocation identities.
- Exact bilateral consent.
- expectedPlan semantics.
- Obligation version checks.
- Existing proposal lifecycle.
- Historical proposal access.
- Existing replay behavior.

Reject stale or invalidated consent plans.

Test consent invalidation when allocation details change even if aggregate amounts remain unchanged.

Applied offsets reduce debt without transferring wallet balances.

Never automatically apply an offset proposal during migration or archive.

Preserve historical proposal and allocation scope even if related expense allocations are later retired.

## 10. Shared Locking and Concurrency

Implement and preserve the approved common lock order:

users ascending
-> group_budgets ascending
-> trips ascending
-> transactions ascending
-> proposals ascending
-> splits ascending
-> wallets ascending

Discover the complete relevant scope before acquiring locks.

After locking:

- Refresh previously loaded entities.
- Revalidate actor status.
- Revalidate membership and ownership.
- Revalidate source and destination scope.
- Revalidate obligation, route and consent state.
- Reject changed or expanded scope using the approved conflict semantics.

Do not acquire additional user/group locks late.

Do not rely on stale JPA entities or cached membership.

Nested operations must reuse a complete held scope.

Generalize existing FinancialMutationGuard rather than introducing a separate financial locking architecture.

Preserve GB-01 account-closure concurrency tests and GB-02 payment-versus-move tests.

Do not introduce distributed locks or broad global locks.

## 11. Archive and Account Closure

Complete canonical financial lifecycle handling.

Use actual outstanding obligations for archive and account-closure validation.

Do not use aggregate netBalance as a settlement or closure eligibility test.

Standalone archive must:

- Reject outstanding obligations.
- Preserve financial records.
- Prevent new financial mutations.
- Preserve authorized historical access.

Event-linked archive must:

- Archive Event and associated GroupBudget atomically.
- Reject direct independent group archive with EVENT_ARCHIVE_REQUIRED.
- Preserve existing Event compatibility.

For successful archive:

- Applicable PENDING offset proposals become STALE.
- Durable notifications are created atomically.
- No wallet mutation occurs.
- Existing receipt and proposal history remains accessible to authorized parties.

Generalize account-closure discovery to standalone ownership, membership, expenses and obligations.

Preserve established ownership and historical-access rules.

Keep full lifetime alert evaluation and worker lifecycle integration assigned to GB-04.

## 12. Canonical Financial APIs and DTOs

Implement the GroupBudget financial endpoints assigned to GB-03 in the approved Technical Design.

Reuse the existing transaction, payment and offset engines.

Retain Event and Trip compatibility routes.

Implement canonical group and member summaries using a consistent snapshot.

Distinguish:

- totalSpent.
- remainingBudget.
- totalPaid.
- fairShare.
- netBalance.
- outstandingPayable.
- outstandingReceivable.
- totalOutstandingDebt.
- unallocatedAmount.

Tracking-only groups have null totalLimit and remainingBudget.

Do not invent forecasting or new budget periods.

Preserve positive integer IDs end-to-end.

Use nullable Event IDs for standalone financial responses.

Never substitute groupBudgetId for eventId.

Reuse existing TransactionDto and ownership DTO contracts.

Maintain legacy response compatibility where specified.

Preserve active-member authorization for broad financial reads.

Former members retain only their authorized own obligations, receipts and party proposals.

Do not expose another user's private wallet balance.

## 13. Financial Capability Boundary

Standalone finance may be enabled only in the dedicated isolated GB-03 acceptance environment.

Public capability must remain disabled.

Do not activate standalone finance in the development or production application.

Replace temporary phase restrictions only as necessary to support the approved test-only capability.

Preserve fail-closed behavior.

When standalone financial writes are disabled, use the approved error contract.

Do not silently convert unsupported group expenses into personal expenses.

Ensure the capability design preserves authorized reads and settlement/replay of existing obligations as specified in the approved contract.

Public activation requires later backend acceptance, compatible clients and explicit human approval.

## 14. Execution Environment

Docker execution is authorized.

Host Maven is not installed and does not need to be installed.

Reuse the existing Docker Maven/PostgreSQL testing infrastructure and cached dependencies.

Inspect actual container configuration before reuse.

Use dedicated disposable PostgreSQL databases or schemas.

Keep development and production databases untouched.

Use isolated source copies inside the build container to avoid Windows bind-mount file-lock issues.

Verify that the final tested source matches the final implementation candidate.

Do not reuse stale copied source or historical XML as new execution evidence.

Do not change unrelated security settings, Docker permissions or environment configuration.

## 15. Validation and Acceptance

Execute the GB-03 acceptance criteria defined in the approved Implementation Plan and Technical Design.

Organize implementation and validation into bounded schema, allocation, settlement and lifecycle slices.

Do not stop at a metadata-only or mocked-finance demonstration.

### Migration

Verify:

- Empty database migration.
- Representative V17-to-M3 upgrade.
- Historical active/retired split scope preservation.
- Pending and applied proposal preservation.
- Existing payment receipts and exact replay compatibility.
- Existing Event debt-view equivalence.
- Invalid scope rejection.
- Deferred child/parent constraint behavior.
- Transactional migration failure without partial schema changes or silent repair.

### Allocation and Financial Integrity

Verify:

- Standalone and Event expense creation.
- Equal/manual allocations.
- Exact whole-VND totals.
- Personal/Event/standalone reassociation boundaries.
- Existing same-scope no-op behavior.
- Historical split preservation.
- Paid and applied-offset mutation restrictions.
- No duplicate spending or wallet mutations.

### Payments and Offsets

Verify:

- Partial and complete settlement.
- Maximum three installments.
- Third installment clears the remainder.
- Fractional amount rejection, including 40000.9 returning 400 without side effects.
- Exact payment replay after migration.
- Route-version and obligation-version conflicts.
- Exact bilateral offset consent.
- Stale-plan invalidation.
- No wallet mutation from offsets.
- Notification failure rollback.

### Authorization and Lifecycle

Verify:

- Active OWNER/MEMBER boundaries.
- Outsider denial.
- Former-member historical access.
- Archived write restrictions.
- Outstanding-debt archive rejection.
- Net-zero but nonzero reciprocal obligations still block archive.
- Atomic Event/group archive.
- Pending proposal STALE transitions.
- Account closure restrictions.
- Public capability remains OFF.

### Concurrency

Use separate transactions and deterministic coordination.

Provide actual PostgreSQL lock-wait evidence where serialization is being asserted.

Verify the approved payment/offset, archive/expense, membership/closure and financial scope race cases.

Assert both wallets, relevant split/proposal rows, receipts, versions, debts and durable notifications after both requests finish.

Preserve the accepted GB-02 payment-versus-move schedules.

Do not claim exhaustive concurrency verification.

### Regression

Run focused GB-03 tests and affected existing:

- GroupBudget management suites.
- M1/M2 migration suites.
- Transaction-scope remediation suites.
- Event expense suites.
- Member payment suites.
- Debt offset suites.
- Relevant personal transaction and AI compatibility tests.

Preserve valid existing assertions.

Do not weaken tests to accept changed financial behavior.

Do not execute unrelated suites merely to inflate test counts.

Record exact commands and actual pass/fail/error/skip counts.

## 16. Scope Restrictions

- GB-03 and M3 only.
- No GB-03R execution.
- No removal of transactions.trip_id.
- No GroupBudget/Event attach-detach feature.
- No new monthly budget or forecast features.
- No GB-04 alert-engine implementation.
- No frontend changes.
- No unrelated SecurityConfig changes.
- No historical migration edits.
- No production database operations.
- No deployment.
- No public standalone finance activation.
- No unnecessary dependencies.
- No unrelated architecture or service refactoring.
- No automatic commit or push.

Retain the recorded raw SQL hard-delete Trip limitation for the GB-05 operational integrity review unless a concrete GB-03 schema conflict requires an approved bounded resolution.

Preserve all unrelated user work.

## 17. Deliverables

Update the relevant FE/BE and financial-action contracts.

Create:

`docs/group-budget/GB-03-IMPLEMENTATION-REPORT.md`

Include:

1. Actual starting HEAD and accepted baseline.
2. Changed files and implementation scope.
3. Actual M3 migration version.
4. Migration preflight and before/after financial comparisons.
5. Active/retired allocation provenance.
6. Canonical debt-view equivalence.
7. Historical payment replay evidence.
8. Offset consent and proposal preservation.
9. API and DTO compatibility.
10. Authorization, archive and account closure.
11. Locking inventory and deterministic concurrency evidence.
12. Financial atomicity and rollback assertions.
13. Actual commands, XML/log locations and test counts.
14. Final source manifest and tested-source equality.
15. Public capability state.
16. Remaining limitations and later-phase requirements.
17. PASS, PARTIAL or FAIL implementation recommendation.

Report concrete blockers rather than claiming unexecuted tests passed.

Stop at the independent GB-03 review gate.

Do not execute GB-03R, GB-04 or any later phase automatically.
