# Budget&Buddy — Visual Rendering & Design Guidelines

> **Budget&Buddy | Approved six-page light-mode direction | 2026-11-29**
> Source precedence: `references/BudgetBuddy-Profile-Finance-Color-Review.html` (Design Lab 05, approved selections in `PAGE_ATMOSPHERE_RECIPES.md`) owns the six page-specific appearances. `references/BudgetBuddy-Activity-Calibrated-LuminousCard-v2.html` remains the calibrated baseline for shared geometry, semantic tokens and visual material primitives, not the final color recipe for every page. `LOGIN_PAGE_DESIGN.md` and the approved production Login checkpoint own Login. Existing production business logic, data, accessibility, approved fonts, routing and responsive shell take precedence over demo implementations. The prototype is a visual/interaction reference, never a data or API contract. Use `PAGE_ATMOSPHERE_RECIPES.md` for exact selected recipes and page exceptions; do not copy non-selected alternatives. Preserve dark mode independently. No new art direction without approval.

## Project color contract (normative)

The identity is **Cool Luminous Soft Glass**: icy blue-white canvas, clear aqua glass, deep emerald emphasis, neutral ink, slate metadata, lavender expense graphics. No global ivory/olive repaint, warm matte paper, neon, heavy black shadows or generic green tint on all text. Local sage, pearl and champagne are expressly approved in named page recipes; archive warmth remains a distinct semantic surface. Lavender is localized, never a blanket pink/purple tint. Category colors remain localized badges. The following tokens are copied from the approved HTML. Centralize them in Flutter theme/style objects; do not retain conflicting legacy green palettes for new screens. The signature recipe below takes precedence over the older `card-s0`–`card-s3` stops where they differ; those four declarations remain available for supporting tonal variants, not the hero recipe.

```css
:root {
  /* Semantic Cool Luminous Soft Glass Tokens */
  --bg-outer: #dde9f2;
  --canvas-top: #f1f7fc;
  --canvas-mid: #ecf4fa;
  --canvas-bot: #e7f1f7;

  /* Typography & Foreground Hierarchy */
  --brand: #064536;
  --ink: #101b18;
  --ink-control: #1e363d;
  --muted: #5d6b7b;
  --muted-strong: #465b66;
  --placeholder: #617282;

  /* Accents & Semantic Status */
  --emerald-active: #0a5d4b;
  --emerald-positive: #096650;
  --income-accent: #76bfb4;
  --income-icon: #228476;
  --expense-accent: #c594d9;
  --expense-stroke: #b17ac9;
  --expense-icon: #965cb0;
  --negative: #963443;
  --negative-bar: #c77684;
  --star-accent: #c79234;
  --notify-dot: #df6b77;

  /* Surfaces & Borders */
  --glass-ui: rgba(255, 255, 255, 0.78);
  --glass-ui-soft: rgba(255, 255, 255, 0.56);
  --glass-ui-strong: rgba(255, 255, 255, 0.88);
  --glass-border: rgba(186, 210, 225, 0.68);
  --glass-border-subtle: rgba(194, 216, 230, 0.52);
  --divider: rgba(184, 207, 222, 0.36);

  /* Signature Summary Surface Stops */
  --card-s0: #eaf6f6;
  --card-s1: #dfeff2;
  --card-s2: #d3e8ed;
  --card-s3: #c2dfe5;

  /* Archive-specific warm semantic surface */
  --history-bg: #eeece6;
  --history-badge: #e3dfd5;
  --history-border: rgba(206, 200, 188, 0.66);
  --history-ink: #666055;

  /* Elevation & Motion */
  --shadow-card: 0 9px 21px -5px #477d9426, 0 2px 5px #527d9310;
  --shadow-ui: 0 1px 3px rgba(14, 62, 76, 0.045), inset 0 1px 0 rgba(255, 255, 255, 0.9);
  --shadow-popup: 0 16px 36px -6px rgba(12, 54, 68, 0.16), 0 4px 12px rgba(12, 54, 68, 0.06);
  --ease: 220ms cubic-bezier(.2, .7, .2, 1);
}
```

The original shared fallback canvas is:

```css
background: radial-gradient(ellipse 92% 40% at 14% 0%, rgba(255,255,255,.86) 0%, rgba(255,255,255,0) 68%),
            linear-gradient(180deg,#f1f7fc 0%,#ecf4fa 46%,#e7f1f7 100%);
```

Use this fallback canvas for unspecified routes. The six approved pages instead use their exact named atmosphere recipe; all retain shared emerald identity and functional tokens. Desktop preview surround uses #e2eef6 → #dde9f2; do not put that outer surround inside mobile content. Map colors semantically: ordinary expense text is neutral ink, positive income uses emerald, negative net balance/errors use #963443, lavender encodes spending graphics (not all negative text). Do not use color alone to communicate status.

### Category badge palette (approved demo names; map by semantic category, not database ID)

| Category | Fill | Icon |
|---|---|---|
| Thực phẩm | #dcf2ee | #116b5a |
| Mua sắm | #f2e7f5 | #884fa3 |
| Di chuyển | #dcecf8 | #23648e |
| Giải trí | #eae3f7 | #6c4b9e |
| Tiện ích | #e3eff6 | #2d6b82 |
| Giáo dục | #ddf0f0 | #1c6e70 |
| Thu nhập | #d6f1ea | #0a6852 |
| Chuyển tiền | #ddeef5 | #216780 |
| Khác / fallback | #e6eef3 | #4f6373 |

## Exact signature material recipe (normative)

Use the Activity hero as the original material-primitive master. The following exact old CSS documents the baseline; for the six approved pages, the named recipe and reference-specific composition supersede its surface colors and lighting positions. These are actual CSS values, not approximate colors from earlier screenshots. Preserve layer order: exterior shadow → base → lower-right depth → upper-left light → two fading ribbons → data graphics → edge → foreground. CSS background lists are ordered front to back. The ribbons are static vector art; do not use a screenshot. The SVG below is decoded from the reference data URI; inline it or store as a bundled asset when needed. Scale decorative curves to card bounds; do not distort informative icons or markers.

```css
.summary {
  position: relative;
  isolation: isolate;
  border-radius: 22px;
  margin: 4px 0 18px;
  background: #d5e9ed;
  box-shadow: var(--shadow-card);
}
.surface {
  position: absolute;
  inset: 0;
  border-radius: inherit;
  overflow: hidden;
  pointer-events: none;
  background:
    /* L3: Luminous Glass translucent sweeping curved ribbons (static inline SVG, zero extra DOM nodes) */
    url("signature-ribbons.svg") center / 100% 100% no-repeat,
    /* L2: Broad upper-left atmospheric light bloom */
    radial-gradient(ellipse 115% 100% at 3% -8%, #faffff96 0%, #f7ffff45 32%, #f5ffff13 58%, transparent 78%),
    /* L1b: Subtle lower-right cool sub-surface depth */
    radial-gradient(ellipse 84% 55% at 98% 100%, #81b9c21c 0%, transparent 85%),
    /* L1a: 5-stop silky cool aqua-mint glass base */
    linear-gradient(132deg, #e5f2f3 0%, #e0eff0 23%, #d8ebed 51%, #cde4e9 77%, #c3dfe5 100%);
}
.edge {
  position: absolute;
  inset: 0;
  pointer-events: none;
  border-radius: inherit;
  border: 1px solid #ffffff76;
  border-top-color: #ffffffec;
  border-left-color: #ffffffc9;
  border-right-color: #f5ffff91;
  border-bottom-color: #f3ffff9c;
  box-shadow:
    inset 0 1px 1px #ffffff78,
    inset 1px 0 2px #ffffff30,
    inset -1px -1px 2px #90bac115;
}
```

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 366 249" preserveAspectRatio="none"><defs><linearGradient id="g" x1="0" y1="1" x2="1" y2="0"><stop stop-color="#f8ffff" stop-opacity="0"/><stop offset=".52" stop-color="#f8ffff" stop-opacity=".09"/><stop offset="1" stop-color="#f8ffff" stop-opacity=".31"/></linearGradient><linearGradient id="h" x1="0" y1="1" x2="1" y2="0"><stop stop-color="#edfbff" stop-opacity="0"/><stop offset="1" stop-color="#edfbff" stop-opacity=".12"/></linearGradient></defs><path d="M78 249 C145 140 242 49 366 25 L366 64 C253 83 177 173 132 249Z" fill="url(#g)"/><path d="M168 249 C226 152 296 104 366 90 L366 115 C294 140 252 191 217 249Z" fill="url(#h)"/></svg>
```

The base gradient is 132° with stops 0/23/51/77/100%. The upper-left elliptical bloom starts at (3%, −8%) and fades to transparent by 78%; lower-right depth is centered at (98%,100%). Translate CSS coordinates, elliptical radii and gradient transforms into Flutter paint geometry; a default circular radial gradient or arbitrary top-left/bottom-right alignment is not guaranteed to match CSS. Use a static painter if necessary. The original CSS shadow has two terms (see `--shadow-card`); preserve cool tonal appearance, not necessarily three independent GPU passes. Do not add blur behind the card. Apply external shadow outside rounded clipping; keep decorative layers pointer-transparent. Do not put group opacity on foreground text.

### Shared material variants

| Role | Treatment |
|---|---|
| Canvas | Shared fallback or approved page recipe |
| Utility | White alpha .56/.78/.88, cool border .52/.68, small `--shadow-ui` only where useful |
| Supporting card | Reuse utility family or restrained signature tones; no ribbons by default; radius 14–18 (proposed) |
| Signature | Shared material primitives, radius ~22; named page recipe overrides color/lighting stops |
| Popup | #f9fcfe, rgba(184,210,226,.85) border, radius 18, `--shadow-popup` |
| Archive | #eeece6 with #e3dfd5 icon badge and #666055 secondary ink; do not reuse archive styling for unrelated components; page-specific pearl/champagne lighting is allowed |

Search: white .84, glass-border, radius 999, shadow 0 2px 8px rgba(14,60,76,.04) plus inset white .94. Selected chips/buttons: #0a5d4b with white text; avoid inventing a new gradient. Filter tags #d9efea / #0b5546; source tags #efe4f6 / #6a3c86. Sticky rail: rgba(239,246,251,.96), scrolled #edf5fb, no backdrop blur. Focus ring #0c7a64, 2px with 2px offset.

### Chart and progress material (actual rendered styles)

- Chart group opacity .92; income gradient #76bfb4 at .66 alpha → #a8d7d5 at .13; expense area #c594d9 at .22 → .015. Line #b58acb, 1.45 logical px, round joins/caps; marker #bd96d0 radius 3.1, white-cool #f6fdfd stroke 1.5. Bars have rounded upper corners up to 5, width min(26,max(10,step*.44)) for this short Activity chart. For longer charts adapt width/scale to data, not arbitrary decoration.
- Progress track rgba(118,191,180,.34), height 6, capsule; expense fill 90° #cfa1e2 → #b880cf. Negative/over-budget variant uses semantic error tokens and explicit labels; do not encode warnings by color alone.
- Preserve factual dates, values and time range. The prototype uses demo data and a seven-day chart separate from summary filters; production must label the chart range or use the intended filter range. Do not reproduce hardcoded dates or fabricate bars on zero-income days.


---

## Post-Activity material extensions (P2.4.2–P2.4.4)

Activity v2 remains the global semantic color and material-primitive baseline; Design Lab 05 owns approved page-specific tint and lighting. Preserve the browser-reported P2.4.2 dock and P2.4.3 Home baseline; their exact Flutter paint parameters must be inspected in the current repository, not inferred from screenshots.

- Navigation: lightweight cool luminous capsule, pale mint selected tab, emerald Add action `#0A5D4B`; no legacy dark forest block or neon lime. Use existing approved dock implementation, not the full signature recipe.
- Home: signature balance card; supporting analytics; restrained lavender Insight Surface for upcoming events; utility favorite actions. Do not replace approved geometry or recreate golden-wave effects.
- Insight: a localized cool lavender tonal treatment derived from the existing lavender family and neutral canvas. Do not use lavender for unrelated semantic status; use only approved page recipes. Preserve the existing P2.4.3 implementation where available.
- Login: use `LOGIN_PAGE_DESIGN.md` for the authorized richer atmospheric canvas, layered financial illustration and emerald CTA. This is a screen-specific extension, not a replacement for the shared fallback canvas or solid selected-chip token. Reuse shared palette and rendering primitives. Login-specific suggested gradient values are calibration starting points, not exact source tokens.
- Keep existing dark mode functional; these light-mode recipes do not define a new dark-mode palette.

## Supporting engineering and design principles

## 1. Design Direction

Create a professional, premium, elegant, and visually comfortable UI using **Layered Surface Design, Soft Glass Aesthetics, Ambient Lighting, and Controlled Transparency**.

The interface should feel carefully crafted rather than assembled from default UI components.

Prioritize:
- Visual depth without excessive decoration.
- Soft transitions between colors and surfaces.
- Clear visual hierarchy.
- Balanced contrast and comfortable readability.
- A cohesive, sophisticated visual identity.

Avoid flat monochromatic surfaces, oversaturated colors, excessive glassmorphism, neon effects, and heavy shadows.

## 2. Multi-layer Surface Architecture

Use the signature material for primary focal cards; utility and repeated surfaces may be solid or lightly translucent.

Build visually important surfaces using independently controlled rendering layers, ordered from back to front:

- **Layer 0 — Ambient Shadow:** Soft, diffused, low-opacity shadows using tinted colors instead of pure black.
- **Layer 1 — Base Surface:** Multi-stop linear gradients with subtle variations in hue, saturation, and brightness.
- **Layer 2 — Ambient Lighting:** Soft radial gradients that simulate natural, diffused environmental light.
- **Layer 3 — Decorative Geometry:** Subtle translucent curves, shapes, or highlights where appropriate.
- **Layer 4 — Data Visualization:** Low-opacity charts, patterns, or contextual visual elements integrated into the surface.
- **Layer 5 — Surface Highlight:** Subtle edge highlights and semi-transparent borders.
- **Layer 6 — Foreground Content:** Text, numerical values, icons, and interactive elements with clear contrast and full readability.

Keep meaningful style parameters independently adjustable; do not require independent GPU layers or widgets.

Do not apply opacity to an entire card when only its background should be transparent.

## 3. Color Composition

Build a semantic color system rather than relying on a small set of flat HEX colors.

For every primary color, define multiple tonal variations through controlled adjustments of:
- Hue
- Saturation
- Brightness
- Opacity

Use darker tones for primary information, neutral desaturated tones for supporting information, and lighter pastel tones for backgrounds and decorative elements.

Colors should blend naturally between adjacent surfaces.

Use multi-stop gradients instead of abrupt transitions between strongly contrasting colors.

Do not use pure black shadows, excessively saturated accents, or low-contrast foreground text.

## 4. Lighting and Material Rendering

Simulate soft, natural lighting through combinations of linear gradients, radial gradients, translucent overlays, and diffused shadows.

Create a consistent virtual light direction, preferably from the upper-left area.

Surfaces should have:
- Subtle illuminated regions.
- Gentle transitions into darker regions.
- Soft edge highlights.
- Low-opacity ambient shadows.
- A convincing sense of depth without appearing excessively three-dimensional.

Lighting effects must remain subordinate to functional content.

Avoid applying identical lighting effects to every component.

## 5. Typography and Visual Hierarchy

Establish a consistent typography scale, font weight system, and spacing rhythm.

Primary values should be visually prominent without overwhelming supporting information.

Maintain comfortable font sizes for secondary labels, descriptions, and metadata.

Use tabular numerals for financial values and other frequently changing numerical data.

Never shrink an entire interface to fit a viewport. Use responsive layouts, appropriate constraints, and adaptive component sizing.

## 6. Integrated Data Visualization

Charts embedded inside decorative cards should feel like part of the material rather than separate chart widgets.

Use:
- Low-opacity gradient-filled bars.
- Soft line strokes.
- Subtle area fills.
- Rounded shapes.
- Minimal visual noise.
- Controlled contrast between charts and foreground content.

Preserve actual data accuracy. Never manipulate data solely to make charts look aesthetically pleasing.

Decorative charts must not interfere with the readability or interaction of foreground content.

## 7. Depth and Elevation

Create visual depth using multiple subtle cues rather than relying on strong drop shadows.

Combine:
- Tonal differences between adjacent surfaces.
- Diffused ambient shadows.
- Semi-transparent borders.
- Localized highlights.
- Controlled background gradients.

Reserve stronger elevation for elements that genuinely require visual emphasis.

Avoid making every component appear floating.

## 8. Motion Design

Use restrained and purposeful animations.

Use the shared 220ms cubic-bezier(.2,.7,.2,1) token by default; adapt only for meaningful interaction needs.

Animate opacity, position, color, and expansion only when they improve interaction feedback or communicate state changes.

Avoid excessive bouncing, continuous decorative motion, flashing effects, and unnecessary layout shifts.

Keep text and numerical values spatially stable during updates.

Respect reduced-motion preferences.

## 9. Technical Implementation

For Flutter, prefer:
- Stack and Positioned for layered composition.
- BoxDecoration for gradients, borders, and shadows.
- LinearGradient and RadialGradient for surface lighting.
- CustomPainter for specialized background graphics.
- ClipRRect for intentional layer clipping.
- Reusable design tokens and shared surface components.

Use expensive effects such as BackdropFilter and animated blur sparingly.

Keep decorative layers non-interactive and separate from business logic.

Avoid hardcoding duplicated visual properties across pages.

Maintain efficient rendering on Flutter Web and mobile devices.

## 10. Visual Quality Validation

Before considering the implementation complete, render the actual interface and evaluate:

- Color harmony and tonal transitions.
- Foreground readability and contrast.
- Visual depth and material quality.
- Typography consistency.
- Spacing and component proportions.
- Responsive behavior.
- Smoothness of interactions.
- Rendering performance.

Do not consider the UI complete merely because the code compiles or the functional requirements are satisfied.

Compare rendered screenshots against the intended visual direction and refine the implementation until it achieves a cohesive, polished, premium appearance.

Preserve existing functionality, business logic, navigation, and approved layouts unless explicitly instructed otherwise.


## P3 final extension — Shared chromatic material system (normative)

- One shared semantic palette, one reusable atmosphere renderer and a small family of surface primitives. Page-level configuration supplies canvas stops, bloom centers/alphas, ribbon geometry, signature/support/insight overrides. Do not create six standalone themes or duplicate painters. See `PAGE_ATMOSPHERE_RECIPES.md`.
- Home Serene Aurora; Activity Aqua Pearl; Wallet Aurora Aqua (Design 3); Profile Sage Porcelain; Event Golden Horizon; Finance Glacier Teal. Profile Lavender Pearl and Finance Arctic Amethyst are explicitly rejected as final options.
- Shared dark Emerald Action and ordinary utility controls remain unchanged. Never confuse decorative tints with income/expense, error or budget status. Chart lavender remains semantic.
- FinancialCardSurface / BbFinancialCardSpec: preserve approved Emerald Obsidian, Lavender Titanium, Glacier Platinum and Savings Pearl production renderer. Polished material uses graduated specular sweep, optical edge/hairline, subtle concentric linework and cool contact shadow. Do not replace with a flat ribbon, recolor all cards to the page theme or add false chip/contactless/account information. Preserve user appearance preferences and surface-aware ink; verify contrast on the actual composite. Exact prototype reference values are documented separately for comparison, not a mandate to replace the approved P3.2 Flutter renderer.
- Wallet Design 3 uses canvas-level asset amount (no summary rectangle), an emerald add-wallet action at deck heading and selected-wallet supporting panel. Event Golden Horizon uses image-to-glass masking and a light summary (no Golden Wave). Finance uses two complementary light KPI materials and a neutral silver-teal chart. Profile has restrained porcelain/sage surfaces, no global lavender haze.
- Apply glass only where it supports hierarchy; preserve decorative geometry, shadow restraint, clear text and contrast. A visual layer does not require a separate compositor layer. No unapproved theme picker in production.
