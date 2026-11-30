# GB-01.1 targeted remediation - 2026-11-30

**Recommendation: PASS for R1/R2/F1/F2 remediation, pending human/independent acceptance. No GB-02 execution or authorization implied.**

## Snapshot and changes

Branch feat/ai-interface; HEAD a1c0a3b7f1a4e3ea12c2941fc92975b5eac10a7c plus existing dirty candidate. Previous SecurityConfig changes preserved; SHA256 9D8D49ED46DCF33D92FB047C86E1FF30368F150F887478793ECFB297A7B0B177 unchanged. Existing GB-01 work not reset. Only remediation delta:

- GroupBudgetService.java: optional member lookup; 404 MEMBER_NOT_FOUND for absent/closed ID/email; email syntax validation. Existing Event routes unchanged.
- transaction/GroupFinanceDisabledException.java (new), TransactionEntity.java, common/exception/GlobalExceptionHandler.java: recognize phase restriction by exception type through Jackson cause chain, return 409/code; generic malformed JSON remains 400.
- GroupBudgetManagementPostgresTest.java: update disabled-scope HTTP expectation from 400 to approved 409; original assertions retained.
- GroupBudgetRemediationPostgresTest.java (new): six permanent PostgreSQL/security/remediation tests.
- GroupMetadataMigrationPostgresTest.java: populated financial snapshot, negative fixtures, CHECK constraints and archived FK uniqueness assertions.
- docs/FRONTEND-BACKEND-CONTRACT.md and this report.

No migration or historical Flyway file edited; V16/M1 remains the only GB-01 migration. No M2/M3, frontend, SecurityConfig, dependency, architecture or financial algorithm changes.

Source map saved in backend/target/gb011-source-hashes.json. SHA256 of sorted relative-path JSON map: 7a605d2d2abde294c1c0a17d3c5cb675eb815e617b3634378464104e5861e486. All candidate backend/src files compared bytewise by hash against final container /work/src: **zero mismatches**. Evidence source copy: backend/target/gb011-tested-src. This snapshot includes the last role/validation matrix additions, not the earlier 50-test candidate.

## Resolution matrix

| Item | Resolution / evidence | Recommendation |
|---|---|---|
| R1 concurrency | Four scenarios in closureWinsAgainstPendingMutationTransferAddAndRejoin; actual PostgreSQL Lock wait observed before closure commit; separate transactions/future joined with timeout | PASS |
| R1 management | Real bearer and persisted JDBC cookie session, denied role matrix, owner protection, validation/list/budget/archive checks | PASS for targeted missing cases |
| R2 migration | Positive V15 financial fixture exact snapshots; two rejected fixtures unchanged after Flyway failure; null/blank/oversize/tag CHECK rejection and archived Trip uniqueness | PASS |
| F1 | Missing/closed member 404 MEMBER_NOT_FOUND; blank/malformed/conflicting identifiers 400; row count unchanged | PASS |
| F2 | POST and PUT integer/null groupBudgetId 409 GROUP_FINANCE_NOT_ENABLED; transaction count/wallet rows unchanged; malformed JSON 400 | PASS |

## Permanent tests and actual assertions

GroupBudgetRemediationPostgresTest uses @AutoConfigureMockMvc with filters enabled and PostgreSQL. No SecurityConfig override or forged authenticated-user request attribute.

1. realFilterAndRoleBoundary: absent/invalid bearer 401, valid bearer owner read 200, outsider read and MEMBER patch 403, disabled transaction scope 409/code, closed-account bearer 401.
2. sequentialClosureAndArchive: active owner cannot close; non-owner closure sets membership left_at; closed successor rejected; repeated archive succeeds; archived group patch rejects; owner can close afterward.
3. missingMemberHasSafeContract: authenticated add by nonexistent email gives exact 404/code.
4. closureWinsAgainstPendingMutationTransferAddAndRejoin: loops actor mutation, successor transfer, fresh add and rejoin. Main transaction holds target user row FOR UPDATE. Competing transaction sets unique application_name then calls actual service. Observer polls pg_stat_activity wait_event_type=Lock with pg_stat_clear_snapshot (avoids cached activity snapshots). Only after observed lock wait does closure commit. Await future and assert exact SecurityException for closed actor/successor, or 404 MEMBER_NOT_FOUND for add/rejoin. Final DB: original owner unchanged, name Race unchanged, exactly one active OWNER and no active membership for closed target. Reuses existing group/service helpers; does not duplicate already accepted competing-transfer test.
5. fullFilterCookieAndErrorBoundaries: creates/saves real Spring Session JDBC record and supplies base64 SESSION cookie; GET 200. Blank/malformed email 400, closed email 404/code and membership count unchanged. POST/PUT explicit integer/null groupBudgetId 409/code, transaction count unchanged and exact wallet id/balance list unchanged. Malformed JSON 400. Positive/null overall budget; name 255 accepted/256 rejected; ALL and EVENT_LINKED filtering; basic owner/role restrictions.
6. managementRoleAndValidationMatrix: MEMBER and outsider budget/category/add/transfer/archive HTTP 403; owner leave/remove-owner 409; missing/null required metadata 400; positive category limit 200, zero 400; default standalone listing includes group; conflicting userId/email 400; archive then budget write 404 and group excluded from ALL.

Original nine management tests remain, including ownership DTO consistency, rollback, concurrent transfer and all tags. Existing financial/Event suites run unchanged except the approved disabled-scope expectation above. No assertions weakened to accept financial changes.

## Migration evidence

upgradePreservesIdentityAndBackfillsArchivedAndStandalone now creates a real V15 wallet (123456), Event expense (40000) with wallet/payer/group-via-Trip association and split (40000). It captures full row_to_json text for transactions, wallets and splits before V16 and asserts exact equality afterward, preserving IDs, amounts, associations, timestamps and versions. Existing Event name, standalone archived fallback, OTHER tags, group IDs and 100000 limit assertions retained. Raw SQL invalid null/blank/256-character name and unknown tag rejected. Archiving original Trip does not release its unique group FK: second Trip insertion rejects.

inconsistentOwnershipFailsWithoutPartialSchemaOrRepair creates unique V15 schemas for (a) missing OWNER membership and (b) active closed owner with OWNER membership. FlywayException required; complete group row unchanged; information_schema confirms no name/tag columns remain. This verifies preflight rejection and transactional schema boundary without auto-repair. No payment receipt fixture added: targeted M1 oracle covers populated wallet/expense/allocation; exhaustive receipt/proposal replay remains later-phase acceptance, not claimed here.

## Error contract

F1: {status:404,code:"MEMBER_NOT_FOUND",message:"MEMBER_NOT_FOUND"}; same response for closed/unavailable/nonexistent target. Blank/malformed email and conflicting identifiers retain 400. Legacy /events and /trips handlers untouched.
F2: {status:409,code:"GROUP_FINANCE_NOT_ENABLED",message:"Standalone group finance is not enabled"}. Narrow typed cause recognition; omitted scope takes unchanged personal/Event route, supported by unchanged Event financial regression tests. Generic invalid JSON remains {status:400,message:"Invalid request body or monetary amount"}.

## Commands and results

Docker 29.9.3, Maven 3.9.6 Java 17 cache image; isolated PostgreSQL 16.15 bb-gb01-postgres, DB gb01_final. Both test URL variables point there, no host ports/development data. AI/push simulated, workers disabled by suite properties.

```powershell
docker start bb-gb01-postgres
docker run --name bb-gb011-tests --network container:bb-gb01-postgres --mount 'type=bind,source=D:\HCMUT\K261\dath-cnpm\ass\Budget_n_Buddy\backend,target=/src,readonly' -w /work -e BB_TEST_DB_URL=jdbc:postgresql://localhost:5432/gb01_final -e BB_ACCEPTANCE_DB_URL=jdbc:postgresql://localhost:5432/gb01_final bb-gb01-maven-cache-v2 sh -c 'cp /src/pom.xml . && cp -r /src/src . && mvn -B -Dtest=GroupBudgetRemediationPostgresTest,GroupBudgetManagementPostgresTest,GroupMetadataMigrationPostgresTest,MemberPaymentPostgresTest,GroupExpensePostgresAcceptanceTest,AiAgentWorkflowTest test'
# Each rerun re-copies current source:
docker start -a bb-gb011-tests
```

Initial test compilation exposed inaccessible concrete JDBC session type; fixture changed to public Session/SessionRepository interface. First runnable candidate: 50 tests, 1 failed lock-observer assertion (pg_stat_activity snapshot cached); observer fixed with pg_stat_clear_snapshot, preserving requirement to see actual Lock wait. Failed reports retained in backend/target/gb011-first-reports. Next candidate: 50/50 pass. Final matrix candidate: **BUILD SUCCESS, 51 tests, 0 failures, 0 errors, 0 skips**. Counts: management 9; remediation 6; migration 2; payment 28; group expenses 2; AI workflow 4. Final XML backend/target/gb011-final-reports, accumulated container log backend/target/gb011-tests.log. Logs include earlier attempts; final run ended 2026-11-30 15:38:48 Asia/Saigon. PostgreSQL test container stopped afterward; evidence/data retained. git diff --check passes.

## Remaining boundaries

No production migration/restore or large-dataset measurement, browser automation, live AI provider testing, exhaustive receipt/offset replay, or GB-02 scope work. No claim every possible race schedule is covered: new deterministic concurrency evidence covers closure committing first in the four specified cases, plus existing competing transfer coverage. Standalone finance remains disabled. Standalone lock implementation readability/duplication remains nonblocking technical debt from review, not expanded into this task. Independent reviewer/human must accept the delta before GB-02.
