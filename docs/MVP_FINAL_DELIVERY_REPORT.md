# MVP final delivery report

2026-12-02 (Asia/Saigon). Assignment MVP-FINAL-DELIVERY (unified full-stack). Base HEAD `92b9a444a627f24a7c93cddbe9931485ceae8c90`, branch `integration/monorepo`. **Nothing is committed, pushed or deployed.** Pre-existing dirty files (including the generated Windows Flutter files) were preserved. This report distinguishes **PASS / FAIL / NOT RUN / UNVERIFIED** and keeps historical evidence separate from fresh results.

**Recommendation:** the approved MVP scope is implemented and verified on an isolated runtime; ready for **Human Owner acceptance**. Not release-ready: see sections 12 and 14.

## 1. Final implemented scope

| Area | Delivered |
|---|---|
| Standalone GroupBudget | List, create (name, tag, optional lifetime limit; empty = tracking-only), detail + server summary, membership (add/remove/leave/transfer), lifetime budget, per-category limits, group expenses with equal/manual allocation, ledger, outstanding obligations, payments/receipts (existing flows), archive (blocked while debt remains), archived groups leave active lists with history retained |
| Event compatibility | Each Event still creates exactly one independent GroupBudget; no attach/detach, no shared scope, no synthetic Trips; `transactions.group_budget_id` is the canonical scope, `trip_id` the mirror |
| Member import | Event creation and management, and group Members tab: select members from one or several accessible groups, dedupe by real `userId`, per-member outcomes, honest partial success |
| Personal Finance | Gross recorded expenses, receivables, payables, confirmed repayments received/sent, people who owe the user / the user owes, month navigation |
| Backend corrections | V19 category name repair, Vietnamese payment/offset/archive notifications, simulated AI Vietnamese amount parsing, explicit standalone-capability runtime option |
| UI/performance | Desktop page width, dark-mode text, `vi` locale, no implied default budget, category editor layout, narrow-screen forms, de-duplicated reads, group expense label |

## 2. Approved decisions

- **D1-A (gross recorded expense accounting)** — A pays a 500,000 group expense split A 100,000 / B 250,000 / C 150,000: A's recorded expense and Personal Budget spending are the full 500,000; A has receivables 400,000 (B 250,000, C 150,000); B and C have payables. Repayments reduce only matching obligations, are neither income nor expense and do not reduce gross spending. Verified live (section 10). No allocated-share accounting was built.
- **D2-A (Wallet Movement History deferred)** — recorded under Future Development only. No `wallet_movements` table, recorder, cash-history migration, wallet-service instrumentation, balance reconstruction, client ledger, cash-flow numbers or UI placeholder exists. Recorded expenses are labelled as not real wallet cash flow.

## 3. Backend changes and migrations

| Change | Detail |
|---|---|
| `GET /api/finance/statistics?year&month` | New `finance/FinanceStatistics{Dto,Service,Controller}`; one REPEATABLE_READ read-only transaction; reuses the existing personal-summary expense query so numbers match budget utilization; obligations from `group_debt_balances`; repayments from **all** `DEBT_PAYMENT` receipts (not the 100-row recent list) mapped to the Asia/Ho_Chi_Minh month |
| Flyway **V19** `repair_system_category_names` | The ten system category names stored as `?` placeholders (V8) are repaired by exact match on `user_id IS NULL` rows; IDs/FKs preserved; user categories untouched; if the correct name already exists the row is left and reported (NOTICE). V1/V8 not modified. Live runtime applied V1..V19. |
| Notifications | Payment, offset and archive/stale-offset messages are Vietnamese; type, target IDs, dedupe keys, amounts unchanged. Notifications created earlier keep English text. |
| Simulated AI | `2 triệu`, `2tr`, `200k`, `1,5 triệu`, `200.000đ`, `350 nghìn` parsed; fractional/negative/overflow → 0; no auto-write |
| Runtime option | `BBIT_STANDALONE_FINANCE=true bash scripts/compose-smoke/runtime.sh up <id>` forwards `BUDGETBUDDY_GROUPS_STANDALONE_FINANCIAL_ENABLED`; recorded in `runtime.txt`/`status`; default OFF; documented in `.env.example`/`application.properties`. `smoke.py` and the Flyway test expect 19 migrations. |
| Not changed | Member import needed no backend change (existing member list/add APIs sufficient); no new group/import endpoint; code default of the capability remains `false` |

## 4. Frontend changes

New: group entity/repo/controllers (`GroupBudgetController`, `GroupWorkspaceController`, `MemberImportController`), `groups_page`, `group_detail_page` (reuses the Event workspace as a `part` of `trip_detail_page.dart`), member-import widgets, finance statistics entity/repo/controller/section, shared page-width helper. Changed: `Transaction.groupBudgetId` and `isGroupScoped` classification; expense drafts/forms/review pages carry the group; standalone writes send `groupBudgetId` and **never** a trip key (Event writes send `tripId`); debts filtered by `groupBudgetId`; group notifications route by group ID; `app.dart` providers/clear-on-account-switch; routes/constants; Home "Nhóm chi tiêu" opens the group list; Personal Finance, Home, Budgets and shell polish; `vi` locale via `flutter_localizations` (SDK package; `pubspec.yaml`/`pubspec.lock` changed). Shared files were edited with small targeted edits by three coordinated workers; the integrated tree analyzes and builds cleanly. Fixes made during integration: a standalone-group expense was labelled "Chi tiêu sự kiện" (now "Chi tiêu nhóm" when there is no Event), and identical concurrent `/budgets/month` reads now share one in-flight request (cleared on any budget write).

## 5. Final API contract (summary; canonical text in [FE/BE contract](FRONTEND-BACKEND-CONTRACT.md))

`GET /api/finance/statistics?year=YYYY&month=M` (both optional together; one alone or out of range → 400):

```
{"period":{"year":2026,"month":12,"startDate":"2026-12-01","endDateExclusive":"2027-01-01","timezone":"Asia/Ho_Chi_Minh"},
 "currency":"VND","asOf":"<offset ISO-8601>",
 "recordedExpenses":{"gross":long,"transactionCount":int},
 "outstanding":{"receivables":long,"payables":long,"receivableCount":int,"payableCount":int,
   "counterparties":[{"userId":int,"name":string|null,"receivable":long,"payable":long,"debtCount":int}]},
 "debtRepayments":{"received":long,"sent":long,"receivedCount":int,"sentCount":int}}
```

The Flutter model decodes exactly these fields and rejects non-integer/lossy/negative amounts, non-VND currency, `asOf` without offset, inconsistent counterparty totals and a response for the wrong month. Existing group endpoints are reused unchanged. Receipts carry no group/Event ID; the group is resolved through the debt.

## 6. Standalone GroupBudget capabilities and limits

Owner-only: rename/tag, budget and category limits, add/remove members, transfer, archive (server enforced; ordinary member gets 403). Capability OFF returns 409 `GROUP_FINANCE_NOT_ENABLED` and the UI says "Chưa bật tài chính nhóm độc lập". Event-linked groups opened through the group page hide archive (archive via the Event). No archive browser; group debts/receipts are reached through the own-debt screens. Group list shows no per-group summary (avoids N+1 requests). The legacy `AddTransactionSheet` remains Event-only.

## 7. Member import behavior

Reads `GET /group-budgets?kind=ALL`, then members of selected groups only; dedupes by `userId`; excludes the actor, existing members and the target; adds one user per request after the Event exists; outcomes added / already member (409) / rejected / unknown; retry re-reads the target first and re-sends only users still absent. Imported users are plain `MEMBER`s with no roles/expenses/limits/debts copied; later source changes do not synchronize; the Event is never deleted or recreated; no atomicity is claimed. Live-verified at API level (11a–12b).

## 8. Personal Finance and debt statistics

Shown: gross recorded expenses (labelled not wallet cash flow), receivables and payables (current snapshot, not netted), confirmed repayments received/sent (labelled not income/expense), "Người nợ bạn" / "Bạn nợ" with remaining amounts per person (settled rows disappear; another remaining debt to the same person keeps showing), link to the existing debts screen; statistics refresh after confirmed payments and expense changes; failures show an error panel, never zeros.

## 9. Final UI and performance results

Approved designs, Login, typography and navigation preserved. Request counts (exact; real `Api*` repositories on a recording client, HEAD measured in a clean worktree):

| Journey | HEAD | Final tree |
|---|---|---|
| Budgets from notification: `/budgets` / `/budgets/month` / `/summary` | 2 / 2 / 4 | 1 / 1 / 1 |
| Budgets opened directly (cold): `/summary` | 2 | 1 |
| Budgets opened within 5 s of Home | not measured | 0 requests |
| Personal Finance: `/summary` / `/budgets/month` | 2 / 2 | 1 / 1 (+1 `/finance/statistics`) |
| Browser app boot (same tree before/after the final shared-read fix): `/budgets/month` | 3 | 1 |

Server read time (30 repeats after 3 warm-ups, loopback, seeded data; **network completion only**): `/finance/statistics` p50 8.3 ms / p95 17.5 ms / max 112 ms; group summary p50 6.9 / p95 7.8; group ledger p50 6.6 / p95 7.9; `/debts/mine` p50 5.0 / p95 6.0; `/group-budgets?kind=ALL` p50 6.6 / p95 8.1. **UI feedback/frame latency, navigation and period-change p95 and profile traces were not measured: UNVERIFIED; no latency PASS is claimed.** Measured but not fixed: a cold boot still issues duplicate notifications, trips and wallets reads (observed in the browser network log); Home hero row (24 px) and Login overflow at 320 dp × 1.5× text (outside the supported range). Layout verified at 360 dp × 1.5× text by widget tests for the new statistics section; browser smoke was at the default desktop-window viewport only.

## 10. Live integration evidence

Runtime (owned, isolated): run id `mvp-final-01`, project `bbit-mvp-final-01`, profile `postgres`, standalone finance **ON**, AI/push simulated, loopback `http://127.0.0.1:53603/api`, image `sha256:89f09ee7…9bc2`, backend healthy, `flyway_schema_history` = 19 migrations (max V19), dedicated PostgreSQL/volume/network. Built from the uncommitted working tree on base `92b9a44`. The CORS record shows the Compose default origin; loopback origins were accepted in this profile (observed from the browser). Data is disposable.

**API journeys — 63/63 PASS** (`docs/evidence/MVP-FINAL/live_journeys.py`, real HTTP, disposable users, DB read-backs inside the project's own container). Covered: Event compatibility with distinct groups (1a–1c); standalone create with no Trip, membership, duplicate 409, member/outsider denials (2a–2g); the D1-A example with manual allocation and exact wallet debit 980,000→480,000, group summary 500,000/1,500,000/debt 400,000, statistics receivables/payables/counterparties (3a–4d); equal split, category limit, zero-limit 400, tracking-only null, ledger (5a–5f); payable list with nullable `eventId` (6a–6b); partial payment, same-key replay, one receipt and one wallet mutation, recovery by request key, stale version 409 (7a–7e); repayments received/sent, gross unchanged, B's repayment not an expense, receivable reduced, personal summary basis unchanged (8a–8e); final settlement, settled debt leaves the outstanding list but stays in history, outsider denied receipts (9a–9e); archive blocked with `GROUP_HAS_OUTSTANDING_DEBT`, archive after settlement, active-list removal, new write rejected `GROUP_ARCHIVED`, history retained, gross unchanged (10a–10h); two-source import, dedupe, plain members, no data copied, independence after source removal, duplicate 409, member cannot add (11a–12b); statistics actor isolation and 400 (13). Also verified: system category names contain no `?` placeholders.

**Browser smoke (compiled release web, real Chrome, real login as two disposable accounts) — PASS:** login; Home wallet 600,000 and month spending 500,000 (gross); group list shows both groups with lifetime / tracking-only labels; group detail shows limit 2,000,000, spent 500,000, remaining 1,500,000, group debt 300,000 after a 100,000 repayment; Personal Finance for the creditor lists B and C at 150,000 each, "Bạn nợ" empty; logout leaves an empty login form; the debtor's page then shows wallet 900,000, recorded expense 0, payable 150,000, repayments sent 100,000, no creditor data; no console errors; all API requests went to the runtime loopback. **Not exercised by UI clicks (NOT RUN in browser):** group creation form, member-import selection, expense form, payment confirmation, archive and lost-response recovery — these are covered by API journeys and Flutter tests only. The group-expense label fix and the shared-read fix were built into the final web bundle; the label was not re-screenshotted.

## 11. Backend and frontend test results (fresh, this session)

| Suite | Result |
|---|---|
| Frontend `flutter analyze` | **PASS** — no issues |
| Frontend `flutter test` (full) | **756 PASS, 4 skipped, 1 FAIL** — `persistent_header_test` "measured header proportions 1280x800" (Profile header 50.33% vs a 50% limit); the same test fails at clean HEAD (baseline, left alone). `unit_test` "GetDashboardSummary … demo user" now passes. New tests: group API/model/workspace UI (50), statistics (21), phase 4 UI (16), request counts (4). |
| Backend consolidated set (`finance`, `category`, `payment`, `ai`, `event`, `alert`, `transaction`, `wallet`, `config`, `StrictLongInputTest`, `BackendFeatureControllersTest`, `PaymentFoundationMigrationPostgresTest`) on a disposable PostgreSQL 16 | **170 of 171 PASS.** `GroupExpensePostgresAcceptanceTest` (2) passed on rerun after pointing its separate DB variable at the disposable DB; the one error is `PaymentFoundationMigrationPostgresTest.upgradeRetains…` (V16 "Group ownership preflight failed"), which **fails identically on a pristine export of HEAD** — pre-existing, not fixed. New backend tests: statistics 8, category repair 2, Vietnamese notification 2, AI parsing 5 (all PASS). |
| Legacy classes `TripAndGroupBudgetPersistence…`, `TripAndGroupBudgetService…`, `BudgetAndTransactionPersistence…`, `CategoryControllerTest` | **FAIL identically on pristine HEAD and on the current tree** (pre-existing; stale against the GB-01 schema / wiring); not weakened, not fixed |
| `FlywayMigrationIntegrationTest` | Backend worker ran it on a disposable DB: 3 PASS (V1..V19 chain); **not re-run by me**; the live runtime also migrated V1..V19 |
| Compiled-Web financial boundary scripts (node/puppeteer) | **NOT RUN** (tooling not set up here); the real-browser smoke above is the only compiled-Web evidence |
| Remaining legacy classes bound to `localhost:5432`, `scripts/compose-smoke/testing/test-runner.sh` failure-injection suite, release/TLS checks | **NOT RUN** |

Note: a first consolidated backend run was invalid (JVM zone `Asia/Saigon` rejected by the PostgreSQL 16 container, 105 start-up errors); it was rerun with `-Duser.timezone=Asia/Ho_Chi_Minh` and that rerun is the reported result. All disposable test containers were removed.

## 12. Remaining limitations and blockers

1. Release readiness is **not** claimed: no HTTPS/TLS deployment, Secure-cookie/proxy verification, real FCM/AI providers, non-demo credentials/backups, or native (Android/iOS/Windows) runs. A release configuration checklist is in the FE/BE contract addendum.
2. Standalone finance is OFF by default in code; public activation needs the Owner's acceptance and an explicit configuration change.
3. UI feedback latency/frame performance UNVERIFIED; duplicate cold-boot reads (notifications, trips, wallets) remain.
4. UI-driven member import, payment and archive flows and lost-response recovery in the browser were not exercised; wrong-password and natural session-expiry journeys NOT RUN.
5. One frontend and five backend test failures are pre-existing (sections 11); GB-05B restored-data and GB-05C scale work remain outside acceptance.
6. Pre-V19 notifications keep English text; the account-closure notification text change in `AuthService` has no dedicated test.
7. Group/Event-linked group archive and the legacy `AddTransactionSheet` limits in section 6; receipts have no group ID; member import is not atomic by design.
8. Runtime `bbit-mvp-final-01` is left running for inspection (teardown: `bash scripts/compose-smoke/runtime.sh down mvp-final-01`); its disposable data disappears on teardown. The Owner's `budgetbuddy-*` containers were never modified.

## 13. Future Development (not MVP)

**Wallet Movement History** (movement table/recorder, historical cash inflow/outflow, backfill, balance reconstruction, client ledger) — approved as entirely deferred (D2-A) and not investigated; shared GroupFund/group wallets/contributions/fund transfers; attach/detach of existing groups to Events; advanced forecasting and monthly standalone budgets; allocated-share Personal Budget accounting; previously deferred optional features (see [plan section 7](MVP_FINAL_EXTENSION_PLAN.md)).

## 14. Release readiness recommendation

Accept the MVP scope for owner review. Before any release: enable the capability only by explicit configuration, deploy under HTTPS with the `postgres,release` effective profile and Secure cookies, decide AI/push provider modes, and run the NOT RUN items above that matter to the target (browser flows for import/payment/archive, session-expiry, native platform if shipped). Stop here for final Human Owner acceptance; nothing was committed, pushed or deployed.
