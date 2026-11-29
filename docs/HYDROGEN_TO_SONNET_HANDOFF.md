# Budget&Buddy — Hydrogen to Claude Sonnet Context Handoff

**Date:** 2026-11-29  
**Workspace:** `d:\HCMUT\K261\dath-cnpm\ass\fe`  
**Current Stage:** Completed **P3-FINAL-00** (Lightweight Baseline Audit); ready for **P3-FINAL-01** upon human approval.

---

## 1. Project Context

- **Product & Frontend Stack:** Budget&Buddy personal/group finance application built in Flutter (Web/Mobile) using Provider state management (`AuthController`, `WalletController`, `TransactionController`, `BudgetController`, `TripController`, `NotificationController`), mock/API repositories (`--dart-define=USE_MOCK=true`), and custom static vector/shader painting (`CustomPainter` inside `RepaintBoundary`).
- **Approved Visual Identity:** **Cool Luminous Soft Glass** — icy blue-white atmospheric canvas, multi-stop aqua/pastel glass surfaces, deep emerald focal CTAs (`#0A5D4B`), neutral near-black primary ink (`#101B18`), slate metadata, tabular VND numerals (`AmountText`), and localized page-scoped chromatic atmospheres.
- **Shared Rendering Architecture:** P3.1 expanded `design_tokens.dart` and `luminous_surfaces.dart` with `BbAmbientAccent` (`aqua`, `lavender`, `pearl`, `aurora`), `BbCardMaterial` (`emeraldObsidian`, `lavenderTitanium`, `glacierPlatinum`, `savingsPearl`), `BbSurfaceVariant` (6 variants), `ContextualAuroraSurface`, and `FinancialCardSurface`. Zero runtime `BackdropFilter` and zero continuous decorative animations.
- **Repository & Working-Tree Status:** Local `main` branch currently has **no commits yet** (`fatal: your current branch 'main' does not have any commits yet`). All P1–P3.2 code changes, `docs/design/`, `docs/tasks/`, `docs/references/`, and tests sit in the working tree. **Do not reset or overwrite existing uncommitted work.**

---

## 2. Final Approved Design Decisions

The approved visual directions from Design Lab 05 (`docs/references/BudgetBuddy-Profile-Finance-Color-Review.html` with `variantChoice={profile:0,finance:0}`, `design=3`, `cardSize=72`) and `docs/design/PAGE_ATMOSPHERE_RECIPES.md` are **final**:

| Target Scope | Approved Direction | Key Visual / Interaction Requirements |
|---|---|---|
| **Home** | **Serene Aurora** | Aqua/silver canvas (`#F1F8FA → #E6F1F3 → #E7EFF6`) with restrained iris (`#D5C1ED6B`) + mint (`#B0DBD35C`) radial glows + subtle `.15` ribbon. Keep time-aware greeting (`BbTimePhaseScope`), responsive 2/3-col favorite actions, and analytics layout. |
| **Activity** | **Aqua Pearl** | Cool aqua-pearl canvas (`#F7FBFC → #E8F3F1 → #E7F1F7`) with subtle champagne/pearl (`#E9DFBE55`) + white (`#FFFFFFBE`) glows + `.15` ribbon. Preserve calibrated `LuminousSignatureCard` + 7-day `ActivitySignatureChart` + filters/history. |
| **Wallet** | **Design 3, Aurora Aqua** | Aurora Aqua canvas (`#EDF7F7 → #E7F0F7 → #F1ECF5`) + stage glows + `.32` ribbon. Remove enclosing total balance box (center total + wallet count pill directly on canvas; heading + `+ Thêm ví`). Replace vertical stack with **horizontal carousel**: `width = 0.72W`, `aspect = 1.66`, neighbor scale `0.84`, offset `±0.60w`, common horizontal centerline (`y`), selected z-above neighbors, `<=3` visible, real wallet content on neighbors (no ghost placeholders), arrows + dots + swipe + tap-neighbor + selection-by-ID. Selected panel: Transfer first, conditional Sync, Edit, Delete. **Preserve P3.2 `FinancialCardSurface` locked.** |
| **Profile** | **Sage Porcelain** | Sage-porcelain canvas (`#F7FAF9 → #EDF4F1 → #E7F1F3`) + `glow1`/`glow2` (`#A9D2C533` / `#E5DFC746`), no ribbon. Exact per-component overrides: `hero1→hero2` identity card, `insight1→insight2` Buddy Plus, `support` Financial Health, `utility` setting rows, `#D6EBE3` / `#0A5D4B` icons. |
| **Event** | **Golden Horizon** | Warm champagne-sage canvas (`#FAF8F1 → #EAF2EB → #E7F1F3`) + localized champagne/sage glows + `.15` ribbon. Light sage-aqua summary + real progress ring. Directional `90° #E0EEE8` cover image overlay blend (no hard vertical seam, no-cover tonal fallback). Warm pearl `surface3` settlement insight derived from real debt status. |
| **Personal Finance** | **Glacier Teal** | Cool glacier-teal canvas (`#F4F9FC → #E7F2F5 → #E7F1F7`) + `glow1`/`glow2` + `.15` ribbon. First KPI uses shared Signature aqua stops + subtle arcs; second KPI uses `kpi1→kpi2`; chart card uses neutral `insight1→insight2` (purple reserved for expense bar series only); savings uses `support`. |
| **Login** | **Preserve Approved** | Keep `LOGIN_PAGE_DESIGN.md` Luminous Financial Atmosphere composition untouched. |

### Explicitly Superseded Decisions (DO NOT RESTORE)
- Outdated Design Lab 04 Profile/Finance choices (**Lavender Pearl** or **Arctic Amethyst** pink/purple washes on Profile/Finance).
- Legacy dark-emerald `GoldenWaveCard` styling anywhere in the 6-page target scope (currently still present on `trips_page.dart` and `personal_finance_page.dart`).
- Previous **vertical** Wallet card stack (`WalletCardStack` vertical drag/fan) — superseded by Design 3 horizontal carousel in P3-FINAL-02, while keeping P3.2 `FinancialCardSurface` card materials untouched.
- Fake hardware/network decorations (e.g., `Icons.wifi_rounded` on wallets, fabricated card numbers/providers, placeholder ghost cards).

---

## 3. Current Implementation Status

| Work Item | Status | Verification Level | Notes |
|---|---|---|---|
| **P1–P2.4.4b** (Shell, Dock, Activity, Home, Login, Contrast) | Completed | Technically + Visually Verified + Human Approved | Preserve Home, Activity, Login, shell, and dock baselines. |
| **P3.1** (Shared Chromatic Material System) | Completed | Technically + Visually Verified + Human Approved | `BbAmbientAccent`, `BbCardMaterial`, `BbSurfaceVariant`, `ContextualAuroraSurface`, `FinancialCardSurface`, `MaterialSystemPreviewPage`. |
| **P3.2** (Premium Wallet Card Materials & Summary Migration) | Completed | Technically + Visually Verified (`flutter analyze` 0 issues, `149/149` tests pass, `/browser` across 4 viewports) + Awaiting final P3-FINAL-02 layout step | Upgraded `FinancialCardSurface` shaders (diagonal sweep, concentric orbital rings, `BbEmvChipGraphic`, `BbWalletOutlineSymbol`, `BbCardLeafWatermark`) and migrated `WalletCardStack` + `WalletsPage` summary. |
| **P3-FINAL-00** (Lightweight Baseline Audit) | **Completed** | Visually Verified at `390×844` (`/browser`) + Code Inspected | Read-only audit delivered; no code edits made. |
| **P3-FINAL-01** (Shared Page Atmosphere Config) | **Planned (Next Task)** | Not Started | Needs human approval to start. |
| **P3-FINAL-02 – P3-FINAL-07** | Planned | Not Started | Blocked sequentially on P3-FINAL-01 and respective human approval gates. |

**Approved Components That Must Not Be Modified Unnecessarily:**
- `FinancialCardSurface`, `BbFinancialCardSpec`, `BbEmvChipGraphic`, `BbWalletOutlineSymbol`, `BbCardLeafWatermark` (locked P3.2 card renderer).
- `login_page.dart` (approved Login), `floating_dock.dart` (approved capsule dock), `app_typography.dart` (production typography), and all domain entities, controllers, and API/mock repositories.

---

## 4. Technical Context

| Component / File | Role & Relationships |
|---|---|
| `lib/core/design/design_tokens.dart` | Single source of truth for `BbColors`, `BbMaterials`, `BbAmbientAccent`/`BbAmbientSpec`, `BbCardMaterial`/`BbFinancialCardSpec`, `BbSurfaceVariant`, `BbLayoutMetrics` (360/390/430/1280 gutters & preview cap `430dp`), `BbMotion` (`220ms Cubic(.2,.7,.2,1)`), `BbShadows`, `BbRadii`. |
| `lib/core/design/app_typography.dart` | Production typography (`BbTypography`), tabular figures, VND formatting compatibility. |
| `lib/core/widgets/luminous_surfaces.dart` | Shared static painters & surfaces: `BbCanvasShell` (`_BbCanvasShellScope` prevents nested framing; wraps `_CoolCanvasPainter`), `LuminousSignatureCard` (supports optional `BbAmbientAccent? ambientAccent`), `SupportingGlassSurface`, `UtilityGlassSurface`, `InsightSurface`, `ContextualAuroraSurface`, `FinancialCardSurface`, `BbLeafMark`, `BbUtilityCircleButton`. |
| `lib/core/widgets/material_system_preview_page.dart` | Dev showcase at `AppRoutes.materialPreview` (`/design-materials`), reachable via Home debug phase menu (`P3.1 Bảng chất liệu`, `kDebugMode` only). Ideal place to extend a dev-only atmosphere/recipe preview in P3-FINAL-01. |
| `lib/core/widgets/floating_dock.dart` | Shared capsule navigation dock + Assistant pill (`Trang chủ`, `Hoạt động`, `+`, `Cài đặt`, `Trợ lý`) constrained inside `BbCanvasShell`. |
| `lib/core/widgets/golden_wave_card.dart` | Obsolete dark-emerald + gold curve card. **Still used in `trips_page.dart:164` and `personal_finance_page.dart:364, 375`.** |
| `lib/features/dashboard/presentation/pages/dashboard_page.dart` | Home (`Serene Aurora` target); already uses `BbCanvasShell`, `LuminousSignatureCard`, `SupportingGlassSurface`, `InsightSurface`, `BbTimePhaseScope`. |
| `lib/features/transactions/presentation/pages/transactions_page.dart` | Activity (`Aqua Pearl` target); uses `BbCanvasShell`, `LuminousSignatureCard`, `ActivitySignatureChart`, `SupportingGlassSurface`. |
| `lib/features/wallets/presentation/pages/wallets_page.dart` & `lib/features/wallets/presentation/widgets/wallet_card_stack.dart` | Wallet (`Design 3, Aurora Aqua` target). `WalletsPage` watches `WalletController` (`loadWallets`, `createWallet`, `updateWallet`, `syncWallet`, `deleteWallet`, `transfer`). `WalletCardStack` maps wallets via `resolveWalletCardMaterial(wallet, index)` into `FinancialCardSurface`. Currently vertical fan; P3-FINAL-02 converts stack geometry to horizontal carousel while preserving `kMaxWalletStackCards = 8` and `FinancialCardSurface`. |
| `lib/features/auth/presentation/pages/profile_page.dart` | Profile (`Sage Porcelain` target); uses `BbCanvasShell`, `SupportingGlassSurface`, `ContextualAuroraSurface(lavender)` for Buddy Plus. |
| `lib/features/trips/presentation/pages/trips_page.dart` | Event (`Golden Horizon` target); currently uses `GoldenWaveCard` hero, split ~45% tinted-fill + photo cover cards with hard vertical seam, and lavender serrated settlement card. |
| `lib/features/finance/presentation/pages/personal_finance_page.dart` | Personal Finance (`Glacier Teal` target); currently uses 2 side-by-side `GoldenWaveCard` KPIs, lavender-tinted `Biến động thu / chi` chart container, and `SupportingGlassSurface` savings goal card. |
| `lib/app.dart` & `lib/core/constants/app_routes.dart` | Route wiring (`/wallets`, `/trips`, `/finance`, `/design-materials`, etc.) and `MultiProvider` setup. |

---

## 5. Existing Documentation and References

### Canonical Specifications (Source of Truth)
- `docs/design/PAGE_ATMOSPHERE_RECIPES.md` — **Normative 9-color matrix, radial bloom coordinates, ribbon geometry, Profile/Finance exact overrides, and Wallet Design 3 card/carousel specs.**
- `docs/design/PREMIUM_SOFT_GLASS_UI.md` — Global tokens, normative signature recipe, P2.4.2–P2.4.4 & P3.1 material system contracts.
- `docs/design/VISUAL_COMPOSITION_GUIDELINES.md` — Calibrated Activity geometry, responsive gutters (`360/390/430/1280`), typography, hierarchy, Wallet Design 3 carousel dimensions.
- `docs/design/PERFORMANCE_FIRST_VISUAL_RENDERING.md` — Static-layer consolidation, `RepaintBoundary` discipline, zero `BackdropFilter`, P2.5 latency budget & profiling rules.
- `docs/design/LOGIN_PAGE_DESIGN.md` — Locked Login visual spec.
- `docs/design/ANTIGRAVITY_TASK_CONTRACTS.md` & `docs/tasks/00_baseline.md` .. `07_performance-regression.md` — Task contracts and stop gates (`07` / `BROWSER_REVIEW_TEMPLATE.md` for review format).

### Canonical Visual References
- `docs/references/BudgetBuddy-Profile-Finance-Color-Review.html` — Design Lab 05 (source of `variantChoice={profile:0,finance:0}`, `design=3`, `cardSize=72`).
- `docs/references/bb-preview-home.png`, `bb-preview-activity.png`, `bb-preview-wallet.png`, `bb-preview-event.png`, `bb-review-profile-0.png`, `bb-review-finance-0.png` — Target screenshots for the 6 routes.
- `docs/references/BudgetBuddy-Activity-Calibrated-LuminousCard-v2.html` & `docs/references/LOGIN_REFERENCE.png` — Global Activity and Login masters.
- **Superseded:** Design Lab 04 Profile/Finance lavender/amethyst variants (`docs/references/BudgetBuddy-Wallet-Interactive-Concepts-v2.html` is superseded by Design Lab 05 Design 3 where they differ).

### Existing Test & Verification Artifacts
- `test/activity_luminous_test.dart` — Covers P1–P3.2 tokens, surfaces, Activity, Home, Login, and Wallet `FinancialCardSurface` migration (`149/149` total suite passing as of P3.2).
- `test/widget_test.dart` — Covers Auth, Demo navigation, `WalletCardStack` (including vertical drag test at line 438 that will need updating in P3-FINAL-02), and `WalletsPage` at `390dp`/`320dp`.
- P3-FINAL-00 `390×844` baseline screenshots in `C:\Users\Duy\.gemini\antigravity\brain\ff43040a-50a3-4aff-bd34-fbbd4f4e88ce` / subagent `d7a4585d-21fd-4647-8607-a5309540a518` `.system_generated\steps\{485,493,504,518,532,563}\media_0.png`.

---

## 6. Audit Findings and Validation Evidence

### Verified Baseline Findings (P3-FINAL-00, `390×844` at 100% zoom, DPR `1.25`)
- **Runtime health:** **0** console errors, **0** Flutter exceptions, **0** RenderFlex overflows across all 6 pages.
- **Static analysis & tests (verified at end of P3.2):** `flutter analyze` -> `No issues found!`; `flutter test` -> `149/149` passed (`All tests passed!`). *(Not re-run during read-only P3-FINAL-00.)*
- **Page discrepancies observed in live screenshots:**
  - *Home / Activity / Profile:* Currently share the single neutral cool canvas (`_CoolCanvasPainter`); Profile lacks `Sage Porcelain` component overrides and currently renders `ContextualAuroraSurface(lavender)` on Buddy Plus.
  - *Wallet:* Currently uses P3.2 vertical stack + enclosing `LuminousSignatureCard` balance card instead of Design 3 canvas-centered balance + horizontal carousel.
  - *Event (`trips_page.dart`):* Legacy dark `GoldenWaveCard` hero + hard vertical seam (~45% width) between left tint fill and right cover photo on `Đà Lạt tháng 12` / `Hà Nội thăm bạn bè` + lavender serrated settlement card.
  - *Personal Finance (`personal_finance_page.dart`):* Two side-by-side legacy dark `GoldenWaveCard` KPIs + lavender-washed `Biến động thu / chi` container.

### Shared Infrastructure Gaps
1. `BbCanvasShell` lacks a page-scoped `BbPageAtmosphere` / `BbPageRecipe` configuration (9-color array, custom radial light layers, bottom `#FFFFFFA0` veil, optional `.15` / Wallet `.32` static canvas ribbon).
2. `LuminousSignatureCard`, `SupportingGlassSurface`, and `InsightSurface` lack optional recipe/override parameters for Profile (`hero1/2`, `insight1/2`, `support`, `utility`) and Finance (`kpi1/2`, `insight1/2`, `support`).
3. `WalletCardStack` only supports vertical drag/stacking, not Design 3 horizontal carousel.

### Regression Risks & Performance Gaps
- **Risks:** Unintended default changes to Login/dark mode via `BbCanvasShell`; breaking `widget_test.dart` vertical drag test on `WalletCardStack` migration; division-by-zero or broken cover blending on `trips_page.dart` when `totalBudget == 0` or cover image fails/is absent; accidental purple wash in Finance non-expense surfaces.
- **Performance Evidence:** Static `RepaintBoundary` + `CustomPaint` with **0 `BackdropFilter`** and **0 idle animations** is verified. However, **quantitative P2.5 latency/frame-timing metrics (`p50`/`p95` `<50ms`, max `<=100ms`, Chrome DevTools Performance trace, memory/jank) are `NOT MEASURED`.**

---

## 7. Remaining Task Roadmap

| Task | Objective & Scope | Relevant Files | Dependencies | Key Acceptance & Stop Gate | Effort / Tools |
|---|---|---|---|---|---|
| **P3-FINAL-01** *(NEXT)* | **Shared page atmosphere configuration:** Extend P3.1 tokens/painters (`BbPageAtmosphere` / recipe mapping) with all 6 exact 9-color arrays, radial lights, static ribbons, and surface overrides. Keep default `BbCanvasShell` unchanged for existing/Login callers. Add unit/widget tests + dev-only material/atmosphere gallery. **No production page migration yet.** | `design_tokens.dart`, `luminous_surfaces.dart`, `material_system_preview_page.dart`, `activity_luminous_test.dart` | P3-FINAL-00 | All 6 recipe mappings + fallback tested; `flutter analyze` 0 issues; `/browser` gallery check at `360/390/430/1280`; **STOP for human approval**. | High · Editor, Terminal, `/browser` |
| **P3-FINAL-02** | **Wallet Design 3 Aurora Aqua:** Apply `Aurora Aqua` atmosphere; remove enclosing total card (center total + count pill on canvas; heading + `+ Thêm ví`); convert `WalletCardStack` to horizontal carousel (`0.72W`, `1.66`, `0.84` neighbor scale, `±0.60w`, same `y` centerline `<=1dp` delta, `<=3` visible, real neighbor content, arrows+dots+swipe+tap); Transfer-first panel. **Lock P3.2 `FinancialCardSurface`.** | `wallets_page.dart`, `wallet_card_stack.dart`, `widget_test.dart`, `activity_luminous_test.dart` | P3-FINAL-01 | Test 0/1/2/3/4/max wallets, long names, negative/large VND, add/edit/delete/transfer/sync, reduced motion; `/browser` 4 viewports; **STOP for human approval**. | High · Editor, Terminal, `/browser`, Chrome DevTools |
| **P3-FINAL-03** | **Home Serene Aurora & Activity Aqua Pearl:** Apply shared recipes to Home and Activity only. Preserve time-aware hero, grids, filters, `ActivitySignatureChart`, and semantic colors. | `dashboard_page.dart`, `transactions_page.dart`, `activity_luminous_test.dart` | P3-FINAL-01 | Separate before/after comparison per route; test filters/chips/sort/period/expansion; `/browser` 4 viewports; **STOP for human approval**. | Medium · Editor, Terminal, `/browser` |
| **P3-FINAL-04** | **Profile Sage Porcelain & Finance Glacier Teal:** Apply `Sage Porcelain` + exact component overrides to Profile; apply `Glacier Teal` to Finance replacing both `GoldenWaveCard` KPIs, neutralizing chart container (`insight1→insight2`, purple only on expense bars), preserving calculations/period toggles/goals. | `profile_page.dart`, `personal_finance_page.dart`, `activity_luminous_test.dart` | P3-FINAL-01 | Visual parity with `bb-review-profile-0.png` & `bb-review-finance-0.png` (no purple wash); test periods/goals/edit; `/browser` 4 viewports; **STOP for human approval**. | High · Editor, Terminal, `/browser` |
| **P3-FINAL-05** | **Event Golden Horizon:** Apply `Golden Horizon` canvas + champagne glows; replace `GoldenWaveCard` hero with light sage-aqua summary + ring; blend cover images with `90° #E0EEE8` directional fade (no seam, fallback without image); warm pearl `surface3` real settlement insight. | `trips_page.dart` (+ `trip_detail_page.dart` if needed), `activity_luminous_test.dart` | P3-FINAL-01 | Test empty/populated, cover/no-cover/error, overspent, `totalBudget == 0`; `/browser` 4 viewports; **STOP for human approval**. | High · Editor, Terminal, `/browser` |
| **P3-FINAL-06** | **Independent visual & functional verification:** Read-only audit across all 6 routes vs Design Lab 05 (`360/390/430/1280`, scroll, dark mode, text scaling, keyboard, interactions). | Read-only across repo | P3-FINAL-02..05 | Return PASS/PARTIAL PASS/FAIL per route; **STOP for human approval**. | High · `/browser`, Terminal, Git (read-only) |
| **P3-FINAL-07** | **Performance regression & targeted remediation:** Measure profile/release traces against P2.5 targets (`p95 <50ms`, `max <=100ms`, >=30 samples where feasible), inspect repaint isolation & image decoding, fix only measured bottlenecks. | Profiled hotspots only | P3-FINAL-06 | Record device/browser/build/DPR/p50/p95/max traces; re-verify tests + `/browser`; **STOP for final approval**. | High · Terminal, Chrome/Flutter DevTools, `/browser` |

---

## 8. Non-negotiable Constraints

- **Preserve untouched:** Approved `Login`, locked P3.2 `FinancialCardSurface` materials, `BbTypography`, `BbCanvasShell` responsive framing (`360/390/430/1280`), `FloatingDock`, business logic, financial calculations, API/mock contracts, and existing dark mode behavior.
- **Reuse P3.1/P3.2 infrastructure:** Do **not** create parallel color systems or duplicate card/surface renderers.
- **Performance-first rendering:** Zero runtime `BackdropFilter`, zero continuous idle decorative animations, isolate static painters in `RepaintBoundary`.
- **Latency targets:** P95 input-to-first-visible-feedback `<50 ms`; max observed representative local interaction latency `<=100 ms`. **Never claim latency compliance without measured profile/release instrumentation.**

---

## 9. Sonnet Startup Instructions

Copy-paste the prompt below to start Claude Sonnet cleanly:

```text
You are continuing the Budget&Buddy Flutter light-mode visual migration in `d:\HCMUT\K261\dath-cnpm\ass\fe`.

First, read ONLY:
1. `docs/HYDROGEN_TO_SONNET_HANDOFF.md` (full state, audit evidence, and roadmap)
2. `docs/design/PAGE_ATMOSPHERE_RECIPES.md`
3. `docs/tasks/01_shared-page-atmosphere-configuration.md` (your immediate task: P3-FINAL-01)

Rules for this session:
- Inspect the current working tree (`git status`) before editing; do NOT reset or revert uncommitted work.
- Do NOT repeat P3-FINAL-00 audits or re-read unrelated repository files.
- Reuse existing `design_tokens.dart` and `luminous_surfaces.dart` infrastructure; preserve Login, locked P3.2 `FinancialCardSurface`, typography, responsive shell, and dark mode.
- Execute ONLY **P3-FINAL-01 (Shared page atmosphere configuration)** — implement the 6 page recipes, radial glows, static ribbons, surface overrides, dev preview gallery check, and focused unit/widget tests without migrating production routes yet.
- Verify with `flutter analyze`, `flutter test`, and `/browser` at 360x800, 390x844, 430x932, and 1280x800 (100% zoom), then STOP at the human approval gate before P3-FINAL-02.
```

