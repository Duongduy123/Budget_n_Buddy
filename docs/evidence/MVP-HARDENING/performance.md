# Phase 2 — skeleton loading and performance (FE-B)

2026-12-02. Worktree `BudgetBuddy_Product`, branch `feat/product-hardening`, base `370c6f5` (MVP checkpoint) plus the hardening work in progress of all workers. **Measured on the integrated application**, not on an intermediate build. Nothing committed.

## Method and build identity

| Item | Value |
|---|---|
| Baseline bundle | `main.dart.js` sha256 prefix `bd500318a5f76a5c`, 4,406,740 bytes. A pristine `git archive 370c6f5` export rebuilt with the same flags produced the **identical hash**, so the baseline is exactly checkpoint `370c6f5` |
| After bundle | sha256 prefix `2660afb19c731ad0` = Product tree at checkpoint + all hardening WIP present at measurement time (this phase's edits, FE-A avatar/notification/ApiClient work, FE-C mobile config). An earlier intermediate "after" build (`5466569124df404e`, before the budget burst window) is reported separately where used |
| Backend | owner's isolated runtime `bbit-mvp-final-01` (`http://127.0.0.1:53603/api`), standalone finance ON, read-only use plus 3 disposable seeded users (no runtime change) |
| Browser | Chrome (Claude in Chrome), release web build (`--dart-define=API_BASE_URL=…`), same disposable account on both origins (`:8794` baseline, `:8795` after), viewport 1536×735 |
| Data | one account: 2 wallets, 14 personal expenses, a monthly budget with one category limit, one standalone group with a debt, one Event with a member, one payment notification |
| Counting | `performance.getEntriesByType('resource')` filtered to the API origin = **requests the app actually sent** (CORS preflights are not counted). Cold boot = full page reload with the session persisted; navigation = same-document route change or dock tap; counters cleared before each step |
| Measured separately | request counts (exact), network completion span (first request start → last response end), UI feedback / animation / frame metrics (**not measured**, see below) |

## Request counts (exact, reproducible)

| Journey | Baseline (370c6f5) | After | Change |
|---|---|---|---|
| Cold boot of Home, total requests | **19** (5 samples) | **14** (final build, 4 samples; 14–15 on the intermediate build) | −5 |
| … `/trips` / `/notifications` / `/wallets` / `/transactions` / `/notifications/unread-count` | 2 / 2 / 2 / 2 / 2 | 1 / 1 / 1 / 1 / 1 | each duplicate removed |
| … `/budgets/month` | 1 | 1 | 0 (2 with the intermediate build; fixed by the burst window) |
| Open Activity tab (≈10 s after boot) | **8** (`/transactions` ×2, `/transactions` month, `/budgets`, `/budgets/month`, `/transactions/summary`, `/transactions/analytics`, `/wallets`) | **1** (`/transactions`) | −7 |
| Return to Home tab | 0 | 0 | — |
| Open Profile tab | 0 | 0 | — |
| Open Wallet screen | 1 (`/wallets`) | 1 | — |
| Open Events | 3 | 3 | — |
| Open group list | 0 | 0 | — |
| Open group detail | 4 (parallel, 48 ms span) | 4 | — |
| Open Personal Finance | 6 | 6 (`/budgets/month` ×1) | — |

Why: (1) `HomeShell` built Activity, Profile and Buddy at start in an `IndexedStack`, so Activity re-requested the transactions Home had just loaded; tabs are now built on first selection and then kept alive. (2) The controllers' non-forced `load` did not join an identical read already in flight (notifications, trips) and `loadWallets` always refetched; non-forced/`coalesce` callers now join the in-flight read, while `force`/default reads stay authoritative. (3) The dashboard summary and the 6-month trend, the month transactions and the month budget, and the notification list and unread count were sent one after another although independent; they are now concurrent. (4) `/budgets/month` is shared for a 500 ms burst (`ApiBudgetRepo.burstWindow`, cleared before and after every budget write, never shared after a failure).

## Network completion span (noisy: do not read as a latency claim)

Cold boot, first API request start → last API response end, same machine **while other workers were building and testing** (load varied between samples):

| Build | Samples (ms) | Median |
|---|---|---|
| Baseline | 2150, 2198, 1667, 1751, 1683 | 1751 |
| After (all builds) | 774, 885, 2282, 2159, 1393, 1581 | 1487 |

The two builds overlap in the noise; the only robust improvement is the request count and the removed dependency chain, not a measured speed-up. In the quiet-machine samples the baseline showed a three-wave waterfall (requests at ≈1.5 s, ≈1.8 s, ≈2.4 s of page time) and the first after samples showed all requests issued within ≈0.8 s, but this was **not reproduced under load**, so no wall-clock improvement is claimed.

Server read time for the new/changed reads (loopback, seeded data, 30 repeats, from the MVP delivery report): statistics p50 8.3 ms / p95 17.5 ms; all other reads ≤ 15 ms. Network time is therefore not the dominant cost; the main-thread work of the first frames is, and it was **not profiled**.

## Not measured (UNVERIFIED — no claim made)

UI input-to-feedback latency and p95/max, dock/tab switch latency, animation completion, frame times / jank, first-paint and startup time, widget rebuild counts, memory, offscreen work in numbers (lazy tabs remove it by construction; not counted), layout-shift in pixels (skeleton geometry was matched by construction to the loaded structure; not measured pixel-for-pixel), real-device/native performance. Flutter web frame timings need a profile build with DevTools; not attempted. Images: bundled event covers are 10–13 KB (no decode hotspot); `UserAvatar` (FE-A) already sets `cacheWidth`.

## Skeleton loading

Component: `lib/core/widgets/skeleton/skeleton.dart` — `SkeletonSection` (one shared, bounded pulse: single controller, ~6.6 s then rests, muted while offstage, static under `MediaQuery.disableAnimations`, one semantics label, `RepaintBoundary`), `SkeletonBone` (+`.line`, `.circle`), `SkeletonListRow/SkeletonRows`, `SkeletonWhen`, `RefreshBar` (reserved 2 dp strip for background refresh). Opacity-only (repaint, no relayout), no blur, no per-bone tickers, light/dark via `BbSurfaceTheme`.

| Screen | First load (no data) | Refresh / empty / error |
|---|---|---|
| Home | hero card (real chrome, same padding/rhythm) and "Chi tiêu kỳ" card show bones instead of a fake `0 ₫` and flat chart | refresh keeps data; error panel unchanged |
| Activity | summary card amounts/labels and 5 list rows are bones | `RefreshBar` while refreshing with data; empty/error panels unchanged |
| Wallet | deck placeholder with the deck's exact geometry; total and "n/8 ví" pill are bones (no `0 ₫`, no `0/8`) | unchanged |
| Personal Finance | two KPI tiles, chart and the statistics block (1 wide + 2×2 cards, key `stats_loading` kept) | statistics error panel unchanged |
| Events | overview card and two cover-card bones | unchanged |
| Group list; Event/group detail ledger; Debts; Notifications inbox | row/card bones with the real geometry | `isLoading && isEmpty`-style initial-load branches only; refresh keeps data |
| Profile | not applicable: profile data comes from the signed-in session (no loading state); avatar loading is FE-A's `UserAvatar` | — |

Verification (throwaway scratch widget test, deleted, **not** committed; recommended to Sol in section 5 of the shared interface): with every response delayed 30 s, Home, Activity, wallets, events, groups, Personal Finance and debts at 390×844, 360×640 with 1.5× text and 1280×800 each showed `SkeletonBone`s, **no `₫` amount**, and no overflow/exception; with `disableAnimations` the sections contain no `FadeTransition` (static); with animations on they pulse. Screens were not visually inspected in a live browser at the skeleton moment (it lasts tens of milliseconds on this runtime).

## Header proportion fix (owner request)

`persistent_header_test.dart` "measured header proportions … 1280x800" failed at 50.33%. A scratch print of all five proportions showed the offender was the **Home** fixed header (403 px of 800), not Profile (≈309 px = 38.6%). `HomeHeroHeader` now uses a 12 dp gap above the hero card when the viewport is shorter than 820 dp (16 dp otherwise): Home 399 px = 49.8% at 1280×800, unchanged at 390×844 (398 px) and 430×932 (403 px). The test file is untouched and now passes 26/26.

## Final checks (this worktree)

`flutter analyze`: no issues. `flutter test` (full): **754 passed, 4 skipped, 3 failed**; the 3 failures are `request_counts_test.dart` (Sol-owned) whose exact-count expectations for `/budgets/month` need `ApiBudgetRepo.burstWindow = Duration.zero` in `setUp` (verified to make all 4 pass; listed in `docs/HARDENING_SHARED_INTERFACE.md` section 5).
