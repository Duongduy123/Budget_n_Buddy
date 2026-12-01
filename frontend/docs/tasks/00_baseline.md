# P3-FINAL-00 — Baseline & integration audit

**Recommended effort:** High  
**Tools:** Git, Terminal, Editor (read-only), /browser, Chrome DevTools Performance

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Read-only inventory of current Flutter state after P3.2/P3.2a. Identify shared token and material implementations, six routes, actual dock, Login baseline, current wallet interactions and existing tests. Record commit/branch and working tree; do not reset or overwrite user changes. Confirm exact source of production typography and approved financial card renderer. Identify any remaining GoldenWaveCard usages in six-page scope. Capture reference-aligned screenshots and functional baseline. Check whether P2.5 measured baseline exists; if not, record representative profile/release interaction traces before changes (see performance guideline). Report scope and minimal file ownership plan. No code edits; no speculative refactor. If baseline profiling unavailable, report blocker and mark unverified.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.
