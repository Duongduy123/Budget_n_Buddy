# Accepted GB-01 checkpoint - 2026-11-30

GB-01 accepted per user GB-02 authorization and GB-01R.1 PASS. HEAD a1c0a3b7f1a4e3ea12c2941fc92975b5eac10a7c. No staging/commit performed. Exact pre-GB02 versions preserved in ignored backend/target/gb01-accepted-checkpoint.zip and hashes JSON. SecurityConfig intentionally excluded (unchanged external hash 9D8D49ED46DCF33D92FB047C86E1FF30368F150F887478793ECFB297A7B0B177).

Recommended GB-01 commit message: `feat(groups): add metadata and standalone management with acceptance coverage`

Exact recommended staging list (GB-01 versions only):

- `backend/src/main/java/com/budgetbuddy/common/exception/GlobalExceptionHandler.java`
- `backend/src/main/java/com/budgetbuddy/event/GroupBudgetController.java`
- `backend/src/main/java/com/budgetbuddy/event/GroupBudgetEntity.java`
- `backend/src/main/java/com/budgetbuddy/event/GroupBudgetExceptionHandler.java`
- `backend/src/main/java/com/budgetbuddy/event/GroupBudgetService.java`
- `backend/src/main/java/com/budgetbuddy/event/GroupBudgetTag.java`
- `backend/src/main/java/com/budgetbuddy/event/GroupFinancialCapability.java`
- `backend/src/main/java/com/budgetbuddy/event/TripService.java`
- `backend/src/main/java/com/budgetbuddy/event/dto/TripMemberDto.java`
- `backend/src/main/java/com/budgetbuddy/payment/FinancialMutationGuard.java`
- `backend/src/main/java/com/budgetbuddy/transaction/GroupFinanceDisabledException.java`
- `backend/src/main/java/com/budgetbuddy/transaction/TransactionEntity.java`
- `backend/src/main/resources/db/migration/V16__group_budget_metadata.sql`
- `backend/src/test/java/com/budgetbuddy/event/GroupBudgetManagementPostgresTest.java`
- `backend/src/test/java/com/budgetbuddy/event/GroupBudgetRemediationPostgresTest.java`
- `backend/src/test/java/com/budgetbuddy/event/GroupMetadataMigrationPostgresTest.java`
- `docs/FRONTEND-BACKEND-CONTRACT.md`
- `docs/group-budget/GB-01-IMPLEMENTATION-REPORT.md`
- `docs/group-budget/GB-01-REMEDIATION-REPORT.md`
- `docs/group-budget/GB-01-REVIEW-REPORT.md`
- `docs/group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md`
- `docs/group-budget/GROUP_BUDGET_IMPLEMENTATION_PLAN.md`
- `docs/group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md`

After GB-02 edits, overlapping worktree files contain both phases: do not stage their current versions as a GB-01-only checkpoint. Restore/extract the archived GB-01 versions into a separately reviewed index/worktree only when committing is authorized; do not discard current changes. Exclude target artifacts, env/secrets, SecurityConfig, and any later GB-02 file. No git add -A/reset/push used.
