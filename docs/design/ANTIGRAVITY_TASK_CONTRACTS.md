# Antigravity — P3 final migration contracts

Run separately in order; do not paste all tasks as one execution request.

# P3-FINAL-00 — Baseline & integration audit

**Recommended effort:** High  
**Tools:** Git, Terminal, Editor (read-only), /browser, Chrome DevTools Performance

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Read-only inventory of current Flutter state after P3.2/P3.2a. Identify shared token and material implementations, six routes, actual dock, Login baseline, current wallet interactions and existing tests. Record commit/branch and working tree; do not reset or overwrite user changes. Confirm exact source of production typography and approved financial card renderer. Identify any remaining GoldenWaveCard usages in six-page scope. Capture reference-aligned screenshots and functional baseline. Check whether P2.5 measured baseline exists; if not, record representative profile/release interaction traces before changes (see performance guideline). Report scope and minimal file ownership plan. No code edits; no speculative refactor. If baseline profiling unavailable, report blocker and mark unverified.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.


---

# P3-FINAL-01 — Shared page atmosphere configuration

**Recommended effort:** High  
**Tools:** Editor, Git, Terminal, /browser after implementation

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Extend existing P3.1 shared infrastructure to support the six approved page recipes. Use exact nine-value color arrays and review overrides from PAGE_ATMOSPHERE_RECIPES.md. Reuse current token and painter abstractions; configure route-level canvas, bloom, static ribbons and signature/support/insight variants. Keep default behavior for existing consumers until each route is migrated. Preserve semantic ink, chart colors, dark mode and locked wallet card materials. Add focused unit/widget tests for all six recipe mappings and fallback behavior. Render development-only gallery of actual Flutter materials; compare with HTML at same width. No production page migration yet. No new theme picker.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.


---

# P3-FINAL-02 — Wallet Design 3 Aurora Aqua

**Recommended effort:** High  
**Tools:** Editor, Git, Terminal, /browser before & after, Chrome DevTools

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Migrate Wallet composition to approved Design 3, not Design 2. Remove enclosing total card; center total and wallet count directly on Aurora Aqua canvas. Heading + Add, horizontal carousel, controls/hint, selected-wallet management panel and shared dock. Preserve approved P3.2 material renderer exactly. Replace vertical selection gesture with horizontal swipe/snap; keep vertical page scroll. Geometry: width 0.72W, aspect 1.66, neighbor scale .84, center offsets ±.60w, all visible centers same y, center above neighbors, at most 3 visible. Render real content for each wallet; no ghost placeholders, fake data or opacity wash. Tap neighbor, arrows, dots and selection-by-ID; no lab slider. Transfer first, conditional sync, edit/delete; maintain current safeguards, form validation and capabilities. Reuse shared navigation without duplicating dock.
## Acceptance
Test 0, 1, 2, 3, 4 and maximum supported wallets, long names, large/negative balances, add/edit/delete/transfer and sync where supported using safe fixtures. Selection stays stable across updates; no vertical jump or overflow. Measure centerline delta <=1 logical px in settled states; width/scale/spacing target verified with screenshots/geometry. Motion starts promptly; honor reduced motion. Existing card visuals unchanged.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.


---

# P3-FINAL-03 — Home Serene Aurora & Activity Aqua Pearl

**Recommended effort:** Medium  
**Tools:** Editor, Git, Terminal, /browser after each route

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Apply approved shared recipes to Home and Activity only. Home Serene Aurora: aqua/silver with restrained iris light; keep time-dependent greeting, hero behavior, responsive favorite grid, financial overview, analytics and shortcuts. Activity Aqua Pearl: aqua + subtle pearl/champagne, preserve calibrated filters, summary layout, actual chart series/transaction groups and history. No layout redesign or new features. Keep status and chart semantic colors, no artificial data. Do not alter Wallet or Login.
## Acceptance
Compare both routes separately. Test period, search/filter/sort, selection chips, group expansion and bookmarks, 0/1/multiple points; preserve data and behavior. Keep first meaningful feedback quick. Any existing chart layout issue outside required color migration must be reported, not silently redesigned.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.


---

# P3-FINAL-04 — Profile Sage Porcelain & Finance Glacier Teal

**Recommended effort:** High  
**Tools:** Editor, Git, Terminal, /browser before & after

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Apply only the selected variant A to both routes. Profile: Sage Porcelain, identity hero, Buddy Plus, financial health, setting rows and icon overrides as exact recipe. Do not apply Lavender Pearl or pink/purple canvas. Finance: Glacier Teal; replace legacy Golden Wave KPI surfaces with complementary aqua and silver/teal, neutral chart insight, pale savings support. Preserve lavender expense series semantics, not decorative purple washes. Retain existing settings, account edit, Buddy Plus behavior, period toggles, analytics calculations, goal interactions and current approved component geometry.
## Acceptance
Inspect both against `bb-review-profile-0.png` and `bb-review-finance-0.png`; verify all per-component recipe overrides, not just canvas color. Test both periods and empty/active savings goals, long values, account edit and settings navigation. No change to real data sources or feature entitlement.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.


---

# P3-FINAL-05 — Event Golden Horizon

**Recommended effort:** High  
**Tools:** Editor, Git, Terminal, /browser before & after

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Migrate Event to Golden Horizon with localized champagne lighting, sage-aqua light financial summary, actual budget status and progress ring. Remove obsolete Golden Wave and heavy dark hero. Blend actual cover using approved directional overlay/mask; no hard rectangular seam, no externally loaded demo image, fallback for unavailable cover. Preserve event list, creation/detail routes, member count, settlement amounts and functionality. Settlement uses warm pearl insight, not fixed fake success text. Preserve semantic status colors and accessible contrast.
## Acceptance
Verify empty/populated, cover/no-cover/loading/error, overspent/zero budget and varied membership states using safe fixtures; ring/bar derived from actual data, no division by zero or invented data. Keep list scroll and all controls usable.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.


---

# P3-FINAL-06 — Independent visual & functional verification

**Recommended effort:** High  
**Tools:** /browser, Git (read-only), Terminal

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Act as independent reviewer; no implementation edits. Compare all six routes against Design Lab 05 and selected screenshots, preserve approved Login, manual expense, Buddy and other routes. Inspect four viewports, scroll start/end, dark mode regressions where supported, keyboard and enlarged text. Confirm actual shared recipes and no duplicated material systems; compare exact selected palette, visual hierarchy, optical depth, lack of pink/purple wash in Profile/Finance, Wallet centerline/real neighbors and no Golden Wave in target scope. Verify actual interactions using safe demo/test data only. Run relevant regression suite. Return PASS/PARTIAL PASS/FAIL per route, evidence, blockers, minor issues and unverified items. No code modifications.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.


---

# P3-FINAL-07 — Performance regression & targeted remediation

**Recommended effort:** High  
**Tools:** Terminal, Chrome DevTools Performance, Flutter DevTools, /browser, Git

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Measure against baseline P3-FINAL-00/P2.5 with equivalent environment and profile/release builds. Measure input-to-first-visible-feedback for dock navigation, wallet tap/swipe, filters, sorting, period changes, dropdowns and dialogs. Target p95 <50ms, sample maximum <=100ms; at least 30 repeat samples per action/state where feasible; separate warm/cold, async, animation completion and startup. Inspect frame/jank and memory, static painter repaint isolation and image decoding. Record actual device/browser, build, renderer, viewport/DPR, sample count, p50/p95/max and trace evidence. If instrumentation cannot establish presentation timing, label unverified. Only fix observed bottlenecks with minimal scoped changes; preserve approved appearance. Repeat visual regression, tests and traces after each fix. No claim of universal latency guarantee. Stop for independent final approval.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.


---

/browser

# Independent visual verification — Budget&Buddy

Review only the task just completed. Read the task contract and approved reference. Do not edit source. Render actual Flutter app and Design Lab 05 in separate tabs with same logical viewport; choose correct recipe and equivalent UI state. Capture 360×800, 390×844, 430×932, 1280×800 (100% zoom, record DPR); compare comparable visible areas, not scaled full-page screenshots. Check exact material/lighting, readability, composition, shell/dock, applicable gestures and states. Use safe fixtures; do not submit real transactions or change real accounts. For Wallet, inspect settled centerline, side cards with real scaled content, selected identity and action sync. For Profile/Finance, confirm approved option A, no obsolete purple wash. For Event, actual image blending/progress. Report evidence and PASS/PARTIAL PASS/FAIL, blocking issues and unverified items; no latency claim without profiling. Stop for human approval.
