# P3-FINAL-06B — Task B Report (Golden Journey Workspace)

**Date:** 2026-11-30 · **Branch:** `refactor/duy/theme` @ `15fd786` + uncommitted changes (nothing committed or pushed).
**Evidence:** `docs/screenshots/p3-final-06b/` (mock-data release web build, exact-size iframes; 390×844 shown at CSS scale 0.85).

## Verdict: **PARTIAL PASS**

Visual composition, tabs, leader badge, budget states, delete confirmation and add-expense flow are implemented and verified (analyze clean, 215/215 tests, browser at four sizes). It is **PARTIAL, not PASS**, because the live-backend path (real `/events/{id}/transactions` and `/members/summary`) was verified only against the published OpenAPI contract and fake repos, never against a running authenticated backend; and the task brief was cut off at section 7 (see below).

## Brief truncation
The pasted brief ends mid-sentence in section 7 ("Existing …"). I implemented sections 1–6 and the earlier Task B brief. If section 7 or later contained further requirements (e.g. more existing actions to preserve), they were not applied. Please re-send the rest.

## What was built

| Area | Result |
|---|---|
| Header & hero | Shared `BrandWordmark` + back + "⋯" management button; "CHI TIẾT SỰ KIỆN" eyebrow; cover hero with the approved 90° overlay (shared `EventCoverBackdrop`, same image rule as the list), name, dates, duration, member pill. |
| Budget summary | `LuminousSignatureCard(recipe: event)`: total, status pill, ring, bar, Đã chi / Còn lại. |
| Tabs | Tổng quan / Thành viên / Chi tiêu, pinned bar, `ValueNotifier` tab state (the hero and summary widgets are not rebuilt on tab change; verified by test). |
| Bottom action | Fixed "Thêm chi tiêu" (reuses `AddTransactionSheet(tripId)`), content has bottom clearance. **No global dock** on the detail page; the Event list keeps its dock. |
| Management menu | "Chỉnh sửa ngân sách" (leader only) and "Xóa sự kiện" (red, with confirmation dialog). Cancel keeps the event (browser + test). |
| Desktop | Stays inside the 430 dp shell at 1280×800 (verified). |

## Files changed

| File | Change |
|---|---|
| `lib/features/trips/presentation/pages/trip_detail_page.dart` | Rewritten (workspace UI). Existing member add/remove and delete logic preserved. |
| `lib/features/trips/presentation/controllers/event_workspace_controller.dart` (new) | Loads event ledger + member summaries; loading/ready/error; stale-response guard. |
| `lib/features/trips/presentation/widgets/event_cover.dart` (new) | Shared cover image rule + backdrop; `trips_page.dart` now delegates to it (list behaviour unchanged). |
| `lib/domain/entities/trip.dart` | New `EventMemberSummary` (documents the financial semantics). |
| `lib/domain/entities/transaction.dart` | `Transaction.fromJson` for the event DTO. |
| `lib/domain/repos/trip_repo.dart`, `data/repos/api_trip_repo.dart`, `data/repos/mock_trip_repo.dart` | Two read-only methods: `getEventTransactions`, `getMemberSummaries` (API calls existing endpoints; mock returns `null`). |
| `test/event_workspace_test.dart` (new, 13 tests), `test/trip_api_test.dart` (fake repo updated) | |
| `lib/features/trips/presentation/pages/trips_page.dart` | Only the cover-helper delegation. |

No schema, API contract, routing, GroupBudget or Home "Nhóm chi tiêu" change. No new dependency, no `BackdropFilter`, no idle animation. `dart format` was applied to modified files only. (A first broad format run touched 17 unrelated files; I restored them with `git checkout` and re-applied only the intended edits, then verified `git diff --stat`.)

## Backend integration (verified against the published OpenAPI at `/v3/api-docs`, read-only, no auth data)

| Endpoint | Used | How |
|---|---|---|
| `GET /events/{id}/transactions` | Yes | Event-wide expense list (all members' items, not the user's personal list). |
| `GET /events/{id}/members/summary` | Yes | `totalPaid` for "Đã chi", `outstandingPayable/Receivable` for debt hints, `active=false` for historical members. |
| `GET /events/{id}` , `/budget`, `/members` | Already consumed by the existing repo | unchanged |
| `GET /events/{id}/debts`, `/transactions/{txId}/splits` | **No** | Not needed for the approved design; no speculative settlement logic added. |

Semantics: `netBalance` and `fairShare` are never shown as debt (a test asserts a `-2.000.000` net balance does not appear). Only `outstandingPayable` ("Còn nợ") and `outstandingReceivable` ("Chờ nhận") are shown. Historical members appear under "Đã rời nhóm", separate from active ones.

## Requirement checks

| Requirement | Status |
|---|---|
| "Trưởng nhóm" from OWNER role, not position / `createdBy` | **Verified** (test puts OWNER second with `isOwner` false; badge lands on that row). Champagne badge for leader, sage for members. |
| Budget: total / spent / remaining / % / per-person | Verified. Tracking-only (null or 0 limit) shows "Tổng đã chi", "Chỉ theo dõi", "Không giới hạn" and **no** remaining amount or %. Over budget shows "Vượt ngân sách", red bar, "Vượt hạn mức" with the overspend. |
| Per-person estimate | Shown only with a limit and ≥1 member; labelled "Dự kiến/người", with a note that it is not a debt. |
| Loading / empty / error | Implemented and tested (ledger failure shows an error with "Thử lại", not personal data). |
| Long names / huge values | Test at 360×640 and 1280×800: no overflow (names ellipsize, amounts scale down). |
| Add expense reuses existing flow with event association | Verified in browser (event-linked sheet, new expense appears, budget and ring update). |
| Existing add/remove member | Preserved (remove hidden for the leader, confirmation kept). Not clicked in browser. |
| Mock Prototype banner | **Replaced by a truthful, small "Dữ liệu demo" chip + notes**, shown only when the data source gives no event-wide ledger (mock/session mode). It is not shown when the real ledger loads. |

## Visual comparison with the approved reference
Compared with the three reference PNGs and the interactive HTML structure: header, eyebrow, cover (blend, title, dates, member pill), budget card (headline, pill, ring, track, two metrics), tab pill bar, mini cards, section heads, rows, role badges, fixed green action all match in layout and tone at 390×844. Differences that are intentional or data-driven: cover photo and event data (real/mock content), "Đà Lạt tháng 12" is a rotation image, and the reference's "CHUYẾN ĐI" label is "SỰ KIỆN" (events are not necessarily trips). Fonts are the production stack, not the HTML's Inter. No pixel diff was run.

## Validation

| Check | Result |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test` | **215/215 passed** (202 prior + 13 new) |
| Browser, console | No errors or exceptions |
| Sizes | 360×800, 390×844, 430×932, 1280×800 confirmed from the iframe's own size; content centred in a 430 dp shell on desktop |
| Dark mode | Spot-checked at 390: readable; light recipe surfaces stay light by existing design |

## Data limitations and findings (reported, not fixed)
1. **Mock mode has no event-wide data.** `MockTripRepo` returns `null` for the two new calls, so the page falls back to the session-local transaction list (the signed-in user's) and discloses "Dữ liệu demo". Members' "Đã chi" in that mode is computed from those local expenses.
2. **Authoritative debt needs the backend.** Outstanding payable/receivable and historical members appear only when the real `members/summary` responds. I could not exercise this against an authenticated backend.
3. **Event ledger is not paginated** by the endpoint as far as the OpenAPI shows; the UI shows 40 rows and a "Xem thêm" button locally.
4. **No UI exists for editing event name/dates** (none existed before either); I did not add one.
5. **Budget edit permission:** I show "Chỉnh sửa ngân sách" only to the OWNER. The previous detail page had no budget-edit control, so this gate is a new UI decision, not copied permission logic; the backend remains the authority. Remove the gate if you want it for all members.
6. The Event **list** page still computes settlement from the user's personal transactions (`trips_page.dart`), which is the same data-source concern. Not changed (out of scope).
7. The earlier 71 px overflow at `trip_detail_page.dart:183` no longer exists (that code was replaced); the new page was tested at 320–360 widths.

## Unverified
Live backend end-to-end (ledger, summaries, historical members); member add/remove click-through in the browser; budget edit dialog in the browser; keyboard focus order and screen-reader output beyond semantic labels; text scale beyond default; contrast measurement; pixel-level parity with the reference.

## Next
Task A and B are complete pending your review. A cold-start/performance pass remains the scope of P3-FINAL-07, which I have **not** started. Stopped at the human approval gate.
