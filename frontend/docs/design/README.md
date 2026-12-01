# Budget&Buddy — P3 final design handoff

**Approved 2026-11-29:** Home Serene Aurora · Activity Aqua Pearl · Wallet Design 3 Aurora Aqua · Profile Sage Porcelain · Event Golden Horizon · Finance Glacier Teal.

This package updates the latest available `BudgetBuddy-Design-Updated.zip` guidelines. It does not change Flutter source. The exact local post-P3.2a repository and final Login screenshot are not available here; Antigravity must inspect current workspace. The exact reference colors and CSS layers were extracted from Design Lab 05. Flutter equivalents, sizing constraints and test budgets are implementation contracts, not measured production results.

## Files and authority
- PREMIUM_SOFT_GLASS_UI.md — semantic/material system, overrides for the approved named page appearances.
- VISUAL_COMPOSITION_GUIDELINES.md — calibrated shared geometry and Design 3 wallet carousel contract.
- PERFORMANCE_FIRST_VISUAL_RENDERING.md — efficient rendering, trace-based latency gates.
- LOGIN_PAGE_DESIGN.md — preserve approved Login, compact composition override.
- PAGE_ATMOSPHERE_RECIPES.md — exact selected colors, alpha, gradients, layers and component overrides.
- references/ — HTML Lab 05 canonical page direction, Activity v2 calibrated baseline, earlier Wallet v2 interaction reference, selected screenshots and historical Login reference. Use Lab 05 as final authority where references differ.
- tasks/ — paste one task contract at a time. The provided prompt files assume this package is accessible inside the project workspace; adapt folder path only.

## Execution order
- P3-FINAL-00 — Baseline & integration audit — **High** — Git, Terminal, Editor (read-only), /browser, Chrome DevTools Performance.
- P3-FINAL-01 — Shared page atmosphere configuration — **High** — Editor, Git, Terminal, /browser after implementation.
- P3-FINAL-02 — Wallet Design 3 Aurora Aqua — **High** — Editor, Git, Terminal, /browser before & after, Chrome DevTools.
- P3-FINAL-03 — Home Serene Aurora & Activity Aqua Pearl — **Medium** — Editor, Git, Terminal, /browser after each route.
- P3-FINAL-04 — Profile Sage Porcelain & Finance Glacier Teal — **High** — Editor, Git, Terminal, /browser before & after.
- P3-FINAL-05 — Event Golden Horizon — **High** — Editor, Git, Terminal, /browser before & after.
- P3-FINAL-05A — Event shared navigation dock — completed, approved.
- P3-FINAL-06 — Independent visual & functional verification — **High** — /browser, Git (read-only), Terminal. Completed (PARTIAL; findings reported).
- P3-FINAL-06A — Confirmed fixes only: Wallet dark header, Event card state layer, Activity sticky strip (not every 06 finding) — completed, approved.
- P3-FINAL-06B — Event Details Golden Journey Workspace — PARTIAL PASS, approved.
- P3-FINAL-06B.1 — Unified Event expense entry — PARTIAL PASS, approved.
- P3-FINAL-06C — Persistent Context Header and shared navigation (five pages) — **UI implementation ACCEPTED** (06C + 06C.1); live backend integration, standalone GroupBudget integration pending; P3-FINAL-07 not started. See `docs/P3_FINAL_06C_REPORT.md`.
- P3-FINAL-07 — Performance regression & targeted remediation — **High** — Terminal, Chrome DevTools Performance, Flutter DevTools, /browser, Git.

Use one implementation task at a time. Separate independent `/browser` review (template supplied) after each visual migration. Do not proceed on blocking failures. Human approval after shared gallery and after each route group. Confirm performance baseline first (00), then final comparison (07). Browser verification is a tool invocation in Antigravity if available, not an assumed installed plugin; if unavailable use Chrome/Playwright or equivalent and report limitations. Never pass production secrets or use real wallet transactions during QA.

## Source precedence
Business correctness/accessibility/security and current approved production behavior first; then user-approved page recipes/Wallet geometry and Lab 05; shared baseline/semantic rules; older references last. Do not roll back Login or approved financial cards. Prototype fallback fonts and demo data are not production specifications.

## Implementation status (checkpoint 2026-11-30)
The six page recipes are implemented and approved, together with: **Event Details — Golden Journey Workspace** (cover hero, Golden Horizon budget summary, tabs Tổng quan / Thành viên / Chi tiêu, fixed "Thêm chi tiêu" action, no global dock on the details page, "Trưởng nhóm" badge (OWNER role or isOwner flag)) and the **Unified Event Expense Entry Flow** (Event Details reuses the dock "+" four-option selector; Event and "Chi tiêu sự kiện" classification are preselected and locked through Manual, OCR, Voice and Text). Reference: `docs/references/BudgetBuddy-Golden-Journey-Workspace.html`. These are locked. Status, evidence, limitations (live backend NOT VERIFIED) and technical debt: `docs/P3_FINAL_IMPLEMENTATION_HANDOFF.md`. Five pages now use a persistent fixed header (06C, see PAGE_ATMOSPHERE_RECIPES §8). Live backend integration and P3-FINAL-07 (performance) are pending; P3-FINAL-07 is not started.
