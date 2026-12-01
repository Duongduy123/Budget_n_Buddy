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
