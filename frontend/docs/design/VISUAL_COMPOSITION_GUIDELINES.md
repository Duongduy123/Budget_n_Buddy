# Budget&Buddy — Visual Composition & Art Direction Guidelines

> **Budget&Buddy | Approved six-page light-mode direction | 2026-11-29**
> Source precedence: `references/BudgetBuddy-Profile-Finance-Color-Review.html` (Design Lab 05, approved selections in `PAGE_ATMOSPHERE_RECIPES.md`) owns the six page-specific appearances. `references/BudgetBuddy-Activity-Calibrated-LuminousCard-v2.html` remains the calibrated baseline for shared geometry, semantic tokens and visual material primitives, not the final color recipe for every page. `LOGIN_PAGE_DESIGN.md` and the approved production Login checkpoint own Login. Existing production business logic, data, accessibility, approved fonts, routing and responsive shell take precedence over demo implementations. The prototype is a visual/interaction reference, never a data or API contract. Use `PAGE_ATMOSPHERE_RECIPES.md` for exact selected recipes and page exceptions; do not copy non-selected alternatives. Preserve dark mode independently. No new art direction without approval.

## Budget&Buddy composition contract (normative)

The approved Activity HTML is the master for shared component geometry and typography. It is not a requirement to copy the Activity information architecture to other pages. Use the exact palette/material contract in `PREMIUM_SOFT_GLASS_UI.md`. Do not revisit approved art direction; use the six authorized page atmospheres, including localized sage and pearl/champagne. Preserve the final calibrated typography rather than substituting Inter, Be Vietnam Pro, or arbitrary fonts. The HTML uses platform system sans; rendered type may differ by platform. In Flutter prefer equivalent platform system fonts and verify Vietnamese glyphs; use Georgia/Times-style serif only for the wordmark, with an appropriate licensed/bundled fallback if unavailable. Do not claim exact font parity without screenshots.

### Reference dimensions (source CSS, logical px at normal text scale)

| Role | Approved Activity baseline |
|---|---|
| Primary viewport | 390 × 844; also test 360 × 800 and 430 × 932 |
| Desktop mobile preview | max-width 430; natural vertical scroll, no fake phone frame |
| Canvas padding | 16 horizontal/top, 36 bottom; ≤374: 14 horizontal/top, 32 bottom |
| Wordmark | Georgia 700, 19.5, line-height 1.15, tracking −.35; ≤374: 18.5 |
| Body | system sans 14 / 1.45 |
| Page title | 26 / 1.18, 700, tracking −.65, neutral ink; ≤374: 24 |
| Subtitle | 13 / 1.45 slate |
| Utility circle | 36 × 36 visual, 19/18 notification/profile icons |
| Search | height 40, padding 13 horizontal, gap 9, text 13.5 |
| Filter | height 36, gap 5, padding 11 horizontal, text 12.5 weight 500; ≤374: 12, padding 9 |
| Type chip | height 32, horizontal padding 11.5, gap 5, text 12 weight 500; horizontal scroll |
| Signature card | radius 22, margin 4 top / 18 bottom; target H/W .64–.72 when content permits |
| Card content | padding top 17, sides 18, bottom 72; ≤374: 15/15/66; ≥414: 18/20/80 |
| Card headline | clamp(27px,7.6vw,32px) at mobile width, weight 700, line 1.12, tracking −.9; constrain by actual card/app width in Flutter |
| Card label / count | 12.5 weight 500 / 11.5 weight 550; count padding 3.5 × 9.5 |
| Metrics | two equal columns, gap 14; labels 12/500; values 17.5/650, line 1.2; ≤374: 16.5 |
| Progress labels | 11.5 / 1.3, weight 550; track 6, margin below 6, section top 12 |
| Chart | height 76, horizontal inset 14, bottom 10; ≤374: 70/12/9; ≥414: 82/16/11 |
| Group header | min-height 38, radius 12, padding 6 × 10, gap 9, margin top 10 |
| Calendar badge | 26 × 26, radius 8; group label 11/650, tracking .35; amount 12.5/600 |
| Transaction row | padding 11 × 6, gap 11, radius 12, 38 circular icon; ≤374: 10 × 4, gap 9 |
| Transaction text | name 14/600 line 1.3; metadata 12 line 1.35; amount 13.5/600, positive 650 |
| History header | min-height 50, radius 14, padding 8 × 12, margin top 16; badge 30 radius 9 |
| Popup | width 274 max viewport−24, radius 18, padding 10; options min-height 40, radius 11, text 13.5 |
| Icon grammar | 24-unit viewBox, stroke 1.75, rounded caps/joins; compact icons 12–17, row icons 16–19 |

Exact source typography stack: `-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Segoe UI', Roboto, Helvetica, Arial, sans-serif`. Use tabular figures for financial values; align amounts by trailing edge; support signed VND formatting and Vietnamese diacritics. Source weights such as 550/650 may resolve to nearest supported face; do not force a different font to emulate them. Compact dimensions are visual targets, not universal touch sizes. Provide non-overlapping accessible hit regions (aim 44–48 logical px); allow reflow/expansion under enlarged text and long amounts. Do not blindly copy pseudo-element hit-area expansion where clipping/overlap occurs.

### Screen-level application (proposed mapping, not new functional requirements)

| Screen | Focal surface | Supporting content |
|---|---|---|
| Dashboard | Primary balance/overview, signature material | Quick actions, recent transactions, compact summaries use utility/supporting surfaces |
| Activity | Approved Aqua Pearl adaptation of calibrated cash-flow card | Existing search/filter rail, type chips, date groups, rows, history |
| Budgets | Primary budget overview if present | Individual category budgets use quieter surfaces; progress bars follow semantic colors, clear exceeded labels |
| Trips | Trip overview or selected trip summary if present | Member/expense rows and trip cards remain quieter; don't duplicate ribbons on every trip |
| Notifications / Profile / Settings | Profile Sage Porcelain; otherwise quiet supporting surfaces | Quiet grouped rows, shared icon and control styles |
| Dialogs / forms | Task-focused popup or sheet | Shared border, radius, typography, focus and selected states; avoid hero effects on inputs |

Maintain one dominant focal area per viewport where appropriate. Reuse shared tokens/component variants, not the exact Activity layout everywhere. Keep ordinary transaction content near-black and metadata slate; do not paint every label emerald. Keep archive beige specific to archive/history; approved pearl/sage/champagne atmospheres are separate; badges may use approved category tints. Preserve the approved Activity dimensions and non-card styling unless an explicitly requested change or accessibility issue requires adjustment. Larger desktop product layouts may be separately designed, but mobile preview must remain calibrated. Do not globally scale screenshots or use fixed page heights.


---

## Post-Activity responsive and page-specific contract (P2.4.2–P2.4.4)

Preserve the shared shell behavior reported as passing P2.4.2. Use one parent constraint system for page content, complete dock including Assistant, and sticky action bars. At mobile widths use available width; desktop mobile preview max 430 logical px. At 360 use gutter 14 and content width 332; at 390 use gutter 16 and content width 358; at 430 or desktop preview use gutter 16 and content width 398. Avoid nested shells and duplicated gutters. Preserve safe areas and sufficient bottom scroll clearance. Verify at 360×800, 390×844, 430×932 and 1280×800. Do not constrain a future explicitly designed desktop layout to mobile preview dimensions.

Home P2.4.3 baseline: preserve two favorite-action columns at 360/390 and three at 430/desktop preview; analytics stacks vertically at 360/390 and uses two columns at 430/desktop preview; compact finance section heading sits above period selector and subtitle. Use responsive constraints and accessible text expansion rather than rigid device-specific pixel hacks.

Login: `LOGIN_PAGE_DESIGN.md` defines the page-specific composition and richer atmosphere. Use the shared emerald leaf logo and type family; keep authentication controls quiet and immediate. Do not copy Activity information architecture to Login. The supplied Login screenshot is a page-specific visual target, not proof of exact CSS/Flutter dimensions or completed P2.4.4 verification.

## Supporting engineering and design principles

## 1. Design Objective

Act as a visual designer and art director, not merely a component implementer. Create cohesive, intentional, visually comfortable interfaces with balanced proportions, refined color relationships, clear hierarchy, and a recognizable product identity.

Judge the composition as a whole before refining individual components. Premium quality comes from restraint, precision, consistency, and harmonious relationships, not from the number of effects or decorative elements.

These guidelines are Budget&Buddy-specific. Apply the approved project art direction, design system, functional requirements, and accessibility constraints. Do not invent a different aesthetic simply to satisfy an isolated design rule.

## 2. Reference Calibration and Viewport Composition

Use the approved Activity reference and any approved page-specific reference before implementation:

- Separate the actual application canvas from device frames, operating system chrome, advertising backgrounds, and screenshot scaling.
- Establish a common logical viewport, zoom level, content state, and comparable visible region for evaluation. Do not compare a full-page scrolling capture against a single-screen mockup.
- Measure relative widths, heights, margins, spacing, alignment, type scale, icon scale, and component aspect ratios. Normalize measurements against the usable canvas width.
- Identify the focal point, visual density, color temperature, surface hierarchy, and distribution of negative space.
- Distinguish stylistic properties from reference-specific data and decorative presentation. Do not reproduce false data or fake device chrome.
- Use the project calibration viewports 390 × 844, 360 × 800 and 430 × 932; support other real devices and accessibility settings.
- Allow natural scrolling and responsive reflow. Never globally scale an interface or force its entire content into one viewport.

For new Budget&Buddy screens without an approved layout, retain the Activity art direction and document a task-appropriate layout at the calibrated viewport.

## 3. Color Direction and Harmony

Define the intended visual character before selecting individual colors: temperature, saturation, luminance range, accent intensity, and material character.

- Preserve the approved brand identity and color temperature. Reducing excessive blue-gray saturation does not authorize an unapproved global warm theme; the named Sage Porcelain and Golden Horizon recipes are explicit exceptions.
- Assign semantic roles to canvas, utility surfaces, elevated surfaces, primary text, neutral text, secondary text, borders, accents, and status colors.
- Use a coherent tonal family with deliberate separation between adjacent surfaces. Avoid both monotonous tinting and unrelated competing hues.
- Balance hue, chroma, and perceptual lightness together. Use a perceptual color space such as OKLCH where supported, while validating the final rendered colors in the target color gamut.
- Keep large background areas restrained; reserve stronger chroma and contrast for focal information and meaningful interaction states.
- Do not apply the brand color indiscriminately to ordinary text, icons, and metadata. Use neutral foreground colors where appropriate.
- Evaluate the final composited colors, not merely source HEX values. Alpha blending, gradients, shadows, and neighboring surfaces change perceived color.
- Preserve readable contrast throughout every gradient and interaction state. Target WCAG AA contrast: at least 4.5:1 for normal text, 3:1 for large text and relevant non-text UI indicators, subject to applicable exceptions. Do not rely on color alone to communicate state.

For a cool luminous soft-glass direction, favor cool near-white canvas colors, clear aqua/mint surfaces, deep emerald focal text, neutral near-black ordinary content, slate secondary text, and restrained lavender accents. Keep warm tones localized where intentionally specified. This is the required Budget&Buddy light-mode direction; use the exact project tokens in Premium Soft Glass UI.

## 4. Visual Hierarchy and Weight

Establish a clear reading order. Identify the screen's primary task and primary focal element, then assign secondary and tertiary roles.

- Control visual weight through size, font weight, contrast, chroma, area, position, elevation, and surrounding whitespace.
- Make the most important content immediately identifiable without making it disproportionately large.
- Keep utility controls and supporting content visually subordinate to the focal element, while maintaining discoverability.
- Avoid competing focal points, uniformly bold text, excessive badges, repetitive high-contrast cards, and equally prominent surfaces.
- Use emphasis to communicate importance, not merely decoration.
- Check the screen at a glance and in grayscale to inspect hierarchy independently of hue.

## 5. Proportional Balance and Component Geometry

Design components according to their relationships with neighboring components and the canvas, rather than selecting isolated dimensions.

- Compare width-to-height ratios, padding-to-content ratios, corner radius-to-height relationships, icon-to-text scale, and component-to-viewport proportions.
- Use slim horizontal capsules for compact filters when appropriate. Keep icons and labels on the same baseline or optical center. Avoid bulky stacked icon-and-label controls unless justified by the approved design.
- When horizontal space is insufficient, use appropriate reflow, intentional wrapping, or a discoverable horizontal scrolling pattern. Do not shrink labels below comfortable reading sizes.
- Use content-driven widths where appropriate rather than forcing every control into identical dimensions.
- Choose corner radii according to component scale and role. Avoid indiscriminately rounding every component or making all components look like pills.
- Preserve accessible hit areas independently of visible control geometry where feasible. Ensure adjacent hit areas do not overlap; follow platform-specific accessibility requirements.
- Treat reference aspect ratios as calibration targets, not rigid constraints that cause clipping, overflow, or inaccessible text scaling.
- Avoid making a landscape summary card nearly square through excessive internal spacing or chart height unless that is an intentional design decision.

## 6. Spacing, Negative Space and Visual Rhythm

Establish a consistent spacing system and use it to communicate information relationships.

- Prefer a small reusable spacing scale, for example 4, 8, 12, 16, 24, and 32 logical pixels, adapted to the project.
- Keep related elements closer together and separate unrelated groups more clearly.
- Distinguish page gutters, section spacing, card padding, and inline spacing.
- Use negative space to guide attention, improve readability, and provide visual rest. Avoid both cramped layouts and empty areas without purpose.
- Alternate focal surfaces, lightweight controls, and quiet content areas to create a natural rhythm.
- Do not add equal large gaps between every component or turn every piece of information into a separate card.
- Evaluate the first visible viewport separately from the full scrolling page. Do not sacrifice important content solely to fit a screenshot.

## 7. Typography and Optical Alignment

Choose a coherent typography system appropriate to the product and supported languages.

- Define roles for display values, page titles, section titles, body text, controls, and metadata.
- Balance font size, weight, line height, and letter spacing. Avoid oversized headlines paired with tiny supporting labels.
- Use fewer intentional weight levels rather than arbitrary variations. Maintain readable Vietnamese diacritics and avoid clipping ascenders or descenders.
- Use neutral text for ordinary content and brand colors for meaningful emphasis.
- Align numerical columns and use tabular numerals where stable financial values are required. Preserve layout stability when numbers change.
- Align text baselines and optical centers, not merely bounding boxes. Normalize icon stroke weights, apparent sizes, and optical spacing.
- Support text enlargement and long localized labels without truncating essential information or introducing horizontal page overflow.

## 8. Surface Hierarchy and Material Composition

Assign surface treatments according to importance and function:

| Level | Role | Treatment |
| --- | --- | --- |
| 0 | Canvas | Quiet background with minimal visual competition |
| 1 | Utility | Lightweight search, filters, group headers and controls |
| 2 | Supporting | Subtle tonal separation and selective elevation |
| 3 | Signature | Richest material treatment reserved for primary focal cards |

- Keep material character and lighting direction consistent across related surfaces.
- Compose gradients, highlights, borders, shadows, and decorative geometry as one visual material rather than independent visible effects.
- Avoid harsh gradient boundaries, isolated bright patches, muddy color blending, excessive shadows, and unnecessary elevation.
- Maintain sufficient distinction between surfaces without making each component look detached or floating.
- Do not require every surface to have multiple layers. Simpler surfaces can strengthen a richly rendered focal card.
- Follow the project's visual rendering guidelines for implementation and its performance guidelines for optimization.

## 9. Data Visualization and Content Integration

Charts and graphics must support the information hierarchy and feel consistent with the surrounding visual language.

- Calibrate chart area, stroke weight, marker size, bar width, corner radii, fill intensity, and internal padding against the parent component.
- Ensure decorative graphics do not compete with text or obscure functional data.
- Preserve actual values, time ranges, scale relationships, and missing-data semantics. Do not fabricate smooth trends or decorative bars to match a reference.
- Avoid non-uniform scaling that distorts icons, circular markers, or chart geometry.
- Use restrained smoothing only when it accurately represents the underlying data and cannot introduce misleading extrema.
- Preserve meaningful labels and accessible alternatives for informative graphics.

## 10. Consistency, Responsive Behavior and Interaction States

- Reuse shared semantic tokens and component variants. Maintain a coherent visual grammar across pages, dialogs, menus, and expanded states.
- Validate selected, unselected, hovered, pressed, focused, disabled, loading, empty, error, and overflow states.
- Preserve stable positions and proportions during data changes and interactions wherever practical.
- Use responsive constraints and adaptive layouts instead of global scaling or arbitrary viewport-dependent typography.
- Maintain keyboard navigation, focus visibility, accessible contrast, touch targets, and reduced-motion preferences.
- Preserve approved information architecture, data, functionality, navigation, and business logic unless explicitly authorized to change them.
- Avoid introducing a new component library or complex design infrastructure solely for cosmetic refinement.

## 11. Visual Refinement Workflow

1. Inspect the reference, current implementation, project design specifications, and functional constraints.
2. Calibrate the reference viewport and record the intended art direction, component proportions, and surface hierarchy.
3. Establish a baseline screenshot with known viewport, zoom, and data state.
4. Identify concrete composition discrepancies and prioritize their impact: art direction, proportions, hierarchy, typography, spacing, then detailed effects.
5. Refine the implementation using the smallest coherent set of changes. Preserve approved visual characteristics and functional behavior.
6. Render the actual interface at the reference viewport and representative responsive sizes.
7. Compare screenshots at equivalent scale and content state. Inspect the whole screen first, then individual components.
8. Iterate based on observed discrepancies. Do not merely add effects or change palettes at random.
9. Verify accessibility, functional behavior, and rendering performance according to the associated performance guidelines.
10. Report actual results, remaining discrepancies, decisions made, and checks that could not be performed.

If screenshot capture or visual inspection is unavailable, state the limitation explicitly. Do not claim visual equivalence based on source code alone.

## 12. Acceptance Criteria

The design is acceptable when:

- The approved art direction remains recognizable across the entire screen.
- Colors feel coherent and maintain the intended temperature, contrast, and tonal relationships.
- The primary task and focal information are immediately apparent.
- Component proportions feel intentional, balanced, and appropriate to the target viewport.
- Typography, iconography, alignment, spacing, and negative space form a coherent visual rhythm.
- Surface treatments complement the hierarchy instead of competing for attention.
- Layered effects blend naturally into their material and do not appear as disconnected decorations.
- Responsive layouts remain readable, accessible, and usable under different content states and text sizes.
- Financial and other data remain accurate, and existing functional behavior is preserved.
- Actual rendered screenshots have been inspected, and performance claims are backed by measurement where required.

Do not equate a successful build, a large number of layers, or compliance with individual design tokens with visual quality.

**Compose first. Render second. Optimize continuously. Validate the whole experience.**


## P3 final composition and interaction contract

**Shared:** primary 390×844, verify 360×800, 430×932 and 1280×800. 430 logical px desktop max shell; 14dp gutters at 360, 16dp at 390/430; preserve production safe areas and shared dock. No browser lab controls, desktop mock-phone frame, fixed viewport height, hidden overflow as a layout fix, or global scale-down. Use measured content constraints. Preserve current approved Flutter typography, not the HTML fallback.

| Page | Locked composition / required change |
|---|---|
| Home | Preserve P2.4.3 time-based greeting/header, balance hierarchy, responsive favorite grid, analytics, upcoming events and dock. Adopt Serene Aurora light recipe only. Do not hardcode demo greeting/date; keep actual time behavior. |
| Activity | Preserve calibrated search, date/filter/sort controls, current transaction tabs, grouped list/history and summary structure. Apply Aqua Pearl only. Use accurate charts for real data; empty/one-point states must not imply trends. |
| Wallet | Design 3: header, centered unboxed total and wallet count, collection heading + Add, horizontal deck, selection controls + hint, management panel, shared dock. See exact geometry below. |
| Profile | Preserve profile identity, Buddy Plus, financial health and settings order/behavior. Apply Sage Porcelain; no pink/purple wash. |
| Event | Preserve overview, event list, budget status/progress and settlement; replace legacy dark summary, blend actual cover into light surface, use quiet settlement material. |
| Personal Finance | Preserve period controls, two KPI roles, income/expense chart and savings goal. Apply Glacier Teal; remove legacy Golden Wave cards. |

### Wallet horizontal deck (approved Design 3)

- Stage width W = available carousel width, including intentional edge peeks; not entire desktop browser width. Center card width w = 0.72W at normal text scale, H = w/1.66. Use full production card content layout, not text scaling on center card. Neighbors scale .84 around their own centers; horizontal center spacing = .60w. Every visible card center y = stage center y (no vertical offset). Stage height starting point H + 18 logical px. Draw selected card above neighbors, no opacity wash on neighbor content. At most 3 visible cards (center + immediate left/right); offstage cards hidden/noninteractive; allow 1, 2 and 0 wallets without cloning or bogus card data. Use real wallet IDs and full card content for neighbors; intentional clipping at outer stage edge is allowed, no unrelated overflow.
- Left/right swipe, snap, tap visible neighbor, keyboard-accessible previous/next and pagination. Preserve selection by wallet ID through add/edit/delete/refresh; sync selected wallet identity/actions. Avoid page scrolling conflict; retain vertical page scrolling. Prototype wraps for >2 and previous/next; if existing constraints differ, document choice and obtain approval for behavior change beyond carousel. Stable vertical position across selection; long names, large VND values and text scaling must remain readable. Respect reduced motion.
- Total centered directly on atmosphere; compact wallet count pill; add button near deck title. Transfer is the first action, sync only when supported, edit and delete follow. Adapt equal action layout to count. Keep destructive confirmation and real capability checks. Preserve current Add/Edit dialog validation and controls; apply only shared material/spacing where needed, not a new live preview feature.
- Include shared navigation dock as approved prototype; reuse actual app routes, avoid duplicate navigation or misleading active state on subpages. Reserve bottom inset for dock; do not cover actions. Do not add a production card size slider or theme lab.

## P3 final persistent Context Header (P3-FINAL-06C)

Five pages use a fixed header above one scroll region: `Column[fixed app bar, fixed primary block, Expanded(CustomScrollView)]` (shared `BbPersistentPage`, `lib/core/widgets/persistent_page_layout.dart`). The scroll viewport starts below the header, so no overlay or compensating scroll offsets are used; the header and the existing dock/CTA never move while the body scrolls. A static 9 dp hairline + soft shade (no blur, no animation) marks the boundary.

| Page | Fixed header | Scrolls (Body + Tail) | Footer | Target share (390x844) | Measured (browser, mock data) |
|---|---|---|---|---|---|
| Home (Serene Aurora) | brand bar, notification/profile, date, time chip, greeting, balance hero card | favorites, personal finance, charts, event card | global dock | 40-44% | 40.9% |
| Personal Finance (Glacier Teal) | back, brand, icons, title, period overview, Month/Week, KPI cards | chart, savings goal, category limits | none | 36-40% | 39.9% |
| Event list (Golden Horizon) | back, brand, icons, title, budget summary, count + Create | event cards, settlement | global dock | 38-42% | 41.7% |
| Event Details (Golden Journey) | back, brand, overflow, label, cover hero (name/dates/members) | budget summary, tabs, tab content | Add-expense CTA | 28-32% | 29.9% |
| Profile (Sage Porcelain) | brand bar, icons, title, identity card + Edit | Buddy Plus, health, settings | global dock | 30-34% | 32.0% |

Percentages are calibration targets, not constraints. **Responsive fallback:** the app bar is always fixed. The primary block moves into the scroll region (first item) when the viewport is shorter than 700 dp, the text scale is 1.3x or more, or the measured fixed header would exceed 50% of the viewport height. Nothing is hidden or removed.

**Event Details tabs:** in normal flow below the budget card; when they reach the top of the scroll region they pin directly below the fixed header (backing becomes opaque only while pinned, so list text does not bleed through); reverse scroll restores them; switching tabs while pinned keeps the bar pinned.

**Header controls:** Notification opens the existing inbox sheet (`NotificationsSheet.show`, the same call Home makes); Profile selects the existing Profile tab of the live `HomeShell` (no duplicate route; falls back to `AppRoutes.home` with `{'tab': 'profile'}`). Event Details keeps Back and the overflow menu only.
