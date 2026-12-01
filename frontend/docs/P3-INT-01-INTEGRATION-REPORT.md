# P3-INT-01 — Final MVP live integration report

Date: 2026-12-01. Written for the Human Owner / reviewers of the Budget&Buddy frontend. Internal to FAVOLIST5 (not for external sharing).
Evidence: `docs/evidence/P3-INT-01/` (session log, screenshots, analyze and focused-test output, changed-file hashes).

## 0. Verdict (three separate lines)

| Question | Verdict |
|---|---|
| Live integration of the main MVP journeys (browser UI against the assigned runtime) | **PASS, scoped** — every journey in the assignment ran in the real Flutter Web app except those listed as NOT RUN in section 2. Six frontend defects were found and corrected; no essential backend blocker. |
| Frontend corrections made in this session | **Applied, uncommitted** (16 modified files + 1 new test + this evidence). Focused regression: 380 passed, 1 failed (the documented baseline failure), then a final 83 passed / the same 1 baseline failure after the last two dark-mode edits. `flutter analyze`: no issues. |
| Production / release readiness | **NOT CLAIMED.** Local HTTP, simulated AI and push, one headless Chromium, no TLS. |

## 1. Source identities and runtime configuration

| Item | Value |
|---|---|
| Frontend repo / branch | `D:/HCMUT/K261/dath-cnpm/ass/fe`, `refactor/duy/theme` |
| Frontend HEAD | `a2fa1c6ff1bf6572dbb53b6bfeef7dac86cefff2` (unchanged; **nothing committed**). The checkpoint plus the uncommitted corrections below were what ran. |
| Backend | `D:/HCMUT/K261/dath-cnpm/ass/Budget_n_Buddy`, `d4f2b2b8b17278c67c02e9d575343f2757f45409`. Read-only; no backend, database or Docker action by me. |
| Runtime | `http://127.0.0.1:62073/api`, project `bbit-p3-int-01`, run `p3-int-01`. Health `GET /api/health` = 200 before, during and after. AI simulated, push simulated, AI auto-write OFF (source default, handoff), standalone GroupBudget finance OFF. |
| App build | `flutter build web --no-web-resources-cdn --dart-define=API_BASE_URL=http://127.0.0.1:62073/api`, served by a local static server at **`http://127.0.0.1:5555`** (same origin for the whole session; localStorage and pending operations persisted). Built seven times as corrections were made; each correction was re-checked live on the build that contained it. |
| Browser | Headless Chrome 158 driven through puppeteer-core / DevTools protocol (Flutter accessibility tree for selectors, real mouse and keyboard events, screenshots). Viewports: 1262 × 804 desktop (430 dp shell), 390 × 844 mobile. |
| Accounts | Three disposable `@example.test` accounts (Alice id 3, Bao id 4, Chi id 5). Alice registered through the UI; Bao and Chi registered through the API (disclosed). No password, token or cookie is in this report or in the screenshots. |

**Environment note (not a defect).** First attempt used origin `localhost:5555`: `POST /auth/register` returned 403 because the page (`localhost`) and API (`127.0.0.1`) are different sites, so the CSRF/session cookies were not sent. Switching to `127.0.0.1:5555` (a consistent hostname, as the assignment allows) fixed it. No CSRF, session, origin or redirect protection was weakened.

## 2. Main journey results

PASS = executed in the real browser UI and checked against the server (direct API read). API reads were verification only.

| # | Journey | Result | Key evidence |
|---|---|---|---|
| A1 | Registration (UI), login, session survives page reload | PASS | Home shows the account; reload keeps session |
| A2 | Logout, account switch, no stale data | PASS | Alice → Bao: Bao saw 0 ₫, empty Activity/Wallets, only the shared Event. Bao → Alice and back repeated. |
| A3 | Wrong-password / expired-session paths | NOT RUN | |
| W1 | Wallet create with opening balance | PASS | 2.000.000 and 500.000, equal to `GET /wallets` |
| W2 | Metadata edit, balance untouched | PASS | Rename only; balance stayed 2.000.000 |
| W3 | Own-wallet transfer, authoritative balances | PASS | 300.000, 100.000 (and 50.000, 10.000 in recovery tests) |
| W4 | Lost-response transfer, same-key recovery | **PASS, twice** | Response dropped after the server applied it (DevTools `Fetch.failRequest` at response stage). UI showed the pending panel and stale balance; "Xác nhận lại" re-sent the stored key and body (key compared to the persisted operation: identical); server balance changed **once**. No second key was ever generated. |
| T1 | Manual expense create | PASS | `POST /transactions`; amount, date, wallet, category as entered; wallet debited once |
| T2 | Edit expense | PASS | `PUT /transactions/{id}` 120.000 → 150.000; wallet adjusted by the server |
| T3 | Delete expense + wallet refund | PASS | Confirmation dialog; wallet refunded (950.000 restored) |
| T4 | Personal monthly budget, category limits | PASS | `POST/PUT /budgets`; Profile/Finance show 3.000.000 and "Đã dùng"; per-category progress equals server totals |
| T5 | Home, Activity, Finance equal authoritative values | PASS | After reload Home = server totals; one stale view after an **out-of-band** API seeding was expected and cleared on reload |
| E1 | Event create; member add by email; (3 accounts) | PASS | `POST /trips`, `POST /trips/1/members` ×2 |
| E2 | Explicit participants, equal split | PASS | 300.000 / [3,4,5] → splits 100.000 ×3; debts Bao→Alice and Chi→Alice 100.000 |
| E3 | Manual split | PASS | 200.000 / [3,4] amounts 50.000 + 150.000; Chi not charged |
| E4 | Event spending summary, obligations | PASS | `totalSpent` 500.000; screen shows "Chờ nhận 350.000", Bao "Còn nợ 250.000", Chi "Còn nợ 100.000" — all from `/debts/mine` and `/summary`, nothing inferred |
| E5 | Event category-limit editor | PASS | `PUT /trips/1/budget/categories/1` 400.000 |
| P1 | Own debt list, payment preview, receiving wallet | PASS | Preview shows recipient and server-resolved receiving wallet |
| P2 | One actual debt payment; wallets, receipt, history, remaining | PASS | 50.000 partial (debt 150.000 → PARTIALLY_SETTLED, 100.000 remaining) then 100.000 |
| P3 | Lost-response payment: receipt lookup | PASS | "Kiểm tra biên nhận" → read-only `GET /wallet-transfers/by-request-key/…`; payment confirmed with no second POST |
| P4 | Lost-response payment: same-key replay | PASS | Pending operation persisted; replay carried the stored key and amount; server applied once (Bao 830.000 → 730.000; Alice +100.000; debt SETTLED, 2 payments) |
| P5 | Direct member transfer does not reduce a debt | PASS | 20.000 moved money; debt stayed 150.000 OPEN |
| B1 | Buddy expense proposal → reviewed form → confirm | PASS (simulated) | `inputSource: AI` saved after the user chose the category; no auto-write |
| B2 | Typed Event-budget proposal → explicit confirm | PASS (simulated) | Dialog showed name, dates, limit; **no request before "Tạo sự kiện"**; one Event created (trip 2, groupBudgetId 2) |
| B3 | Unsupported action stays non-executable | NOT RUN live | The simulated provider emits no SAVE_PLAN proposal; covered by offline tests only |
| N1 | Inbox refresh, persisted notifications | PASS | 3 payment + 2 category-overrun notifications from the server; tap marks read (`PATCH …/read`) |
| N2 | Real-target navigation | PASS | Category alert → Budgets screen on 12/2026 (values equal server). Payment notification → Debts and receipts (new, see C3). |
| U1 | UI smoke 390 × 844, 430 shell, desktop | PASS, scoped | See section 7 |
| U2 | Dark-mode surfaces | PASS after fixes (C6); some limits remain | |

Other NOT RUN: Event expense edit/delete, member removal, Event delete; 409 debt-version conflict and third-installment rule on the live server; real OCR, microphone, receipt image, real external AI, real device push; session expiry (15 min), TLS, secure cookies, `release` profile; Windows desktop, Android, iOS; soft-keyboard behaviour; 320 dp and large-text on the live app (covered by offline widget tests).

## 3. Evidence by kind (kept separate)

| Kind | What it covers |
|---|---|
| Actual browser UI | Every PASS row above (screenshots in `docs/evidence/P3-INT-01/screenshots/`, step log in `session-log.md`) |
| Direct API verification | Read-only checks after each step (`/wallets`, `/transactions`, `/debts/mine`, `/group-budgets/{id}/summary`, `/budgets`, `/trips`, `/notifications`); also one-time API **registration** of Bao and Chi and the **seeding of two personal expenses** (200.000, 80.000) so the budget screens had data. API probes of `/ai/buddy/chat` were used to learn which phrases make the simulated provider propose actions. |
| Offline tests | Previous: 660 native passed + 2 baseline failures, compiled Web 17/17, analyze clean (not rerun in full). This session: focused run of 18 test files that touch the changed code — 380 passed, 1 failed = the documented baseline `persistent_header_test` "Personal Finance" (fails identically at HEAD). `docs/evidence/P3-INT-01/focused-final.stdout-stderr.txt`. |
| Simulated-provider integration | B1, B2 and the notification messages. These are simulated responses, not a real model or real push. |
| NOT RUN | Listed at the end of section 2 |

## 4. Financial before / after observations

Starting state (Alice): Ví chính 2.000.000, Ví phụ 500.000. Bao: Ví Bao 1.000.000.

| Step | Observed result |
|---|---|
| Own-wallet transfers 300.000, 100.000, 50.000 (response lost, recovered), later 10.000 (response lost, recovered) | Ví chính / Ví phụ: 2.000.000 / 500.000 → 1.700.000 / 800.000 → 1.600.000 / 900.000 → 1.550.000 / 950.000; the 10.000 transfer later moved 1.440.000 / 950.000 → 1.430.000 / 960.000. Every transfer, including both recovered ones, was applied exactly once; the wallet total never changed. |
| Expense 120.000 → edited 150.000 → deleted | Ví phụ 950.000 → 830.000 → 800.000 → 950.000 (refund) |
| Seeded personal expenses 200.000 + 80.000 (wallet 1) | Ví chính −280.000 |
| Event expenses (no wallet attached) | Wallet balances unchanged by design; Event summary 500.000 |
| Bao payments: 100.000 (receipt lookup), 20.000 direct transfer, 50.000, 100.000 (replay) | Bao 1.000.000 → 900.000 → 880.000 → 830.000 → 730.000 → 720.000 (after a final 10.000 transfer used to test a UI fix); Alice wallet 1 received the same amounts |
| Final server state | Alice 1.540.000 + 960.000; Bao 720.000; debt Bao→Alice settled (SETTLED ×2); Chi→Alice 100.000 OPEN; Event outstanding 100.000 |
| Conservation check | Total wallets 3.220.000 = opening 3.500.000 − 280.000 spent from wallets. No money created or lost by transfers, payments, edits or recoveries. |

An HTTP success alone was never used as proof; each row was compared with a read-back.

## 5. Frontend corrections and focused regressions

Each was diagnosed from the live run, fixed minimally, re-run in the browser and given a focused test. No exact-money validation, account isolation, unknown-outcome handling or idempotency protection was weakened.

| ID | Defect found live | Cause | Correction | Regression |
|---|---|---|---|---|
| C1 | "Create Event" sheet said "Bản thử nghiệm (Prototype) — dữ liệu lưu trong bộ nhớ phiên làm việc" | Leftover unconditional banner; false against the real API | Removed (`add_trip_sheet.dart`) | Re-checked live; existing sheet tests pass |
| C2 | A new payment/transfer form showed the **previous flow's** "Thanh toán đã được ghi nhận <amount>" receipt (e.g. a 20.000 receipt on the page of an unpaid 150.000 debt) | `PaymentController.lastReceipt`/notice outlived the page | `forgetPreviousOutcome()` called from `PaymentPage.initState` | `payment_flow_test` new test; re-verified live in one session |
| C3 | Tapping a "Payment received" notification did nothing | Real notification carries only `paymentId`; no route existed | `NotificationItem.paymentId` + open the own Debts/receipts screen | `final_delivery_test` new test |
| C4 | Typing a free-text request in Buddy before finishing the guided flow just repeated the budget greeting; no proposal reachable | App sent `currentStep: ASK_BUDGET` for non-budget text; backend answers that step with the greeting; contract lists `FREE_CHAT` | Non-budget text is sent as `FREE_CHAT` for that request only; local step held; nothing is defaulted | Existing test expectation changed from `ASK_BUDGET` to `FREE_CHAT` (deliberate, noted) plus an `ASK_PLAN` assertion. My first edit froze the step; existing Buddy tests caught it and it was corrected before the live re-run. |
| C5 | Wallet dropdown option "Mặc định" looked like "default wallet" but saves with **no wallet and no balance change** (backend applies no default) | Misleading label | Relabelled "Không gắn ví (không trừ số dư)" | Text only; live check |
| C6 | Dark mode: unreadable text — Home section headings, Activity title and wordmark, transaction titles, Profile tile titles and "Chế độ hiển thị", Events "Khoản cần tất toán" heading, expense-form labels/date, and the new split selector (light names on a white card) | Hard-coded dark ink / light card on the dark canvas | Theme-aware colours at those points only (`primaryTextOn`, `darkSurface`) | `test/dark_mode_readability_test.dart` (wordmark); before/after screenshots |

Side effect to know about: running `dart format` on directories reformatted several already-modified files (notably `buddy_controller.dart`, `notification_item.dart`, `record_expense_page.dart`); behaviour is unchanged. Three files that were reformatted without any intended edit (`transaction_controller.dart`, `add_transaction_sheet.dart`, `ai_expense_sheet.dart`) were restored.

Changed files: `docs/evidence/P3-INT-01/changed-files.txt` (+ SHA-256 list). Working tree: 16 modified tracked files, 1 new test, new evidence folder, this report. Final-state `flutter analyze`: no issues (`analyze.stdout-stderr.txt`). Two untracked documents in `docs/` (`FRONTEND-INTEGRATION-RUNTIME.md`, `P3-INT-01-RUNTIME-HANDOFF.md`) were placed there by the backend side before this session and are not mine.

## 6. Backend findings (read-only; no backend change)

| # | Finding | Severity |
|---|---|---|
| BE1 | **Seeded category names are corrupted** ("?n u?ng", "Di chuy?n", "Gi?i tr?" …) in `GET /categories` and everywhere categories are shown. User-typed Vietnamese is stored correctly, so the loss is in the seed/encoding. Every category picker and list in the app shows these names. | Important for MVP usability (not a financial blocker) |
| BE2 | Event expenses paid by a user count **in full** toward that user's personal monthly budget, Home "Chi tiêu tháng" and category-overrun alerts (Alice's 500.000 Event outlay made two category budgets "exceeded", while her own share is 150.000). The frontend shows the server values faithfully. Needs an owner decision on the intended accounting. | Product / semantics question |
| BE3 | `POST /transactions` with no wallet applies no wallet change and no default-wallet fallback (see C5). | Minor, documented |
| BE4 | Notification text is English ("Payment received", "You received 50000 VND. Receipt #3"); the app UI is Vietnamese. Simulated push status is `FAILED`, as expected for the simulated sender. | Minor |
| BE5 | Simulated chat ignores "2 triệu" and proposes a 600.000 Event budget. | Simulated-provider quirk |
| BE6 | Known quirks from the handoff (`GET /transactions` without `userId` → 500; unknown endpoints → 500) did not block any journey. | Minor |

No essential blocker for the supported journeys was found.

## 7. Practical UI smoke (390 × 844, 430 dp shell, desktop)

Passed visually: Home, Activity, Wallets with the pending-transfer panel, expense create/edit forms, Event detail and split selector, Debts/payment/receipts (payer and receiver), Budgets and both category-limit dialogs, notification sheet, Buddy proposal/review/preview, Create-Event sheet. No overflow, clipped text or broken control was seen at 390 px. Dark mode re-checked after C6 on Home, Activity, Profile, Events, Event detail, expense form and split selector.

Remaining observations, **not fixed** (no redesign):

- On a desktop browser the Budgets, Debts and Payment pages open full-width instead of inside the 430 dp shell (Wallets does stay inside). Cosmetic on desktop only.
- Dark mode is still incomplete elsewhere: the favourite-feature tiles and the Home chart panel are light-grey blocks on the dark canvas. The design tokens themselves say the dark palette is "preserved until dedicated dark-mode specification".
- English leftovers from the framework: date-range picker ("Select range", "Save") and a "Back" tooltip.
- Home "Số dư khả dụng" shows the **remaining monthly budget** once a budget exists (it showed the wallet total before one existed); the label is ambiguous.
- The monthly-budget dialog opens pre-filled with 5.000.000 although no limit exists; it is only saved when the user confirms. The category-limit dialog reflows when a row is ticked.
- On edit the form sends an empty note as `""` rather than `null` (accepted by the server).

## 8. Simulated vs real limits

| Area | Verified | Not verified |
|---|---|---|
| AI | Simulated responses drive B1/B2; action proposals need explicit confirmation | Real model quality, real OCR, microphone, image upload |
| Push | In-app notifications persisted and listed | Device or browser push delivery (sender is simulated, status FAILED) |
| Transport | Local HTTP; cookie + CSRF flow on one hostname | TLS, Secure/cross-site cookies, release profile, session expiry |
| Browser | Headless Chromium 158 | Other browsers, real touch, soft keyboard, native Android/iOS/Windows |

## 9. Final integration verdict

The completed frontend works against the assigned backend for registration, account switching with no stale data, wallets, own-wallet transfers with same-key recovery, expenses (create, edit, delete with refund), personal budgets and category limits, Events with real member add, equal and manual splits, server-sourced obligations, debt payments with receipt lookup and same-key replay, simulated Buddy proposals with reviewed confirmation, and notification routing. Money was conserved in every observed step. Six frontend defects were found and corrected. The main residual risks are backend data/semantics (BE1, BE2), incomplete dark mode, and everything marked NOT RUN. **This is a scoped integration pass on a local runtime, not a release approval.**

## 10. Remaining steps before MVP release

1. Owner review and commit of the uncommitted corrections (C1–C6) after acceptance.
2. Backend: fix category seed encoding (BE1); decide Event-expense accounting for personal budgets (BE2); localise notification text if wanted.
3. Run the NOT RUN items: Event expense edit/delete, member removal, 409 conflict and third-installment cases, wrong-password path, session expiry, real AI/OCR/push on an authorised runtime, TLS/`release` profile, Android/iOS/Windows, soft keyboard, 320 dp live check.
4. Decide on the desktop shell for Budgets/Debts/Payment pages and on a dedicated dark-mode specification.
5. Performance (not started): the Budgets screen opened from a notification fired `GET /budgets` twice and `GET /transactions/summary` four times; Home and Activity reload several resources per visit. Measure before optimising.
6. Re-run the full native suite and the compiled-Web probe once on the accepted source (only focused tests were run here).
