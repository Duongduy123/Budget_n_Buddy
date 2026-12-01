# Budget&Buddy — Performance-First Visual Rendering

> **Budget&Buddy | Approved six-page light-mode direction | 2026-11-29**
> Source precedence: `references/BudgetBuddy-Profile-Finance-Color-Review.html` (Design Lab 05, approved selections in `PAGE_ATMOSPHERE_RECIPES.md`) owns the six page-specific appearances. `references/BudgetBuddy-Activity-Calibrated-LuminousCard-v2.html` remains the calibrated baseline for shared geometry, semantic tokens and visual material primitives, not the final color recipe for every page. `LOGIN_PAGE_DESIGN.md` and the approved production Login checkpoint own Login. Existing production business logic, data, accessibility, approved fonts, routing and responsive shell take precedence over demo implementations. The prototype is a visual/interaction reference, never a data or API contract. Use `PAGE_ATMOSPHERE_RECIPES.md` for exact selected recipes and page exceptions; do not copy non-selected alternatives. Preserve dark mode independently. No new art direction without approval.

## Budget&Buddy rendering contract (normative)

Use the approved Activity HTML as evidence of the intended lightweight rendering pattern. It uses CSS gradients plus a static SVG ribbon background, localized edge/shadow, a size-aware SVG chart, and independent foreground. It does **not** use backdrop blur. Maintain this default across Flutter mobile/web. Preserve the shared material primitives in `PREMIUM_SOFT_GLASS_UI.md` and selected recipes in `PAGE_ATMOSPHERE_RECIPES.md`; do not simplify it into a flat pastel fill merely to reduce layer count.

### Reference-to-production mapping

| Approved prototype technique | Flutter production equivalent / rule |
|---|---|
| Static canvas and signature gradients + SVG ribbons | Shared theme and immutable surface style; `BoxDecoration` plus a simple `CustomPainter` or bundled vector where needed; no live backdrop sampling |
| Isolated summary stacking context, clipped `.surface`, external shadow | Paint shadow outside clip, clip decoration to 22-radius shape, keep foreground separate; avoid blanket saveLayer |
| Chart generated from measured W/H; cache `[vals,W,H]` | `LayoutBuilder`/size-aware painter; cache aggregation and geometry keyed by data, time range, size and relevant style; preserve circular markers |
| `filterKey` / `filterCache` | Memoized derived state by actual search/filter/sort/data revision; invalidate on mutations; reuse existing state management |
| `summaryRows`, `typeKey`, `tagKey`, `journalKey` | Targeted state subscriptions; stable item keys; don't rebuild page shell when filter or bookmark changes |
| Collapsed groups render only expanded entries | Lazy/sliver list, expanded group subtree on demand; paginate production history if API supports it |
| Passive scroll listener, rAF coalescing and 155/80 hysteresis | One scroll listener/controller; update compact state only on threshold crossing, avoid per-frame setState; 155/80 are Activity prototype thresholds, not mandatory on every page |
| Resize recomputes chart; reduced-motion CSS | Recompute on meaningful constraints change; respect platform reduced motion; no continuous ambient animation |
| 220ms cubic-bezier(.2,.7,.2,1) | Shared motion token, Flutter `Cubic(.2,.7,.2,1)`; short interaction feedback; no ambient tickers |

The prototype's cache keys assume static demo data, and its journal replaces markup when state changes. Do not blindly port this behavior into production: include data revisions, preserve row identity/focus/scroll, use bounded cache lifetime and lazy list construction. For resize, coalesce repeated work if profiling shows layout thrashing. No unnecessary new rendering engine, adaptive-quality framework or dependency. Keep category and transaction state in existing app-level/business architecture; do not introduce hardcoded sample IDs or duplicate backend rules.

### Project-specific verification

- Before touching an approved component, record baseline viewport screenshot(s) and interaction profile. Compare at 360×800, 390×844, 430×932 and representative text enlargement. Keep equivalent data and device conditions; screenshot acceptance is independent of benchmark acceptance.
- Profile Activity scrolling (collapsed and expanded groups, long histories), typing/search, filter/sort, date menu, bookmark, chart resize/update, navigation; Dashboard/Budgets/Trips equivalent data refresh and scroll. Validate no stale caches, no incorrect amount or date range, no overflow or lost focus.
- For Flutter use target profile builds and supported tooling, then release deployment checks. On web use browser performance traces; separate startup/download, network and parsing from frame work. Aim for 60 Hz smooth interactions (~16.67 ms frame interval), report actual device, build, sample conditions, p50/p95 frame timing or available jank metrics, and memory behavior. These are targets, not measured results.
- Preserve material fidelity first by removing waste, then consolidating static drawing, then replacing expensive effects with equivalent cheaper ones. Reduce nonessential decoration only when profiling demonstrates need and report visual trade-offs. No permanent quality downgrade without approval.


---

## Interaction performance budget (P2.5 target; not yet measured)

For representative local interactions on documented target devices and production-like builds, target p95 input-to-first-visible-feedback <50 ms and maximum observed latency <=100 ms in the agreed test sample. This is an internal acceptance target, not a universal device guarantee. Measure cold and warm interactions separately; report count, p50, p95, maximum, build mode, device/browser, renderer, viewport, DPR and data state. Use sufficient repeated samples (prefer at least 30 per interaction/state; larger samples for reliable tail estimates). Do not report screenshot observations, event-handler duration or a scheduled frame callback as measured presentation latency. Use browser performance traces/presentation evidence or supported native frame instrumentation, reporting any proxy and its limitations. If accurate measurement is unavailable, mark the criterion unverified.

Separate input feedback, first meaningful content, animation completion, network/async completion and startup. Show immediate pressed/loading feedback for network-bound actions without falsely marking them successful. Preserve the shared 220 ms default motion token; feedback must begin promptly, not wait for an animation to finish. Use no blocking entrance animation for Login. For static decoration use no idle tickers; isolate form changes from decorative paint where profiling justifies it. Keep keyboard focus, text input and validation responsive.

Use profile/release builds for measurements and Chrome DevTools Performance for web; native Flutter DevTools where supported. Compare against equivalent baseline. Measure dock navigation, dialogs, filters, dropdowns, chart updates, form typing/password visibility and scroll. Confirm the P2.5 baseline exists before migration; if missing, collect it before changing renderers. P3 final validation compares equivalent baselines and final implementation. Do not expand visual tasks into speculative performance refactoring. Preserve approved visual quality and existing authentication/data behavior. No PASS claim without measured evidence.

## Supporting engineering and design principles

## 1. Objective

Act as a senior UI engineer with strong visual design and rendering-performance expertise. Build or refine interfaces that combine premium visual quality, layered surfaces, harmonious colors, soft lighting, and responsive interactions.

Treat visual quality and performance as simultaneous acceptance criteria. Do not sacrifice either unnecessarily. A visually rich interface should not require an unnecessarily expensive rendering pipeline.

This document complements the project's visual style guidelines (such as Premium Soft Glass UI), design tokens, and page specifications. Preserve approved layouts, brand identity, accessibility, business logic, navigation, and data accuracy. Adapt implementation to the existing framework and architecture.

## 2. Distinguish Visual Layers from Rendering Layers

A visual layer is a design concept, not a requirement to create an independent GPU compositing layer, widget, DOM element, texture, or offscreen buffer.

For important surfaces, consider the following conceptual back-to-front composition:

| Visual layer | Purpose | Preferred implementation |
|---|---|---|
| Ambient shadow | Soft separation from the page | Restrained tinted shadow |
| Base surface | Material and tonal depth | Multi-stop linear gradient or suitable solid tone |
| Ambient lighting | Localized soft illumination | Static radial gradient |
| Decorative geometry | Subtle material character | Simple translucent shapes |
| Contextual graphics | Charts or informative background patterns | Efficient vector drawing with direct alpha colors |
| Surface highlight | Delicate edge definition | Thin translucent border or localized highlight |
| Foreground content | Text, icons, values and controls | Accessible, independently interactive components |

Use only the layers that contribute meaningful visual value. Combine compatible static effects into a shared rendering pass where practical. Keep independently adjustable style parameters without requiring independent compositing surfaces.

Reserve richer treatments for primary focal points; supporting cards, controls and repeated list rows should use simpler surfaces. Do not make every element look elevated or translucent.

## 3. Harmonious Color and Material Composition

- Use semantic color tokens and tonal variations rather than unrelated hardcoded colors.
- Create depth using small, deliberate differences in hue, saturation, brightness and alpha.
- Prefer smooth multi-stop gradients with related colors; avoid abrupt transitions, muddy blends and oversaturated highlights.
- Establish a consistent virtual light direction. Use localized radial highlights and soft transitions into darker regions.
- Prefer simulated glass using gradients, alpha colors, edge highlights and tinted shadows over live backdrop blur when visually equivalent.
- Keep decorative graphics subordinate to foreground information. Validate contrast against the final composited background, not just individual color tokens.
- Maintain readable typography, stable numerical alignment and a consistent spacing rhythm. Use tabular numerals when supported and useful.
- Do not flatten the design simply to reduce widget count. Preserve the intended tonal depth and material character.

## 4. Rendering Architecture

Separate content according to its update frequency:

1. **Static surface:** gradients, lighting, decorative geometry, borders and shadows. Update only when relevant style, theme or dimensions change.
2. **Data-driven graphics:** charts and contextual visualizations. Update when their data, scale, relevant style or dimensions change.
3. **Interactive foreground:** text, controls, selection and state feedback. Scope updates to the smallest appropriate subtree.

Keep decorative layers non-interactive and excluded from accessibility semantics unless they communicate meaningful information. Preserve correct clipping, stacking order and hit testing.

Avoid unnecessary layout passes, full-page rebuilds, repaints, offscreen buffers, overdraw and large overlapping translucent surfaces. Do not assume that reducing widget count automatically reduces GPU cost. Measure the actual bottleneck.

Cache expensive reusable resources only when measurements justify the memory trade-off. Invalidate caches correctly for relevant data, style, size and device-pixel-ratio changes. Avoid unbounded caches and duplicating large textures.

## 5. Efficient Effects and Motion

Prefer direct alpha colors over group opacity when the visual result is equivalent. Group opacity and per-primitive alpha can differ when shapes overlap; preserve correct compositing.

Prefer simple gradients and vector shapes over expensive filters. Limit shadow count, blur radius and affected area. Avoid unnecessary nested clipping, complex masks, blend modes and offscreen rendering.

Use real backdrop blur only when it provides an essential visual benefit. Restrict its bounds and avoid animating blur strength or applying it repeatedly to scrolling items.

Keep ambient lighting and decorative effects static by default. Use short, purposeful transitions (typically 180–300 ms) for selection, navigation, expansion and state changes. Avoid continuous decorative animation, layout thrashing and unnecessary animation controllers. Respect reduced-motion preferences.

## 6. Data Visualization and Large Content

- Integrate background charts with the surrounding surface using restrained alpha, gradient-filled bars and subtle area fills.
- Preserve actual values, dates, missing-data semantics and relative scale. Never fabricate or smooth data in a misleading way for visual appeal.
- Recompute aggregation and chart geometry only when relevant inputs change; keep expensive processing outside hot rendering paths.
- Use lazy list rendering or virtualization for long histories and repeated content. Use pagination or incremental fetching when appropriate; rendering laziness alone does not reduce network or data-memory costs.
- Preserve scroll position, stable item identity and responsive input while data updates.
- Keep initial loading and network latency separate from rendering performance; avoid blocking usable content on optional decoration or noncritical data.

## 7. Flutter Implementation Guidance

Apply this section when the target is Flutter (mobile, desktop or web). For other frameworks, use equivalent rendering and profiling primitives.

- Use `BoxDecoration`, `LinearGradient`, `RadialGradient`, direct alpha colors and simple borders for standard surfaces.
- Use `Stack` and `Positioned` when layering is useful, but do not create unnecessary nested stacks merely to represent conceptual layers.
- Consider `CustomPainter` for compatible specialized drawing operations. It is not inherently faster than ordinary widgets; choose it based on complexity and profiling.
- Implement `shouldRepaint` to reflect all paint-relevant changes. A false result does not guarantee that painting will never occur. For animation-driven painting, consider a repaint `Listenable` where appropriate to avoid unnecessary build and layout work.
- Use `RepaintBoundary` selectively to isolate regions with different repaint frequencies. Validate the benefit; extra boundaries can increase compositing and memory costs.
- Prefer direct alpha colors (for example, `color.withValues(alpha: 0.3)` where supported) to unnecessary `Opacity` wrappers. Use group opacity only when needed for correct appearance.
- Prefer simple clipping such as `ClipRRect` when required. Avoid `Clip.antiAliasWithSaveLayer` unless necessary for visual correctness. Keep external shadows outside the content clip.
- Use `IgnorePointer` for decorative overlays and preserve semantics for meaningful content.
- Restrict `BackdropFilter` to small, justified regions; avoid repeated live blur in lists.
- Use immutable style objects, reusable components and `const` widgets where applicable. Scope state subscriptions and avoid expensive work inside `build` or `paint`.
- Use `ListView.builder`, `SliverList` or equivalent lazy layouts for long lists; avoid eagerly building an entire history inside a `Column`.
- Preserve responsive constraints; do not globally scale down the interface to fit smaller screens.
- Profile the actual target renderer and deployment platform. Desktop results alone are insufficient evidence for web or lower-end mobile performance.

## 8. Optimization Order

When a performance issue is observed, optimize in this order:

1. Identify the bottleneck using profiling rather than guessing.
2. Eliminate unnecessary computation, rebuilds, layout and repaint work.
3. Separate static and dynamic update paths.
4. Consolidate compatible visual effects and reduce unnecessary compositing or overdraw.
5. Replace expensive effects with visually equivalent, cheaper alternatives.
6. Simplify nonessential decoration only if the previous steps are insufficient.
7. Consider adaptive quality or a reduced-effects mode only when supported by measured device limitations. Preserve layout, contrast, data and interactions in every mode.

Do not introduce a complex adaptive rendering framework, caching system or new dependency without a demonstrated need.

## 9. Visual and Performance Validation

Capture a baseline before substantial changes whenever possible. Compare before and after under equivalent viewport, device, data and interaction conditions.

Use a profile build and appropriate profiling tools (Flutter DevTools for supported targets; browser performance tooling for Flutter Web). Validate production behavior with a release build. Use representative lower-performance hardware where available.

Test initial loading, navigation, scrolling through long lists, filter changes, chart updates and repeated interactions. Measure frame timing, jank, CPU/GPU work where observable, memory growth and responsiveness. Distinguish rendering bottlenecks from network, parsing and business-logic latency.

Target smooth interactions at the representative display refresh rate. At 60 Hz, the frame interval is approximately 16.67 ms; at 120 Hz, approximately 8.33 ms. Account for the rendering pipeline and platform-specific measurements rather than treating these as a universal end-to-end latency guarantee.

Inspect rendered screenshots at consistent viewport sizes. Verify tonal harmony, material depth, foreground contrast, spacing, clipping, responsive behavior and visual stability. Check accessibility, including text scaling, keyboard interaction where applicable and reduced motion.

If a target cannot be tested, explicitly report the limitation. Do not claim measured speedups, frame rates or visual parity without evidence.

## 10. Execution Workflow and Acceptance Criteria

Follow this workflow: **Inspect → Establish baseline → Design → Implement → Render → Profile → Refine → Verify**.

Select implementation techniques appropriate to the existing codebase; do not mechanically apply every recommendation. Preserve business logic and approved layout unless the task explicitly authorizes changes.

Acceptance criteria:

- The interface retains intentional visual depth, harmonious tonal transitions, soft lighting and clear hierarchy.
- Important surfaces look layered without unnecessary GPU compositing or decorative complexity.
- Text, numbers and controls remain readable, stable and accessible.
- Data-driven updates do not unnecessarily invalidate unrelated static effects.
- Long lists and frequent interactions remain responsive under representative test conditions.
- Existing functionality, data accuracy and navigation are preserved.
- Visual and performance checks are supported by actual screenshots and profiling evidence where available.

Report a concise summary of changes, rendering strategy, measured before/after results, visual verification, remaining limitations and any trade-offs. If profiling or screenshot capture is unavailable, state that explicitly and provide reproducible verification steps.

**Final principle:** Maximize perceived visual richness per unit of rendering cost. Optimize the implementation, not away the design.


## P3 final rendering and performance contract

- Store approved atmosphere recipes as immutable shared configuration; apply a route-scoped recipe to the shared shell. Static canvas/bloom/ribbon can share one painter; do not repaint on unrelated field/filter/balance updates. Reuse existing `BbAmbientSpec`, `BbAmbientAccent`, `BbFinancialCardSpec`, `FinancialCardSurface`, `BbFinancialCardScope` and related abstractions if present; inspect actual repo names before adding anything.
- Map CSS angle/elliptical radii to Flutter coordinates using screenshot calibration, not naive numeric equality. CSS eight-digit hex is RRGGBBAA; Flutter literal is AARRGGBB. No global opacity on foreground. Use cheap alpha gradients and bounded static vector paths; avoid saveLayer, live BackdropFilter and continuous effects. Do not introduce shaders or dependencies solely for visual parity.
- Wallet: use bounded stage, stable keys and transform-only drag/settle, cache static card drawing where beneficial. Render only necessary visible card subtrees; do not recreate all painters, recompute balances or rebuild route shell on each pointer update. Use gesture arbitration for horizontal vs vertical scroll. Match final 230ms prototype settle as a starting point, immediate pressed/selection response; no idle animation.
- Event: gradient overlay rather than animated mask/blur; size and cache decoded cover images to actual display dimensions, handle missing/loading/error images; no prototype photo dependency.
- Finance/Activity: cache derived data by actual revisions/filters/period, repaint chart only on data/style/size change; preserve true data, no demo bars or fabricated progress.
- Verify p95 input-to-first-visible-feedback <50ms, max observed <=100ms in agreed representative sample, >=30 repeats per action/state where feasible. Record cold/warm separately, profile/release build, device/browser/version, renderer, viewport/DPR, data volume, sample count, p50/p95/max, frame timing and trace evidence. Separate first feedback, animation completion, async completion and startup. If traces cannot establish presentation latency, mark UNVERIFIED; no screenshot-only PASS.
- If performance fails, optimize waste first, not material appearance. Document exact bottleneck, changed files, before/after traces and regressions. Browser QA is read-only, separate from implementation.
