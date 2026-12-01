# P3-FINAL-06A — Task A Report (Confirmed Visual Corrections)

**Date:** 2026-11-30 · **Branch:** `refactor/duy/theme` @ `15fd786` + uncommitted working-tree changes (nothing committed or pushed).
**Evidence:** `docs/screenshots/p3-final-06a/` (browser, mock-data release build, 390×844 iframe shown at CSS scale 0.85; 1280×800 for the Activity rest check).

## Verdicts

| Task | Verdict |
|---|---|
| **Task A** (A1 Wallet dark, A2 Event card, A3 Activity strip) | **PASS** (limits listed below) |
| **Task B** (Event Details, Golden Journey Workspace) | **NOT STARTED** — gated: no approved Golden Journey Workspace reference was supplied (searched the repo, `docs/` and `docs/references/` for any journey/workspace file; none). |

## Changed files

| File | Change |
|---|---|
| `lib/features/wallets/presentation/pages/wallets_page.dart` | A1: total label, total amount and "Ví của bạn" use existing theme-aware tokens (`mutedTextOn`, `heroAmountOn`, `primaryTextOn`) via `BbSurfaceTheme.isDark`. Light values are identical to before. |
| `lib/features/trips/presentation/pages/trips_page.dart` | A2: `_EventCoverCard` restructured (details below). The diff looks large only because the `Stack` was de-indented by `dart format`. |
| `lib/features/transactions/presentation/pages/transactions_page.dart` | A3: `_StickyFilterHeaderDelegate.build` fill logic. |
| `test/p3_final_06a_test.dart` (new) | 3 focused tests. |

`dart format` was run only on these four files. No dependencies, no `BackdropFilter`, no animation added, no business logic, API or routing change.

## A1 — Wallet dark mode
- **Cause (confirmed in code):** the Design 3 header sits directly on the canvas and used fixed light-mode ink (`BbColors.brand`, `sectionTitle` default `ink`).
- **Result:** total, label and heading are readable in dark (`A1-wallet-dark-after-fix.png`); light mode unchanged (test asserts `ink` / `brand`).
- **Not changed:** carousel, card materials, dock, deck hint/pager.
- **Observation, not fixed:** in dark mode the pager arrows and the "1 / 3 ví · Vuốt ngang…" hint are dim. That is outside the confirmed defect.

## A2 — Event card hover / pressed / focus and cover
- **Root cause (confirmed):** the `InkWell` was the *parent* of the card `Stack`, so its ink painted on the `Material` below the opaque cover photo. Hover/pressed/focus feedback therefore showed only on the part of the card the photo did not cover (the left ~36%).
- **Correction to my P3-FINAL-06 report:** the "vertical seam" I logged as a cover-blending defect (P2-2) was this same hover highlight, because the cursor was resting on the second card in those captures. With the cursor away, the cover blend shows no seam, so no gradient/blend change was needed. I should have checked with the pointer away before attributing it to the cover gradient.
- **Fix:** the `InkWell` is now a `Positioned.fill` state layer on top of the image and content, inside the existing `ClipRRect`, with `borderRadius` equal to the card radius, so it covers the whole rounded card. Colours are subtle forest-tinted alphas (hover 5 %, focus 9 %, pressed 8 %, splash 10 %), not black.
- **Accessibility:** the layer carries `Semantics(button, label = name, status, amount)`.
- **Preserved:** Golden Horizon tones, cover assets, card content, tap target and `onTap` navigation.
- **Verified in browser:** idle (no seam on pink or green cover), hover on text side, hover on photo side (uniform tint), keyboard focus on the first card (full-card tint).
- **Limit:** pressed state was not captured (the automation tool cannot hold a press), and keyboard focus was captured clearly only on the first card; the second card uses the same code but I could not confirm its focus tint visually on the pale pink photo.

## A3 — Activity sticky filter strip
- **Cause:** the rail painted a fixed 96 % bluish fill even when nothing scrolled beneath it, producing a flat band with hard edges over the Aqua Pearl canvas.
- **Fix (light mode only):** transparent at rest; once the rail overlaps content (or the existing `isScrolled` flag) it uses the Activity recipe's `canvasMid`, fully opaque. Dark mode keeps the previous colours. Sticky position, border, shadow, search, filters and scrolling are unchanged; no blur added.
- **Self-caught defect:** my first version used 0.97 alpha and content ghosted through the pinned bar (`A3-intermediate-0.97alpha-ghosting-REJECTED.png`). It is now fully opaque (`A3-activity-pinned-opaque-390.png`), and the test asserts opacity.
- **Verified:** rest at 390 and 1280 (no band), scrolled pinned bar, filter chips and compact search icon still work visually.

## Validation

| Check | Result |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test` (full) | **202/202 passed** (199 existing + 3 new) |
| New tests | A1 light vs dark header colours; A2 state layer paints above the image, spans the whole card, and is the hit target on the photo side; A3 no flat rail fill at rest, opaque recipe bar when pinned |
| Browser console | No errors or exceptions in the verification session |
| Build | Release web build with `USE_MOCK=true` in a scratch folder, not the live backend |

## Findings discovered while testing (not fixed; relevant to Task B)
1. **`trip_detail_page.dart:183` overflows by 71 px** (a `Row`, `spaceBetween`) when the detail page is opened in the test harness (constraints about 314 px wide). It was thrown by the existing page, not by this change. Task B should address it, and it should be confirmed at 360 / 390 in the browser first.
2. Task A was verified at 390×844 (plus 1280×800 for Activity). The four-size sweep requested for Event Details belongs to Task B.

## Unverified
Pressed-state capture; second-card focus tint; dark-mode capture of A2/A3; contrast ratios (visual only); Wallet light mode re-captured after the change (covered by the test, not re-photographed).

## Task B — what I need before starting
The approved interactive **Golden Journey Workspace** reference (HTML or screenshots) is not in the repository. Please supply it (for example under `docs/references/`). From the code I can already say that Task B must handle: `OWNER` identification from real member roles, tracking-only / zero budgets, the existing delete-event flow and the Mock Prototype banner's truthfulness. I will read `trip_detail_page.dart` and the trip entities and report data limitations before building, without touching schema, API contracts or GroupBudget routing.

**Stopped at the human approval gate.** P3-FINAL-07 has not been started.
