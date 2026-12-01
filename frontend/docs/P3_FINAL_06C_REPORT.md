# P3-FINAL-06C — Persistent Context Header and Shared Navigation

**Date:** 2026-11-30 · **Branch:** `refactor/duy/theme` at `d9d9bd6` (+ uncommitted work; nothing committed or pushed).
**Contract:** `docs/tasks/P3-FINAL-06C-TASK-CONTRACT.md` · **Reference:** `docs/references/BudgetBuddy-Persistent-Context-Header.html`

**Checkpoint status (06G):** UI implementation **ACCEPTED**; live backend integration **PENDING**; standalone GroupBudget integration **PENDING**; P3-FINAL-07 performance verification **NOT STARTED**. The historical verdicts below are preserved as recorded.

**Evidence disposition:** Git keeps a compact representative screenshot set and the essential `run-log.txt` / `log.txt` files under `docs/screenshots/p3-final-06c/` and `p3-final-06c1/`. The complete 140-file collection and the scratch browser scripts (`run.js`, `run2.js`, `run3.js`) are archived locally, outside the repository and outside build output, at `D:\HCMUT\K261\dath-cnpmss\evidence-archive\p3-final-06c\`. Nothing was deleted; the archive is not in Git.

## Verdict: **PARTIAL PASS**

Layout, navigation, sticky tabs and responsive behaviour are implemented and verified with automated tests and browser measurements. It is PARTIAL, not PASS, because: (1) all browser evidence uses the **mock-data** build, no live backend; (2) the Event Details pinned-tab behaviour was shown in the browser only with short mock lists (pinned at a 390x480 viewport); the 30-row long-list behaviour is proven by widget tests; (3) two pre-existing overflows at 1.5x text remain on untouched widgets; (4) the Claude-in-Chrome extension was not connected, so a scripted Chrome (puppeteer-core in a scratch folder, no project dependency) was used; (5) no performance measurement was made (P3-FINAL-07 not started).

## Baseline
Branch `refactor/duy/theme`, HEAD `d9d9bd6` (pushed checkpoint `3283eee`). The working tree was clean apart from the newly supplied contract, HTML and preview PNG. No history was rewritten, nothing committed or pushed.

## Resolved navigation (actual handlers)

| Control | Destination / handler |
|---|---|
| Notification (bell) | `HeaderActions.openNotifications` → `NotificationsSheet.show(context)`, the exact call Home already made (`dashboard_page.dart`). The inbox, not preferences. (`AppRoutes.notifications` hosts the same widget for push deep links; unchanged.) |
| Profile (avatar) | `HeaderActions.openProfile` → the live `HomeShell` Profile tab (index 2) via `HomeShellRegistry` (`HomeShell` registers itself). On the Profile tab: no-op. On another tab: `selectTab(2)`. On a pushed page (Finance, Events): `popUntil` the shell route, then `selectTab(2)`: the same `HomeShell` instance, not recreated. No live shell: `pushNamedAndRemoveUntil(AppRoutes.home, arguments: {'tab': 'profile'})`, the same route the dock uses. No new route and no duplicate Profile page. |
| Where wired | `BrandHeader` now defaults both handlers, so every existing header with the buttons works (Home, Activity, Wallet, Personal Finance, Event list, Profile, Buddy). Home keeps its explicit handlers. Icons, unread dot and avatar appearance unchanged. |
| Event Details | Keeps its own Back and overflow menu; no bell/avatar added (test-asserted). |

## Layout strategy
`BbPersistentPage` = `Column[fixed app bar, fixed primary block, Expanded(CustomScrollView)]`. The viewport starts under the header; there is no overlay and no hard-coded scroll compensation, and there is a single scroll controller. A delicate static hairline plus 9 dp soft shade marks the boundary (no blur, no animation, no new `BackdropFilter`). Pages pass `BbHeaderPart.appBar` / `content` slices of the existing `EditorialHeaderBlock` / `HomeHeroHeader`, so existing widgets, typography and data are reused. Controllers, repositories and business logic were not touched.

Reused: `BrandHeader`, `EditorialHeaderBlock`, `HomeHeroHeader`, `LuminousSignatureCard`, `BbCanvasShell`, `FloatingNavigationDock`, `_BottomAction` (Event Details), existing Event cover hero.

## Measured proportions (browser, release build, mock data, production fonts)
Header share = scroll-region top / viewport height, read from the semantics scroll node.

| Page | Target @390x844 | 390x844 | 360x800 | 430x932 | 1280x800 (430 shell) |
|---|---|---|---|---|---|
| Home | 40-44% | **40.9%** | 42.0% | 37.3% | 43.5% |
| Personal Finance | 36-40% | **39.9%** | 42.1% | 36.2% | 42.1% |
| Event list | 38-42% | **41.7%** | 43.6% | n/a (node not read) | 42.4% |
| Event Details | 28-32% | **29.9%** | 30.9% | 27.0% | 31.5% |
| Profile | 30-34% | **32.0%** | 35.8% | 29.0% | 33.8% |

All five meet their targets at 390x844. Other sizes drift by a few points because header height is content-driven (this is intended; the percentages are calibration targets).

### Fallback (390x640 and text scale 1.5x)
The app bar stays fixed; the primary block becomes the first scroll item. Browser at 390x640: fixed share Home 12.5%, others 10.3%, body 87.5–89.7%. Rule: viewport < 700 dp, or text scale >= 1.3, or measured fixed header > 50% of the viewport. Nothing is hidden or removed; financial information stays reachable.

## Event Details sticky tabs (verified)
- Widget test (30-row dataset, test coordinates): at rest the tab bar is below the budget card and its backing is transparent; after scrolling it pins at the header boundary (within 24 px of the edge) with an opaque backing, stays pinned on further scrolling, stays pinned when switching Members/Expenses, and returns to its original y after reverse scroll.
- Browser (mock, 390x480): `Tổng quan` tab y 478 → **83** (directly under the fixed app bar) → still 83 after switching tab → 478 after reverse scroll. At 390x844/360x800 the mock overview is too short to scroll the bar to the top (y 470 → 381 at the end of scroll), which is expected, not a defect.
- Initial finding fixed during this task: the pinned bar was transparent (list text showed through) because a pinned header at the top of the viewport never receives `overlapsContent`; the backing now follows `shrinkOffset`.

## Tests

| Command | Result |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test` (full) | **246 passed, 0 failed, 0 skipped** (222 prior + 24 new) |
| `flutter test test/persistent_header_test.dart` | 24 passed |

Three finder lines in `test/widget_test.dart` changed from `ListView` to `CustomScrollView` because the five pages now scroll in a `CustomScrollView` (no behaviour change).

`test/persistent_header_test.dart` covers: notification from Home/Finance/Events/Profile; profile from Home/Finance/Events with repeated taps, no new route and the same `HomeShell` instance; Back and preserved Activity tab; Event Details has no bell/avatar and no dock; fixed header and fixed dock/CTA while the body scrolls for all five pages; scroll to the final item with no dock/CTA occlusion; sticky-tab pin/unpin/switch; unified expense entry selector and locked Event from the fixed CTA; Month/Week switch; measured proportions at five viewports; no overflow and full scroll reach at 360x800, 390x844, 430x932, 1280x800, 390x640, 390x844@1.5x, 360x640@1.5x.

The previously existing 06B/06B.1 tests (Event workspace, expense entry, locked event) pass unchanged.

## Browser verification
Release web build with `--dart-define=USE_MOCK=true` (**demo/mock data, not a live backend**), driven by scripted Chrome; viewports read back from `innerWidth/innerHeight`. Evidence in `docs/screenshots/p3-final-06c/` (folders per size; `run-log.txt` holds before/mid/end coordinates). For every page, the fixed-header anchor `y` was identical before, during and at the end of scrolling, while a body anchor moved away. Verified in the browser: notification sheet from Home; Finance Month/Week toggle; Profile from Finance returns to the Profile tab; repeated Profile taps stay on one screen; no console errors. Not verified in the browser: notification from every page (tests cover it), real expense submission, long-list pin with real data.

## Remaining limitations (unchanged unless stated)
- Live backend NOT VERIFIED (submission, ledger, member summaries); backend GB-01/GB-02 ownership flags not re-verified live.
- OCR and voice end-to-end browser verification incomplete.
- Legacy `AddTransactionSheet` still has a consumer; legacy category encoding issues.
- Shared selector and several section titles are dark-on-dark in dark mode; dark mode not audited for the new header surfaces beyond the edge colours.
- Event list settlement still uses personal transactions.
- Pre-existing 1.5x overflows: Event-list budget row and Profile theme-toggle row (confirmed identical on the baseline). **Fixed in 06C.1, see below.**
- Profile now returns to the shell (no back stack to the previous pushed page); that follows the existing dock convention.
- Performance not measured; P3-FINAL-07 not started. No GroupBudget changes.

## Changed files
`lib/core/widgets/persistent_page_layout.dart` (new), `lib/core/navigation/header_actions.dart` (new), `lib/core/widgets/brand_header.dart`, `lib/features/dashboard/presentation/pages/{dashboard_page,home_shell}.dart`, `lib/features/finance/presentation/pages/personal_finance_page.dart`, `lib/features/trips/presentation/pages/{trips_page,trip_detail_page}.dart`, `lib/features/auth/presentation/pages/profile_page.dart`, `test/persistent_header_test.dart` (new), `test/widget_test.dart`, docs (`PAGE_ATMOSPHERE_RECIPES.md` §8, `VISUAL_COMPOSITION_GUIDELINES.md`, `design/README.md`, `P3_FINAL_IMPLEMENTATION_HANDOFF.md`). The large line counts in the page diffs are re-indentation from the new wrapper (`git diff -w` is small). Only modified Dart files were formatted; an accidental whole-folder format was reverted before commit.

## Next
Stopped at the human approval gate. Not committed or pushed. P3-FINAL-07 not started.

---

# 06C.1 Acceptance closure

**Scope:** targeted visual/responsive gaps only; `BbPersistentPage` was not redesigned. Evidence: `docs/screenshots/p3-final-06c1/` (`dark-390x844`, `long-390x844`, `events-430x932`, each with `log.txt`). All browser runs used the mock-data release build in scripted installed Chrome (the Claude-in-Chrome extension was still unavailable). For the long list an **isolated, untracked** entry file (`.claude/longlist_main.dart`, git-ignored, deleted afterwards) seeded a fake repo with 6 events, 12 members and 30 ledger rows; no production data or permanent demo behaviour was added.

## 1. Dark-mode findings and corrections
Inspected the five pages in dark mode at 390x844 (`dark-390x844/D1…D6`).

| Item | Finding |
|---|---|
| Header typography/icons, bell/avatar, back, overflow | Readable. |
| Header/body boundary | Hairline + shade reads as a soft edge on the dark canvas; no seam. |
| Financial cards | Recipe cards stay light by design and are readable (Home hero, Finance KPIs, Event budget card). |
| Pinned Event Details tabs | Dark opaque backing, no list text through it (`D5b`); pill and labels readable. |
| Dock and Add-expense CTA | Dark dock and green CTA readable (`D4`, `D5b`, `D6`). |
| **New defects (fixed)** | Three titles **inside the new fixed headers** were dark-on-dark: Finance "Tổng quan theo kỳ", Event list "Sự kiện của bạn (n)", Profile name. Fixed with `BbColors.primaryTextOn(isDark)`; light mode is unchanged (still `ink`). Verified in the browser (`D3`, `D4`, `D1`) and by test. |
| Inherited, **not fixed** (backlog) | Body section titles (Home "Chức năng yêu thích"/"Quản lý tài chính cá nhân", Finance "Biến động thu / chi"/"Mục tiêu tiết kiệm", Event "Khoản cần tất toán"), Profile health card and some setting-row titles, shared selector titles. |

## 2. Long-list sticky-tab evidence (390x844, 30 rows, `long-390x844/L1…L9`)

| Check | Measured y (px) |
|---|---|
| Fixed header bottom (scroll region top) | 244 (28.9% of 844) |
| Budget card label | 261; tabs at rest 462 (below the card) |
| Tabs after 700 px scroll | **261** (pinned directly under the header) |
| After +1500 px more | 261 (stays pinned); CTA 785 unchanged |
| Switch to Members while pinned / back to Expenses | 261 / 261 |
| End of list | last row y 694, CTA y 785: final row reachable, not covered |
| Reverse scroll to top | **462** (original position restored) |
| CTA | opens the four-option selector (`L9`) |
| Content through backing | none visible (`L4`, `L7`) |

## 3. Event list at 430x932 (`events-430x932/E1…E3`)
Body top 339 px = **36.4%** of the viewport, body 63.6% (content-driven; not forced to the 390x844 value). With 6 events the body scrolls; title y 296 before/mid/end/after reverse, dock y **860** before/mid/end (fixed). Last section "Khoản cần tất toán" reaches above the dock at the end of scroll (`E3`). The earlier "n/a" was only because the 2-event mock did not scroll.

## 4. Text-scale overflow status (1.5x)
Both inherited overflows are **fixed** without changing normal-scale composition:
- Event list budget row: `_AdaptiveBadgeRow` keeps the original row below 1.3x text scale; at 1.3x or more the badge drops under the label (no value hidden or truncated).
- Profile theme toggle: the pill's options are in a `Wrap` (one line at normal scale; two lines when narrow).
The responsive test no longer tolerates these overflows: all five pages pass at 390x844@1.5x and 360x640@1.5x with no exception.

## 5. Changed files (06C.1)
`lib/features/trips/presentation/pages/trips_page.dart` (badge row helper + dark title colour), `lib/features/auth/presentation/pages/profile_page.dart` (toggle `Wrap` + dark name colour), `lib/features/finance/presentation/pages/personal_finance_page.dart` (dark title colour), `test/persistent_header_test.dart` (tolerance removed, +2 dark-mode tests), this report. No other source changes; only modified Dart files formatted.

## 6. Test results (actual)
| Command | Result |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test test/persistent_header_test.dart --plain-name "responsive"` | 7 passed |
| `flutter test test/persistent_header_test.dart --plain-name "dark mode"` | 2 passed |
| `flutter test` (full, final candidate) | **248 passed, 0 failed, 0 skipped** (246 + 2 new) |

## 7. Remaining limitations
Mock-data browser evidence only; live backend, live ownership flags, OCR/voice end-to-end and P3-FINAL-07 performance are not verified and remain later-phase requirements. Inherited dark-mode body titles/rows (list above), legacy `AddTransactionSheet` consumer and category encoding, and Event-list settlement data source are unchanged. Notification from every page is covered by tests, not by browser clicks.

## 8. Final scoped verdict: **PASS** (for the 06C.1 scope)
Dark-mode header defects fixed, long-list sticky behaviour verified in the browser, 430x932 Event list evidence completed, both text-scale overflows fixed. The items listed in §7 are outside this scope and do not block acceptance. Nothing committed or pushed; P3-FINAL-07 not started. Stopped at the human visual approval gate.
