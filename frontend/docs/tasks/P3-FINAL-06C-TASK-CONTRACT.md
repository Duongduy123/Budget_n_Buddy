# P3-FINAL-06C — Persistent Context Header and Shared Navigation

Status: READY — approved design execution contract.

## Context and authority

The owner approved the Persistent Context Header design for five pages. Continue from the approved P3-FINAL-06B.1 implementation and documentation handoff. Expected branch `refactor/duy/theme`, HEAD `d9d9bd6` on pushed `3283eee`; working tree clean before adding this contract/reference. The 222/222 result is historical, not a new test run. Verify actual state, preserve unrelated changes, do not rewrite pushed history. Sonnet owns implementation details within this contract.

Read AGENTS.md if present and:

- `docs/P3_FINAL_IMPLEMENTATION_HANDOFF.md`
- `docs/design/PAGE_ATMOSPHERE_RECIPES.md`
- `docs/design/PREMIUM_SOFT_GLASS_UI.md`
- `docs/design/VISUAL_COMPOSITION_GUIDELINES.md`
- `docs/design/PERFORMANCE_FIRST_VISUAL_RENDERING.md`
- `docs/references/BudgetBuddy-Persistent-Context-Header.html`

The HTML is the original approved interactive layout reference. It uses demo data and simplified interactions; it is not production code or a replacement for approved business rules. Keep production typography, components and actual data. This contract consolidates the previously approved 06C prompt and context update; the explicit behavior below governs if a demo shortcut differs.

## 1. Objectives and shared navigation

Make Notification and User Profile controls functional wherever they already appear in page headers, including pages outside the five layout migrations. Reuse the actual Home implementation: inspect its existing route constants, router/Navigation handlers, controllers and HomeShell tab behavior. Notification opens the existing notification inbox/page, not notification preferences; Profile opens the existing personal profile page, not a new settings page. Do not invent route names or duplicate destinations. Report actual resolved route names and handlers. Preserve the existing bell icon, unread badge and existing profile icon/avatar appearance; the HTML uses round icon buttons, but do not replace a production avatar with a generic icon or vice versa merely for uniformity. Preserve accessible tap targets and semantics. Profile tap on current Profile does not push a duplicate route. Back returns to the appropriate prior screen; preserve existing route context and state where practical. Avoid unnecessary HomeShell recreation or navigation loops. Event Details keeps its existing Back and overflow menu; do not add notification/profile controls there just for uniformity.

## 2. Persistent layout architecture

Fixed app bar plus fixed page-specific primary information; a single vertically scrollable Body + Tail region; existing fixed bottom action/dock where applicable. Preserve page atmosphere and existing mobile shell (desktop maximum width about 430 dp). Reuse or minimally extend BbCanvasShell/shared components; no mandatory new framework. Use intrinsic sizing and constraints (e.g. Column + Expanded + CustomScrollView). Do not overlay a fixed header with hardcoded compensating scroll offsets. Avoid competing vertical scroll controllers. Normal body scrolling must not move the header or footer. A subtle edge highlight/static soft shadow separates header and body; no heavy divider or scrolling text bleeding through. The header percentages below refer to full viewport height at 390 × 844 logical pixels, not hardcoded heights or mandatory ratios on every device.

## 3. Approved page composition

| Page / atmosphere | Fixed header content | Scrollable Body + Tail | Fixed footer | Header target |
|---|---|---|---|---|
| Home / Serene Aurora | Brand app bar, notification/profile, date, time-of-day chip, greeting/subtitle, available balance hero, total wallet and monthly spending metrics | Favorites, personal finance section, charts, all existing secondary content | Existing global dock | 40–44% |
| Personal Finance / Savings / Glacier Teal | Back, brand, notification/profile, title/subtitle, period overview, Month/Week selector, wallet balance and expense KPI cards | Income/expense chart, savings goal, existing secondary sections | None; retain current absence of dock | 36–40% |
| Event List / Golden Horizon | Back, brand, notification/profile, title/subtitle, event budget summary, event count heading and Create Event button | Event cards, settlement summary, existing secondary content | Existing global dock | 38–42% |
| Event Details / Golden Journey Workspace | Back, brand, overflow menu, section label, event cover hero, event name/dates/member count | Budget summary, three tabs, Overview/Members/Expenses content | Existing Add Expense CTA, no global dock | 28–32% |
| Profile / Sage Porcelain | Existing app bar, notification/profile, title/subtitle, identity card, avatar/name/email, Edit Profile | Buddy Plus, financial health, account/wallet settings, budget settings, notifications and remaining settings | Existing global dock | 30–34% |

Identify actual page classes from the repo; the names above are user-facing descriptions, not assumed filenames. Preserve the approved existing card visuals and data semantics.

### Event Details sticky tabs — exact behavior

At initial scroll position, the budget summary appears immediately after the fixed cover/header. The existing three-tab bar (Tổng quan / Thành viên / Chi tiêu) starts below the budget card in normal document flow. Scroll the budget card out of view; once the tab bar reaches the upper edge of the scrollable region, pin it immediately below the fixed header (not at viewport top and not over the cover). The active content continues scrolling below the pinned tab bar. Scrolling back restores its normal position. Tabs remain tappable throughout long member/expense lists; switching tabs while pinned keeps the tab bar accessible and preserves the intended selected tab state without jumping back through the header unnecessarily. Use one coordinated vertical scroll region; a pinned sliver is one possible implementation. Keep the existing fixed Add Expense CTA, four-mode shared expense selector and locked Event context; retain ledger/member refresh and existing tab selection on return. No global dock added here.

## 4. Responsive layout and accessibility

Verify 360 × 800, 390 × 844, 430 × 932, desktop 1280 × 800 using existing mobile shell, short-height viewport (e.g. 390 × 640), increased text scale, long names, large monetary values, loading/empty/error states. Use content-driven sizes, safe areas and keyboard insets. For constrained height, reduce redundant spacing, compact header, move secondary information into scrollable content if needed; preserve primary navigation and essential context. Never permanently hide important financial information. Ensure usable body space, full scroll reach, no clipped text/overflow/overlap, bottom actions do not cover final content. Percentages are calibration targets, not fixed constraints. Document actual measured proportions and fallback decisions.

## 5. Visual and performance requirements

Preserve Serene Aurora, Glacier Teal, Golden Horizon, Golden Journey Workspace, Sage Porcelain recipes, Cormorant Garamond and Inter production typography, approved financial card painters, glass material, semantic colors and icons. Keep static atmospheric rendering. Header boundary is delicate, not a strong glowing seam. No new runtime BackdropFilter, continuous decorative animations or costly dynamic blur. Maintain dark-mode readability for changed header surfaces and controls. Avoid full-page rebuild/per-frame layout/painting on scroll; use lazy rendering for long lists where appropriate. Preserve existing interaction latency goals (P95 local input to first visible feedback <50 ms, representative observed max ≤100 ms, measured in suitable profile/release environment); do not claim benchmark success without measurements. Full P3-FINAL-07 remains out of scope. Do not redesign Login, Wallet, Activity or unrelated pages (existing header navigation wiring is allowed).

## 6. State and business logic

Frontend layout/navigation only. Preserve controllers, repositories, API contracts, budget calculations, Event-wide ledger and member summaries, loading/empty/error states, ownership semantics and shared expense entry. Do not trigger repeated API requests due to scrolling, reset state every scroll, or silently use mock data to pass integration. Backend GB-01 and GB-02 are accepted; backend owner/isOwner are derived from role. No ownership redesign solely due to previous handoff concern. Actual live integration remains pending. Do not change GroupBudget generalization or Home group-expense routing. Preserve known limitations (live submission/ledger/summaries, OCR/voice E2E, legacy selector/category encoding, dark sections, Event list settlement source, weekly labels) unless directly necessary for 06C. Do not falsely mark them resolved.

## 7. Validation and acceptance

Run flutter analyze and focused regression tests. Add persistent tests for:

1. Notification navigation from every existing relevant header.
2. Profile navigation from every existing relevant header; no duplicate Profile routes on repeated taps.
3. Back behavior and preserved navigation context.
4. Each of the five persistent headers keeps its coordinates during body scrolling.
5. Body + Tail can reach the final item; use long enough datasets for actual scroll.
6. Fixed dock/CTA keeps position and remains accessible, no content occlusion.
7. Event Details tabs initially below budget, pin at fixed-header boundary, unpin on reverse scroll, switch tabs while pinned.
8. Existing unified Event expense entry and locked Event context remain functional.
9. Finance Month/Week switching remains functional.
10. No overflow across required viewports and responsive edge cases.

Use Chrome browser verification after implementation (available browser tool). Capture initial and scrolled states for all five pages, constrained height where relevant; verify required viewport sizes, navigation and sticky tabs with long lists. Label demo/mock evidence clearly. Browser screenshot alone does not prove behavior; report actual before/after positions or equivalent assertions. Report separate live-backend limitations; do not require live integration to pass layout-only tests. Do not claim P3-07 performance acceptance.

## 8. Documentation and deliverables

Update PAGE_ATMOSPHERE_RECIPES.md, VISUAL_COMPOSITION_GUIDELINES.md, P3_FINAL_IMPLEMENTATION_HANDOFF.md and relevant design README execution history. Record persistent header composition and responsive fallback policy; preserve approved specs and unresolved limitations.

Create `docs/P3_FINAL_06C_REPORT.md`. Save representative evidence under `docs/screenshots/p3-final-06c/`.

Report changed files, actual route destinations/handlers, reused shared components, layout strategy, measured proportions, fallback behavior, test commands and actual pass/fail/skip counts, browser evidence, remaining limitations, and PASS/PARTIAL/FAIL verdict. Stop at human approval gate.

## 9. Non-negotiable scope restrictions

Frontend only. No backend/schema changes, new dependencies, GroupBudget business rule changes, unrelated formatting or architectural rewrite, history rewrite, automatic commit/push, or P3-FINAL-07. Preserve user changes. Proceed directly after minimal baseline verification; do not repeat the earlier docs correction or design planning task.
