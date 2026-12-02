# 01 — Product overview and MVP scope

Report-preparation reference (2026-12-02). Status vocabulary used across `docs/report-reference/01..19`: **Implemented & verified** (live or automated evidence exists), **Implemented, not live-verified**, **Simulated provider**, **Known limitation**, **Future Development**. Evidence is indexed in [17](17-integration-and-testing-evidence.md); the authoritative delivery record is [MVP_FINAL_DELIVERY_REPORT.md](../MVP_FINAL_DELIVERY_REPORT.md).

## 1. What Budget&Buddy is

A Vietnamese-language personal and shared finance app. A person records expenses (manually, by text, by receipt image, by voice), keeps wallets and monthly budgets, and shares costs in groups: standalone **groups** ("Nhóm chi tiêu") or **Events** ("Ngân sách sự kiện", e.g. a trip). Shared expenses are allocated among members, create debts, and are settled by recorded repayments. An AI "Buddy" answers questions and proposes actions that the user must confirm. Alerts warn when budgets are overrun.

| Layer | Technology | Where |
|---|---|---|
| Client | Flutter (Web today, Android/iOS source), Provider state | `frontend/` |
| API | Spring Boot 3.3.5, Java 17, Spring Security, JPA + `JdbcTemplate` | `backend/` |
| Data | PostgreSQL 16, Flyway migrations V1..V20 | `backend/src/main/resources/db/migration` |
| External (optional) | Gemini (AI), FCM (push), Cloudinary (avatar, see [14](14-cloudinary-avatar-storage.md)) | server-side only |

## 2. MVP scope

| Capability | Status |
|---|---|
| Registration, login (session cookie + CSRF, or Bearer), profile | Implemented & verified (live login/logout/account switch; see [10](10-authentication-authorization-csrf.md)) |
| Wallets, wallet-to-wallet transfers with idempotency keys | Implemented & verified (earlier live evidence; MVP regression) |
| Personal expenses, categories, monthly budget + category limits, forecast/threshold alerts | Implemented & verified (existing milestones) |
| Events with exactly one independent GroupBudget; membership, limits, allocations, debts, payments, offsets | Implemented & verified (GB-01..05S, P3-INT-01, MVP live journeys) |
| Standalone GroupBudget (no Event): list, create, members, lifetime/category limits, expenses, allocation, debts, archive | Implemented & verified (63/63 live API journeys, browser smoke); the capability flag defaults OFF in code and is ON in the isolated runtime |
| Member import from accessible groups into an Event (independent membership, no financial copy) | Implemented & verified at API level; Flutter UI covered by widget tests, **not driven in a browser** |
| Personal Finance statistics (`GET /api/finance/statistics`): gross recorded expenses, receivables/payables, counterparties, confirmed repayments | Implemented & verified live |
| AI Buddy chat / recommendations / receipt parsing / daily plans | Implemented; **simulated** mode verified, real Gemini **not** verified (see [13](13-ai-integration.md)) |
| Push notifications (FCM) | Simulated transport verified; **real FCM not verified** (see [12](12-notification-and-worker-architecture.md)) |

## 3. Approved decisions that shape the scope

- **D1-A:** Personal Budget utilization keeps *gross recorded expense* accounting. If A pays 500,000 for a group expense allocated A 100,000 / B 250,000 / C 150,000, A's spending is 500,000 and A is owed 400,000. Repayments are money movements: not income, not expense, and they never reduce recorded spending.
- **D2-A:** Wallet Movement History is deferred entirely ([19](19-future-development.md)).
- Each Event creates its own GroupBudget; a group has at most one Event; no attaching or detaching existing groups; no shared finance across Events; no synthetic Trips for standalone groups.

## 4. Roles

The Human Owner decides scope and accepts delivery; implementation-agent roles are recorded in [PROJECT_CONTEXT.md](../PROJECT_CONTEXT.md).

## 5. Known limitations (MVP level)

Release readiness (HTTPS deployment, real push/AI providers, native platforms) is not claimed; see [MVP_FINAL_DELIVERY_REPORT.md](../MVP_FINAL_DELIVERY_REPORT.md) section 12 and documents [16](16-mobile-platform-support.md) and [18](18-deployment-architecture-reference.md).
