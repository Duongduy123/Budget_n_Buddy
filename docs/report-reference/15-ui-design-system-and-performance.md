# 15 — UI design system and performance techniques

**Scope:** the approved visual design system, rendering/performance rules, the skeleton-loading kit and the measured performance work. Sources: `frontend/docs/design/*`, `frontend/lib/core/widgets/skeleton/skeleton.dart` and its screens, [performance.md](../evidence/MVP-HARDENING/performance.md) (build identities, method, raw samples), [MVP_FINAL_DELIVERY_REPORT.md](../MVP_FINAL_DELIVERY_REPORT.md) section 9. State: 2026-12-02, Product tree = checkpoint `370c6f5` + hardening work, uncommitted.

## 1. Design system (approved, locked unless the Human Owner re-authorizes)

| Item | Fact / source |
|---|---|
| Entry points | `frontend/docs/design/README.md`; `PREMIUM_SOFT_GLASS_UI.md`; `VISUAL_COMPOSITION_GUIDELINES.md`; `PERFORMANCE_FIRST_VISUAL_RENDERING.md`; `PAGE_ATMOSPHERE_RECIPES.md`; `LOGIN_PAGE_DESIGN.md` |
| Approved page recipes | Home **Serene Aurora**; Activity **Aqua Pearl**; Wallet **Aurora Aqua**; Profile **Sage Porcelain**; Event **Golden Horizon**; Personal Finance **Glacier Teal**; approved Login and financial card materials |
| Tokens and theme | `core/design/{design_tokens,app_typography,theme_controller}.dart`, `core/theme/app_theme.dart`; fonts Cormorant Garamond (display) and Inter (text); light, dark, system |
| Shell | 430 dp column (`BbCanvasShell` / `BbPageWidth`), persistent header and floating dock |
| Rendering rules | no runtime `BackdropFilter`, no new dependencies, no idle/continuous animation; soft glass is drawn with layered gradients and static surfaces |
| Honest labels | "Chi tiêu đã ghi nhận" is recorded expense, not wallet cash flow; debts come only from authoritative payable/receivable values; loading never shows a fake amount |

```mermaid
flowchart LR
  T[Design tokens + typography] --> S[Shared surfaces and widgets]
  S --> R[Page recipes per tab]
  R --> P[Pages]
  P --> L[Loading / refresh / empty / error states]
  L --> K[Skeleton kit for initial load only]
```

## 2. Skeleton loading (implemented; geometry verified by a scratch widget test, not in a live browser)

Component: `lib/core/widgets/skeleton/skeleton.dart`. `SkeletonSection` provides one shared, bounded pulse (a single controller, about 6.6 s and then at rest, muted while offstage, static under `MediaQuery.disableAnimations`, one semantics label, `RepaintBoundary`); bones carry no text or numbers, so a skeleton can never display an amount; only an opacity pulse (no blur, no relayout). Skeletons are shown **only when the screen has no authoritative data yet**; a background refresh keeps the loaded data and shows a small `RefreshBar`. Account switching clears data first, so another account's data is never preserved.

| Screen | Initial load shows bones for | Refresh / empty / error |
|---|---|---|
| Home | hero card amounts and "Chi tiêu kỳ" card (no fake `0 ₫`) | data kept; error panel unchanged |
| Activity | summary card and 5 list rows | `RefreshBar`; empty/error unchanged |
| Wallet | deck placeholder with the deck's exact geometry, total and "n/8 ví" pill | unchanged |
| Personal Finance | KPI tiles, chart, statistics block | statistics error panel unchanged |
| Events; group list; Event/group detail ledger; Debts; Notifications inbox | overview/cover cards and rows with real geometry | initial-load branches only |
| Profile | not applicable (data comes from the session; avatar loads through `UserAvatar`) | n/a |

Verification: with every response delayed 30 s, the main screens at 390x844, 360x640 with 1.5x text and 1280x800 showed bones, **no `₫` amount** and no overflow or exception; with reduced motion the sections are static (a throwaway widget test, deleted, not committed; a permanent test is recommended to the testing track, shared interface section 5). The skeleton moment was **not eyeballed in a live browser** (it lasts tens of milliseconds on a local backend).

## 3. Measured performance (request counts exact; latency not measured)

Method: Chrome release web build against an isolated runtime with the same disposable account on both builds; requests are the app's actual API calls from `performance.getEntriesByType('resource')` (CORS preflights not counted). Baseline = exactly checkpoint `370c6f5` (a pristine export rebuilt with the same flags produced an identical bundle hash); after = the integrated Product tree. Details and sample sets: [performance.md](../evidence/MVP-HARDENING/performance.md).

| Journey | Baseline | After |
|---|---|---|
| Cold boot of Home, total API requests | **19** (5 samples) | **14** (4 samples) |
| `/trips`, `/notifications`, `/wallets`, `/transactions`, `/notifications/unread-count` at boot | 2 each | 1 each |
| Open Activity tab about 10 s after boot | **8** requests | **1** |
| Return to Home / open Profile | 0 / 0 | 0 / 0 |
| Open Wallet / Events / group detail / Personal Finance | 1 / 3 / 4 / 6 | unchanged (1 / 3 / 4 / 6) |

Independent check by the coordinator on a fresh runtime (`hardening-01`, release web build): cold boot = **13** API GET requests (plus 4 CORS preflights), with trips, notifications, wallets, transactions and unread-count each requested once. Same direction, different counting (the counts above include one more request); both agree that the duplicates are gone.

Why the counts fell: (1) `HomeShell` no longer builds Activity, Profile and Buddy at start (tabs are built on first selection, then kept alive); (2) non-forced loads join an identical in-flight read (notifications, trips, wallets); forced and default reads stay authoritative; (3) independent reads (dashboard summary and trend, month transactions and budget, notification list and unread count) now run concurrently; (4) `/budgets/month` is shared for a short burst window that is enabled only in production startup (`lib/main.dart`; `ApiBudgetRepo.burstWindow` defaults to zero in tests) and is cleared before and after every budget write and never shared after a failure. No generic cache and no state-management change were introduced; actor isolation and authoritative refresh after confirmed writes are unchanged.

Network completion span (cold boot, noisy because other work was running): baseline median 1751 ms, after median 1487 ms with overlapping ranges: **not a latency claim**. Server read time on the isolated runtime: statistics p50 8.3 ms / p95 17.5 ms; other reads at most 15 ms.

**UNVERIFIED (no claim made):** UI input-to-feedback latency and p95, dock/tab switch latency, animation completion, frame times and jank, first paint and startup time, widget rebuild counts, memory, layout shift in pixels, native/device performance. Flutter Web frame timings would need a profile build with DevTools; not attempted.

## 4. Other UI fixes in this track

The desktop header-proportion test that failed at the MVP-final checkpoint (Home fixed header 50.33% of an 800 dp viewport) is fixed by a lib-only layout change: `HomeHeroHeader` uses a 12 dp gap above the hero card on viewports shorter than 820 dp (16 dp otherwise); Home is now 49.8% at 1280x800 and unchanged at 390x844 and 430x932; the test file was not touched. Browser smoke on a release build covered login, Home and the Profile avatar sheet (gallery/camera options and disabled save render; the native file chooser was **not** driven, so browser avatar upload is NOT RUN).

## 5. Verification summary and limitations

| Item | Status |
|---|---|
| `flutter analyze` | PASS, no issues |
| Full `flutter test` (Product tree) | PASS: **757 passed, 4 skipped, 0 failed** (the previous header-proportion failure is fixed) |
| Skeleton kit and screens | Implemented; verified by scratch widget test (not live) |
| Request-count reductions | Implemented & verified (two independent browser measurements, one harness) |
| Latency, frames, startup, rebuilds | **UNVERIFIED** |
| Known limitations | Home hero and Login overflow at 320 dp with 1.5x text (outside the supported 360 dp range); light recipe surfaces stay light in dark mode by design; Open Events and Personal Finance still issue their route-specific reads (unchanged) |
