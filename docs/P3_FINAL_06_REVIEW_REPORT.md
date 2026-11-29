# Budget&Buddy — P3-FINAL-06 Independent Verification Report

**Date:** 2026-11-29 · **Branch / commit reviewed:** `refactor/duy/theme` @ `15fd786` (working tree: only the untracked handoff doc and `docs/screenshots/`; **no application source was modified**).
**Evidence folder:** `docs/screenshots/p3-final-06/` (56 PNGs, filenames are descriptive; the numeric prefix is capture order).

## 1. Verdict

**PARTIAL.** Light mode: all six pages match the approved Lab 05 recipes and I found no P0. One **P1 regression** exists in **dark mode on Wallet** (the total balance and the "Ví của bạn" heading are unreadable). Several P2/P3 items are listed below. A bounded **P3-FINAL-06A** is recommended before P3-FINAL-07.

| Route | Light mode | Dark mode (vs. pre-migration baseline) | Verdict |
|---|---|---|---|
| Home — Serene Aurora | Matches Lab 05 | Same as baseline (pre-existing issue) | PASS |
| Activity — Aqua Pearl | Matches Lab 05 · P2 (control-rail band) | Not compared to baseline (spot check only) | PASS (minor) |
| Wallet — Design 3 | Matches Lab 05 | **New regression (P1)** | PARTIAL |
| Profile — Sage Porcelain | Matches Lab 05, no lavender wash | Same as baseline (pre-existing issue) | PASS |
| Event — Golden Horizon | Matches Lab 05 · P2 (cover seam) | Same as baseline for headings (pre-existing) | PASS (minor) |
| Personal Finance — Glacier Teal | Matches Lab 05 · P3 (no dock) | Not compared to baseline | PASS |

## 2. What I actually did (method and limits)

| Item | Detail |
|---|---|
| Static checks | `flutter analyze`: **No issues found** (52 s). `flutter test` (full suite, once): **199/199 passed**. |
| App under test | Release web build with `--dart-define=USE_MOCK=true` (built **outside the repo**, in a scratch folder). It uses **demo mock data only**; the live backend on :8081 was not touched. |
| Reference | `docs/references/BudgetBuddy-Profile-Finance-Color-Review.html`, served over a temporary local HTTP server, same 390×844 iframe, lab sidebar hidden. Reference data differs from mock data, so I compared composition, materials and hierarchy, not pixels. |
| Viewport proof | Each iframe was resized in place and I read back `contentWindow.innerWidth/innerHeight`: 360×800, 390×844, 430×932, 1280×800 all confirmed, DPR 1.25. |
| Visual scale caveat | The browser window was only 735–791 px tall, so the iframe was shown with a CSS `scale(0.85–0.93)` to fit. Layout viewport is exact; screenshots are scaled crops, so **no numeric pixel diff exists**. |
| Dark-mode baseline | I extracted the pre-migration commit `ba2e141` with `git archive` into a scratch folder and built it the same way, to separate pre-existing dark-mode problems from new ones. |
| Console | Reloaded with tracking on: only Flutter bootstrap `DEBUG` lines, **no errors or warnings** through login → demo → navigation. |

## 3. Six-page visual verification matrix (390×844)

| Page | Atmosphere / gradient | Ribbons & arcs | Material depth & hierarchy | Typography / spacing | Dock | Result |
|---|---|---|---|---|---|---|
| Home | Cool aqua canvas with lavender top-right bloom matches Lab 05 | Soft ribbon visible in hero, natural | Hero is aqua→pale lavender; **lavender is lighter than the reference**, so the "excess lavender" deferred item looks resolved | Greeting + two-column shortcuts per P2.4.3 | Shared dock, aligned | PASS |
| Activity | Aqua Pearl with champagne tint right | Subtle arcs on summary card | Summary card keeps calibrated luminous look; chart purple line and red/green semantics preserved | Search/filter/chips match reference structure | Shared dock | PASS · P2-3 |
| Wallet | Aurora Aqua + lavender, ribbon prominent | Ribbon sweep comparable to reference | Selected card centered (card x 47–285 of 331 → centre 166 = canvas centre); both neighbours show real content at reduced scale; amount centred without card; count pill + Add; panel order Transfer · Sync · Edit · Delete | Matches Design 3 structure | Shared dock | PASS (light) |
| Profile | Sage/porcelain, no pink/purple dominance | n/a (no ribbon by spec) | Hero, Buddy Plus, health, utility rows clearly separated and tonal | Matches | Shared dock | PASS |
| Event | Warm golden bloom top-right, cool bloom left | Shared ribbon | Light overview + real progress ring; warm-pearl settlement card; no Golden Wave | Ring legible at 0 % | Shared dock, scroll clearance verified | PASS · P2-2 |
| Personal Finance | Glacier teal, neutral chart card | Two arcs on first KPI | KPI 1 (signature) vs KPI 2 (cooler) clearly different; purple only on expense series | Matches | **No dock** (pushed route) | PASS · P3-1 |

## 4. Deferred-item disposition

| Deferred item | Disposition |
|---|---|
| Home hero lavender tint | Resolved visually (lighter than reference). |
| Home aqua material / ribbon | Acceptable; ribbon is natural. Geometry not numerically verified. |
| Time-dependent greeting | Only the evening state ("Chào buổi tối") was seen. Other times **unverified in browser** (a `time_adaptive_landscape_test` exists). |
| Activity luminous card, semantics, rail | Preserved. Rail integration: see P2-3. |
| Wallet vs. approved Design 3, centerline, neighbours, delete, capacity | Verified in browser (centerline, neighbours, arrows, delete dialog → Cancel keeps wallet and 3/8). **Capacity cap (8) verified by code and test only** (`wallets_page.dart:59`, `wallet_carousel_test.dart:421`), not by adding wallets. |
| Profile surface separation, no lavender | Verified. |
| Finance KPI distinction, neutral chart, semantic colours | Verified. |
| Event illumination, seam, ring, warm-pearl, dock | Verified except: cover seam, see P2-2; settlement panel only seen in the "all balanced" state, so the **debt-owed / debt-due states are unverified**. |
| Navigation back-stack | Unchanged known trade-off. Dock tab navigation works from Wallet and Event; Back behaviour not re-tested. |
| First-load blank screen | **Not reproduced.** The only blank I saw was my own harness serving the app at the wrong `<base href>`; a correct fresh load booted in under 8 s with no console errors. Still worth one cold-start check in P3-FINAL-07. |
| Backend wallet capacity | **Unverified** (frontend-only check; not tested against the backend to avoid touching real data). |

## 5. Responsive verification matrix

Pass = no visible clipping, no content cut at the right edge, dock inside the column, bottom content clears the dock. Release builds do **not** paint RenderFlex overflow stripes, so overflow was judged visually plus the existing tests.

| Page | 360×800 | 390×844 | 430×932 | 1280×800 |
|---|---|---|---|---|
| Home | OK | OK (scroll end clears dock) | OK · weekly chart labels collide (P2-4, pre-existing) | OK, centred 430 column |
| Activity | OK (chip rail scrolls) | OK | OK | OK · rail band visible (P2-3) |
| Wallet | OK | OK | OK | OK |
| Profile | OK | OK (scroll end clears dock) | OK | OK |
| Event | OK (scroll end clears dock) · label wraps (P3-2) | OK | OK | OK |
| Personal Finance | OK | OK | OK | OK |

Not covered: 360×600 short viewport (covered by the 05A report), long financial values in the browser (covered by `wallet_carousel_test` at 320 dp with 13-digit balance and 1.6× text, passing).

## 6. Cross-page regression results

| Area | Result |
|---|---|
| Login | `login_page.dart` is not in the diff; rendered page matches `LOGIN_REFERENCE.png`. |
| Manual expense entry | Opens from the "+" sheet, form renders correctly, default cool canvas (no recipe leak). |
| Add-expense sheet / Buddy assistant | Render correctly; Buddy chat unchanged. |
| Unmigrated routes | Budgets, notifications, categories, templates, record-expense are not in the diff. |
| Recipe leakage between tabs/routes | None seen: Home → Activity → Profile each switched atmosphere cleanly; pushed routes use their own recipe. |
| Default fallback | Covered by `page_atmosphere_test` (null recipe keeps default painter and surfaces); manual entry shows the default look in browser. |
| BackdropFilter | None added (grep and test). |
| Golden Wave in the six pages | None; the class is still used only elsewhere (`golden_wave_card.dart`; a comment in `personal_finance_page.dart:360` is stale text only). |

## 7. Accessibility and dark mode

| Topic | Finding | Status |
|---|---|---|
| Dark mode, Wallet | Header total and "Ví của bạn" use fixed dark ink on the dark canvas → unreadable. Baseline showed the total inside a card. | **New (P1-1)** |
| Dark mode, Home / Profile / Event / Finance | Section titles and several Profile row titles are dark-on-dark. Home, Profile and Event are **identical in the baseline** (shared typography with no dark variant). | Pre-existing (P2-5) |
| Dark mode, recipe surfaces | Light recipe cards stay bright in dark mode by design (tests: "dark mode ignores recipe"). Cards are readable; the inconsistency is a design limit, not new. | Pre-existing/by design |
| Text scaling | **Not verifiable in the release web build** without code changes. Test-only evidence: Wallet at 1.6× / 320 dp, Activity at 1.35×. Home, Profile, Event, Finance have **no** scaling test. | Unverified |
| Reduced motion | Wallet deck honours `disableAnimations` (code + test); the dock does too. Not exercised in the browser. | Partly verified |
| Contrast | Judged **visually only**, not measured. Light-mode text looked readable everywhere. | Visual only |
| Destructive actions | Delete dialog ("Xóa ví?") readable in light mode; terracotta "Xóa" and "Đăng xuất" readable. Dark-mode dialog not tested. | Light only |
| Financial semantics | Expense red / income green / purple expense series consistent across Home, Activity, Finance. | OK |

## 8. Functional smoke tests

All passed in the browser (mock data): Home period toggle (Tháng/Tuần) and shortcuts (Ví, Sự kiện); Activity search "grab" and row expansion; Wallet next-arrow, delete dialog and Cancel; Profile via dock; Event → dock "+" (opens sheet) and dock Cài đặt (lands on Profile); Finance via Home chart link; Home ↔ Activity ↔ Profile via dock. Not clicked: Activity filter popup, Finance Tháng/Tuần toggle, Event "Tạo sự kiện", settlement scrolling in a debt state.

## 9. Prioritised defects

| ID | Pri | Page / component | Expected | Actual | Evidence | Minimal fix |
|---|---|---|---|---|---|---|
| P1-1 | **P1** | Wallet header (dark mode) | Total balance and section title readable, as in baseline | `BbColors.brand` is fixed (`wallets_page.dart:486`); the Design 3 header sits on the canvas, so in dark mode the amount is dark on dark. "Ví của bạn" (`sectionTitle`, line 532) likewise. | `55-prod-dark-wallet-REGRESSION.png` vs `66-baseline-dark-wallet.png` | Use brightness-aware colours (`BbColors.heroAmountOn`, `primaryTextOn`) for the Wallet header amount, label and section title only. |
| P2-2 | P2 | Event card cover (2nd card, low-contrast photo) | Cover blends with no hard seam | A faint vertical tonal step where the image starts (~⅓ of card width) on the pale pink Hà Nội cover; not visible on the Đà Lạt cover. | `11-prod-event-cover-seam-zoom.png`, `21-…`, `22-…` | Extend the left-side solid overlay stop or feather the image's left edge. |
| P2-3 | P2 | Activity sticky control rail | Search / filters blend into the canvas | The rail paints as a slightly lighter band with hard top and bottom edges (390 and 1280). | `04`, `32-prod-activity-1280x800-rail-band.png` | Reduce rail fill alpha or add a soft fade at its edges. |
| P2-4 | P2 (pre-existing) | Home weekly chart at 430 | Readable x-axis labels | "Tuần 1Tuần 2…" run together. Label code (`dashboard_page.dart:377`) is unchanged by the migration. | `44-prod-home-430-weekly-label-collision.png` | Shorten to "T1…T5" when the plot is narrow. |
| P2-5 | P2 (pre-existing) | Dark mode, section titles (Home, Event, Finance, Profile rows) | Readable | Dark ink on dark canvas. Same in baseline for Home, Profile, Event. | `54`, `56`, `58`, `61` vs `63`, `65`, `68` | Out of scope for this migration; track as a separate dark-mode task. |
| P3-1 | P3 | Personal Finance | Lab 05 shows a dock | No dock on this pushed route. No recorded decision requires one. | `15-prod-finance-390.png` | Needs a human decision; no change by default. |
| P3-2 | P3 | Event summary label at 360/390 | One-line label as in reference | "Ngân sách sự kiện đang mở" wraps and the status badge sits beside it (already known). | `10`, `21` | Optional: shorten label or move the badge below. |
| P3-3 | P3 | Wallet/Event interaction transitions | Honour reduced motion | Wallet deck does; Event settle-chip `AnimatedContainer` (`trips_page.dart:610`) does not (tiny effect). | code | Optional. |

## 10. Recommended P3-FINAL-06A scope (bounded, if approved)

1. **Required:** P1-1, a brightness-aware Wallet header only (about 3 text styles in `wallets_page.dart`), plus one dark-mode widget test asserting the header text contrast against the dark canvas.
2. **Optional (visual polish):** P2-2 cover seam and P2-3 rail edge.
3. **Do not include:** P2-4, P2-5 (pre-existing), the Finance dock (needs a decision) and any redesign of approved components.

## 11. Readiness for P3-FINAL-07

Light-mode visual migration is ready for performance benchmarking. I recommend **doing 06A first** because the P1 touches the Wallet header that the benchmark will also exercise; if you prefer to start 07 immediately, the P1 does not affect rendering cost. Please also note for 07: cold-start check on a clean browser profile, and a 4× wallet-count run (the cap is 8).

## 12. Unverified items (not reported as passed)

Numeric colour/pixel parity; ribbon/arc geometry (visual match only); text scaling beyond existing tests; WCAG contrast measurement; time-of-day Home variants; Event debt states; wallet cap and backend rejection; Activity filter popup; Finance period toggle; dark-mode dialogs; short viewport 360×600; Back behaviour after dock navigation; Activity v2 and Wallet-Concepts-v2 HTML (only Lab 05 was rendered).

**Stopped at the human approval gate.** P3-FINAL-06A and P3-FINAL-07 have not been started.
