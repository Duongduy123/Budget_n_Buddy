# P3-FINAL-06 — Independent visual & functional verification

**Recommended effort:** High  
**Tools:** /browser, Git (read-only), Terminal

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Act as independent reviewer; no implementation edits. Compare all six routes against Design Lab 05 and selected screenshots, preserve approved Login, manual expense, Buddy and other routes. Inspect four viewports, scroll start/end, dark mode regressions where supported, keyboard and enlarged text. Confirm actual shared recipes and no duplicated material systems; compare exact selected palette, visual hierarchy, optical depth, lack of pink/purple wash in Profile/Finance, Wallet centerline/real neighbors and no Golden Wave in target scope. Verify actual interactions using safe demo/test data only. Run relevant regression suite. Return PASS/PARTIAL PASS/FAIL per route, evidence, blockers, minor issues and unverified items. No code modifications.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.
