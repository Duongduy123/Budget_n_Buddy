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
