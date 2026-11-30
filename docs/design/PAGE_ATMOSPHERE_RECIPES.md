# Budget&Buddy — PAGE_ATMOSPHERE_RECIPES

**Status:** Approved visual direction, 2026-11-29. Implementation and performance verification pending.

## 1. Source of truth

Open `references/BudgetBuddy-Profile-Finance-Color-Review.html` (Design Lab 05). The actual source defaults are `variantChoice={profile:0,finance:0}`, `design=3`, `cardSize=72`. These are exactly the approved choices. Select the corresponding six routes in the lab. Earlier Design Lab 04 is superseded for Profile/Finance; do not use Lavender Pearl or Arctic Amethyst. The old Activity v2 establishes semantic identity and calibrated geometry, not a mandatory monochromatic canvas. References folder contains representative screenshots, with the selected Profile/Finance variant screenshots from Lab 05 and unchanged other pages from Lab 04. The production app retains existing data and functions.

## 2. Exact source color configuration

Extracted from `recipes`, `palettes[3][0]`, and `variants.profile[0]` / `variants.finance[0]`. Values are reference CSS colors in **RRGGBB / RRGGBBAA** order, not sampled raster values. Use normalized coordinates and validate actual Flutter appearance.

| Page / recipe | Canvas top | Canvas mid | Canvas bottom | Ambient A | Ambient B | Ambient C | Surface 1 | Surface 2 | Surface 3 |
|---|---|---|---|---|---|---|---|---|---|
| home — Serene Aurora | `#F1F8FA` | `#E6F1F3` | `#E7EFF6` | `#A6D6CD` | `#C8AFE2` | `#F9FFFF` | `#F2FAFB` | `#CBE3E7` | `#DED4ED` |
| activity — Aqua Pearl | `#F7FBFC` | `#E8F3F1` | `#E7F1F7` | `#A6D6CC` | `#E6E7DB` | `#FFFDF4` | `#F7FCFB` | `#BEDFDF` | `#E6E7DB` |
| wallet — Aurora Aqua | `#EDF7F7` | `#E7F0F7` | `#F1ECF5` | `#8FCFC2` | `#C5A7E0` | `#FFF8E7` | `#F7FBFB` | `#D0E7E8` | `#E3D8EF` |
| profile — Sage Porcelain | `#F7FAF9` | `#EDF4F1` | `#E7F1F3` | `#B5D9CB` | `#E8E8D9` | `#FFFDF6` | `#F8FCFA` | `#D9EBE4` | `#E9EDE3` |
| event — Golden Horizon | `#FAF8F1` | `#EAF2EB` | `#E7F1F3` | `#CBE3DE` | `#D9BC83` | `#FFF9E9` | `#F9FAF4` | `#CBE3DE` | `#EFE0C5` |
| finance — Glacier Teal | `#F4F9FC` | `#E7F2F5` | `#E7F1F7` | `#A9D3D9` | `#C7DEDC` | `#FFFFFF` | `#F6FCFC` | `#C5E1E5` | `#E0EFEF` |

Canvas base: linear-gradient(160deg, top 0%, mid 54%, bottom 100%). Shared reference `.signature`: upper-left white `#FFFFFFD9` radial bloom fading at 68%; lower-right surface3 radial bloom fading at 70%; base linear 135deg surface1→surface2. External shadows `0 9px 21px -5px #477D9429`, `0 1px 4px #527D9310`; surface border `#FFFFFFDC`, radius 21px, padding 16px. Two optical arcs: 135% width ×195% height, left 29%, top 6%, radius 50%, border 20px `#FFFFFF38`, rotation -32°; second left 47%, top 32%, border 11px opacity .7. Translate to bounded vector paint, not a literal extra widget per CSS shape. Supporting glass 135deg `#FBFDFED9` → mix(surface2 25%, #F9FCFE); Insight 145deg #F9FCFE→surface3 with upper-right white #FFFFFF8F bloom fading at 65%. Profile and Finance override these where specified below.

## 3. Atmosphere layers (frontmost radial listed first in CSS)

| Page | Radial light layers: center; color → transparent at stop | Geometry |
|---|---|---|
| Home | 95% 8% #D5C1ED6B @52%; 5% 30% #B0DBD35C @46%; 44% 0% #FFFFFF @45% | shared ribbon .15, top 7%, height 250px, border 24px |
| Activity | 96% 38% #E9DFBE55 @47%; 5% 10% #FFFFFFBE @52% | same .15 ribbon |
| Wallet | 13% 43% ambient A at .49→transparent @51%; 100% 35% ambient B at .49→transparent @53%; 55% 5% ambient C @45% | 160% width, height 230px, left -37%, top 14%, white border 35px, rotation -26°, opacity .32 |
| Profile | 0% 18% review glow1 @52%; 100% 28% glow2 @53%; 55% 0% #FFFFFFB8 @48% | no ribbon |
| Event | 90% 13% #F5DFAE8C @49%; 8% 35% #BDDFD360 @48% | shared .15 ribbon |
| Finance | same review bloom positions as Profile, own glow1/2 | shared .15 ribbon |

All use subtle bottom white radial (`#FFFFFFA0`, center 50% 96%, fade 35%) from `.atmos:after`; static and non-interactive. Wallet stage has extra ambient A at .36 fading at 70%, ellipse center 45% 75% within inset 12% 6% 0. Keep colors localized. The reference's fixed CSS geometry is a calibration start; do not lock production canvas height.

## 4. Review-specific overrides (exact source)

| Token | Profile — Sage Porcelain | Finance — Glacier Teal |
|---|---|---|
| glow1 | `#A9D2C533` | `#B4DCE14D` |
| glow2 | `#E5DFC746` | `#C6E1DC44` |
| hero1 | `#F8FCFA` | `#F9FCFC` |
| hero2 | `#E0EEE7` | `#E1EFF0` |
| insight1 | `#F6FAF3` | `#F7FBFC` |
| insight2 | `#DCE9DF` | `#E0EDF2` |
| support | `#EDF5F1` | `#EDF5F7` |
| utility | `#F2F8F6` | `#F5FAFB` |
| icon | `#D6EBE3` | `#D4E9E6` |
| kpi1 | `#F4FAF8` | `#F5FAFC` |
| kpi2 | `#E5EFEC` | `#DBE7EF` |
| kpi-icon | `#D8EBE4` | `#DBE9EF` |

- Profile identity hero: radial white #FFFFFFEE at 0% 0%, fade 74%; 145deg hero1→hero2; shadow #527F9524 (0 9px 21px -7px). Buddy Plus / Insight: radial white #FFFFFFD9 at top-left fade 70%, 145deg insight1→insight2. Health support 135deg #FCFEFEEA→support; setting row 140deg #FCFEFEED→utility, edge #FFFFFFEC. Icon bg `icon`, ink #0A5D4B. Keep typography and real account data.
- Finance first KPI uses signature shared recipe with its Aqua stops; arcs first border 15px opacity .65, second opacity .4. Second KPI uses radial white #FFFFFFD9 fade70% + 145deg kpi1→kpi2, icon `kpi-icon`. Chart insight uses insight1→insight2, not second KPI override. Savings support uses `support`. Purple reserved for expense series and existing semantic/category accents. Unused configuration keys are reference data, not instructions to paint extra layers.
- Event light signature overview and ring; cover overlay 90deg #E0EEE8 0%, #E0EEE8F5 38%, #E0EEE878 72%, #E0EEE81C at end over actual cover, cover fit; use fallback same tonal surface without image. Insight settlement uses page surface3 (warm pearl), actual debt status, not static success. No Golden Wave or neon.
- Activity preserve calibrated components, current functional metrics/filters, and chart semantic colors. Home preserve time-aware hero, approved responsive composition, accurate balance and shortcuts; Serene Aurora is the atmosphere target, not permission to replace the time-based greeting implementation.

## 5. Wallet Design 3 material reference (do not replace approved production painter)

Prototype financial card CSS values for visual comparison. Existing approved P3.2 production material remains locked; reuse it for center AND neighbors.

| Material | Base 1/2/3 | Bloom | Ink / secondary | Edge | Shadow | Sheen alpha |
|---|---|---|---|---|---|---|
| Emerald Obsidian | #57998c / #246c60 / #06372e | #c2e0d48a | #fff / #f0fffb | #a9d2c7 | #184b42a0 | .58 |
| Lavender Titanium | #fbf8fe / #e6dcf1 / #bca8d9 | #ffffffb0 | #302841 / #574a6c | #f8f2ff | #78618b60 | .60 |
| Glacier Platinum | #f5fcff / #d8ecf1 / #a7cbd8 | #ffffffd0 | #173e49 / #355865 | #f6feff | #658fa360 | .75 |
| Savings Pearl | #fbfaf2 / #e8ebdf / #c8d7cc | #ffffffc0 | #25483e / #486158 | #ffffff | #758b7a60 | .70 |

Prototype base gradient 132deg (mid 48%), radial bloom 6% 0% fading 62%; edge radius 19px, shadow 0 11px 20px -8px. Optical reference `optics()` SVG viewBox 300×181: broad soft arc alpha .09; reflective sweep gradient stops 0:0, .35:.04, .50:material sheen, .59:.18, .76:0, fade to end; thin curve opacity .23; circles centered (251,141), radii 22/36/50/64/78, stroke alpha .16; top hairline alpha .6. Keep actual P3.2 gloss quality and actual provider/masked data. Never invent card credentials.

Deck geometry/interaction is normative in `VISUAL_COMPOSITION_GUIDELINES.md`. Selected card 72% of stage width, aspect 1.66, neighbors .84 scale, offsets ±.60w, centerlines coincide, selected z=5, neighbors z=3, opacity 1, only immediate neighbors visible. Prototype transform/opacity transition 230ms cubic-bezier(.2,.7,.2,1) / ease. Design 3 amount centered without enclosing card; count pill and Add action; selected panel gradient 130deg #F9FCFED4 → mix(surface3 53%, #F7FBFD), radius 24. Selected panel transfer first, conditional sync, edit, delete. No decorative ambient animation on idle; no unapproved adaptive theme/size slider.

## 6. Implementation boundaries

The six recipes are page-scoped light-mode configuration, not six separate themes. Login/registration, manual entry, Buddy AI and other screens are unchanged except verified regressions. Do not clone HTML app layout, font fallback, demo transactions, date, fake chart, hardcoded 8 capacity, simulated endpoints, lab controls or placeholder routing. Preserve existing real calculations, metadata, settings, data access and accessibility. Exact Flutter paint and font must be inspected in current workspace; visual parity calibrated with screenshots.

## 7. Event Details (Golden Journey Workspace) — approved 2026-11-30
Event Details keeps the **Golden Horizon** recipe for the budget summary (`LuminousSignatureCard`, recipe `event`) and adds a cover hero using the shared `EventCoverBackdrop` (same image rule as the Event list). Composition: header with wordmark and management menu, cover hero, budget summary, pinned three-tab bar (Tổng quan / Thành viên / Chi tiêu), fixed bottom action inside the 430 dp shell. No global dock on this page. Leader badge uses champagne, member badge sage; derived from `role == 'OWNER'` or the `isOwner` flag (either suffices; never position or createdBy). Tracking-only events (null/0 limit) show no remaining amount or percentage. `netBalance` and `fairShare` are never presented as debt. Add-expense opens the shared four-option selector with the event locked (see `docs/P3_FINAL_IMPLEMENTATION_HANDOFF.md`). Hover/focus/press on Event list cards is a subtle forest-tint state layer covering the whole rounded card.

## 8. Persistent Context Header (P3-FINAL-06C)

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
