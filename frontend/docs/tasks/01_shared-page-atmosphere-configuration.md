# P3-FINAL-01 — Shared page atmosphere configuration

**Recommended effort:** High  
**Tools:** Editor, Git, Terminal, /browser after implementation

## Context and constraints
Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md`, `PERFORMANCE_FIRST_VISUAL_RENDERING.md`, `PAGE_ATMOSPHERE_RECIPES.md`, and `LOGIN_PAGE_DESIGN.md` from the supplied package. Use `references/BudgetBuddy-Profile-Finance-Color-Review.html` with the approved selections only. Inspect the actual current Flutter repository before edits. Preserve production typography, responsive shell, actual data, API contracts, navigation and previously approved pages. Do not copy HTML demo behavior, test data or lab UI. No new dependency or parallel renderer without a demonstrated blocker.

## Goal
Extend existing P3.1 shared infrastructure to support the six approved page recipes. Use exact nine-value color arrays and review overrides from PAGE_ATMOSPHERE_RECIPES.md. Reuse current token and painter abstractions; configure route-level canvas, bloom, static ribbons and signature/support/insight variants. Keep default behavior for existing consumers until each route is migrated. Preserve semantic ink, chart colors, dark mode and locked wallet card materials. Add focused unit/widget tests for all six recipe mappings and fallback behavior. Render development-only gallery of actual Flutter materials; compare with HTML at same width. No production page migration yet. No new theme picker.

## Evidence and stop gate
Use `/browser` (browser subagent where available) to inspect baseline before changes and actual screenshots after changes at 360×800, 390×844, 430×932 and 1280×800, 100% zoom, document DPR. Capture comparable screenshots, verify no horizontal overflow, dock alignment, accessible controls, long amounts, text scaling, and relevant states. Run `flutter analyze` and focused tests, plus regression tests affected by the diff. Report changed files, reference comparisons, test commands/results, observed issues and any unverified criteria. Do not claim latency without profiling. Stop for human approval; do not automatically proceed.
