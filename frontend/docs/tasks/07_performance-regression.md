# P3-FINAL-07 — Performance regression & targeted remediation

**Recommended effort:** High  
**Tools:** Terminal, Chrome DevTools Performance, Flutter DevTools, /browser, Git

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Measure against baseline P3-FINAL-00/P2.5 with equivalent environment and profile/release builds. Measure input-to-first-visible-feedback for dock navigation, wallet tap/swipe, filters, sorting, period changes, dropdowns and dialogs. Target p95 <50ms, sample maximum <=100ms; at least 30 repeat samples per action/state where feasible; separate warm/cold, async, animation completion and startup. Inspect frame/jank and memory, static painter repaint isolation and image decoding. Record actual device/browser, build, renderer, viewport/DPR, sample count, p50/p95/max and trace evidence. If instrumentation cannot establish presentation timing, label unverified. Only fix observed bottlenecks with minimal scoped changes; preserve approved appearance. Repeat visual regression, tests and traces after each fix. No claim of universal latency guarantee. Stop for independent final approval.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.
