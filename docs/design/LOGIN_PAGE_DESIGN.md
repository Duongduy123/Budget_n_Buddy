# Budget&Buddy — Login Page Design Specification

**Revision:** 2026-11-29 · P2.4.4a preserved · Light mode

## 1. Authority and intent

Recreate the supplied 328 × 680 Login reference as a responsive Flutter interface, not as an embedded screenshot. The reference establishes page-specific visual composition; Activity v2 remains the global design identity. Read `PREMIUM_SOFT_GLASS_UI.md`, `VISUAL_COMPOSITION_GUIDELINES.md` and `PERFORMANCE_FIRST_VISUAL_RENDERING.md`. The existing application owns authentication behavior. Preserve the approved shared shell and dark-mode capabilities. This document describes the visible target and proposes implementation parameters; it does not assert exact source CSS, a verified production render or final P2.4.4 acceptance.

The desired aesthetic is **Luminous Financial Atmosphere**: icy blue-white canvas, emerald typography, airy aqua glass, faint lavender depth, layered financial illustrations and quiet functional controls. Create a distinctive entrance without distracting from authentication. No legacy sun/hills, ivory, golden wave, lime, glossy plastic, heavy black shadows or live backdrop blur.

## 2. Layout and responsive geometry

Use a single shared mobile shell, max width 430 logical px for desktop mobile preview. Use natural vertical scrolling, safe areas, keyboard insets and a stable width. Primary viewport 390×844; validate 360×800, 430×932 and desktop 1280×800. Gutter 14 at 360, 16 at 390/430. No app-wide scaling, fixed page height, fake phone frame or unnecessary navigation dock on Login.

The historical source image is 328×680 pixels, including a small outer surround. Approximate visible content spans x=24–308, or 284 image pixels. The following image measurements are proportional guidance, not literal Flutter dp. Derive actual dimensions from available content and text constraints.

| Region | Approximate image y-range | Design role |
|---|---:|---|
| Brand wordmark | 15–38 | Shared emerald leaf and serif name |
| Greeting and subtitle | 51–104 | Primary introduction, left aligned |
| Financial illustration | 117–293 | Signature visual focal panel |
| Email field + label | 309–361 | First functional input |
| Password field + label | 370–421 | Second input with visibility action |
| Remember / recovery | 432–449 | One compact horizontal utility row |
| Primary CTA | 458–498 | Full-width capsule |
| Divider | 510–524 | Quiet separator |
| Alternative actions | 532–565 | Equal-width Google and Face ID buttons |
| Demo | 574–606 | Full-width secondary capsule |
| Registration | 625–653 | Centered two-line footer |

Maintain the functional ordering. The following historical raster coordinates are not the final layout acceptance target. Use the P2.4.4a compact composition override below; the actual approved Login checkpoint owns material and layout. The illustration is landscape (H/W approximately .62 in the image), with radius around 22–24 logical px. Allow content expansion and reduce decorative height at compact viewport/keyboard-open states only if needed, never hide functional content. Aim to expose the main CTA without unnecessary scrolling at 390×844; scroll naturally if accessibility or keyboard requires it.

## 3. Typography and palette

Reuse the shared system sans and Georgia/Times-style bold wordmark. Suggested normal-scale roles: wordmark 19.5–22, greeting 26–30/700 (24–26 compact), subtitle 13/1.45, field label 12–13/500, input 13–14, CTA 14–15/650, secondary actions 12–13, footer 12–13. Do not infer exact font size from raster pixels. Preserve Vietnamese accents, clear baseline alignment and text scaling.

Use existing global tokens: brand #064536, primary ink #101B18, slate #5D6B7B, control ink #1E363D, muted-strong #465B66, active #0A5D4B, aqua #76BFB4, lavender #C594D9, expense stroke #B17AC9, negative #963443. Canvas uses the shared #F1F7FC → #ECF4FA → #E7F1F7 family. White glass fills and cool borders inherit global alpha tokens. The image suggests localized aqua/lavender atmospheric variation; do not replace global tokens with sampled raster colors.

## 4. Atmospheric canvas — behind and above the logo

Paint the background starting at the actual shell top, not at the greeting or below the logo. The logo and greeting sit above the decorative paint without extra layout height. Keep the lower form area predominantly quiet pale blue-white. No visible rectangular cutoff.

Back-to-front recipe (suggested calibration values, not extracted source):

1. Shared canvas gradient; optional localized top tint #D9EAF0 fading into the canonical canvas by roughly 45% of the visible page.
2. Broad white/aqua elliptical radial bloom, centered near x=65–75%, y=0–5% of the upper decorative region. Use white at alpha .6–.9 near center, #D4F1ED at alpha .25–.55 midrange, fade to transparent. Keep a soft light direction consistent with the glass card.
3. Local lavender atmospheric depth near the upper-right/illustration-right region, #D6BEEA at alpha .15–.35 fading outward. Avoid global purple tint.
4. One or two broad translucent curved ribbons sweeping from lower-left toward upper-right; white alpha .12–.35, aqua alpha .08–.16. Include a fine optical arc where useful. Let geometry fade into the background rather than form a hard boundary.
5. A subtle translucent circular optical motif near the upper-right (approximately x=84%, near the greeting), with a thin white rim and very light aqua interior. This is decorative, not a button; avoid covering text or creating a strong focal point.
6. Foreground logo, greeting and subtitle at full opacity, with accessible contrast.

All decoration remains static, non-interactive and smoothly fades behind the illustration/form. The exact curves are implementation choices calibrated visually against the reference.

## 5. Financial illustration panel

One rounded landscape glass panel, full available content width. Its function is to communicate product benefits, not display real account data. Preserve the asymmetrical split: roughly left 60% for a layered financial object cluster and right 40% for three benefit labels, allowing adaptive reflow if text enlarges.

Panel material: reuse global signature primitives but allow the Login-specific aqua-to-lavender variation. Suggested base stops #F5FCFC (0%), #D7EEEB (38%), #CCE5EA (72%), #E4DBF1 (100%) with a soft diagonal direction. Add upper-left white bloom, subdued right-side depth, broad translucent curved highlights and asymmetric thin white edges. Use one cool diffused shadow and optional subtle contact shadows for objects. Avoid applying opacity to foreground text.

### Layered object cluster

- Rear calendar: slightly counter-clockwise rotation (about −10° to −12°), positioned left/lower than the cash-flow card. Rounded translucent white surface with a small month label and simplified grid of pale aqua/mint cells. Avoid sharp contrast or extraneous detail.
- Midground cash-flow card: slightly clockwise rotation (about +8° to +10°), overlapping the calendar on its right and extending higher. Small heading, rounded mint/lavender/emerald bars and thin lavender line with light-rimmed markers. Maintain the illustration's playful scale and clean chart geometry.
- Foreground savings card: compact, upright, overlapping the lower part of both cards. A circular emerald progress indicator around 72% and small goal/savings labels. Use a light glass fill, clear edge and restrained contact shadow. Preserve the circle's aspect ratio.
- Object material starting point: white alpha .96 → #F1FAFB alpha .87 → #D6E9EF alpha .72; thin white optical edge, rounded corners ~14–18 logical px. Avoid opaque paper-like blocks or uniform heavy elevation.
- Right benefit column: three small pale circular check badges with emerald checks; text pairs “Theo dõi / chi tiêu”, “Lập ngân sách / thông minh”, “Chạm đến / mục tiêu”. Align consistently, allow text wrapping, avoid overlaps with the illustration objects.

The month, charts and 72% are illustrative artwork, not live user data. Do not bind fabricated balances or savings progress to authentication or production financial state. Mark decorative graphics appropriately in accessibility semantics; expose meaningful benefit text separately.

## 6. Authentication components

Keep the existing feature order and behavior. Use actual existing routes/actions, not mock implementations.

- Brand: reuse shared emerald leaf asset and wordmark; no overlapping-circle legacy logo.
- Greeting: “Chào mừng trở lại.”; subtitle “Quản lý tài chính nhẹ nhàng hơn, từng ngày cùng Buddy.” (wrap naturally).
- Email: persistent label “Email”, mail icon, placeholder “Nhập email của bạn”. Use existing email validation, keyboard type and autofill support.
- Password: persistent label “Mật khẩu”, lock icon, placeholder “Nhập mật khẩu”, independent accessible show/hide action. Preserve secure input, focus and selection.
- Fields: quiet near-white glass (#F9FCFE or shared equivalent), cool thin border, radius 12–14, suggested visual height 44–48. Focus border uses approved emerald/aqua, errors use negative token plus text. Keep error messages in flow, not overlapping controls.
- Remember-me row: compact emerald checkbox with check mark; recovery link aligned trailing. Avoid a large gray checkbox background. Keep accessible hit targets and allow wrap when required. Preserve existing remember-me/security behavior; do not invent credential storage.
- Primary Login CTA: full-width emerald capsule, arrow to right of centered “Đăng nhập”. Suggested gradient #25877A → #0A5D4B → #064536; a subtle top-left sheen and cool tinted contact shadow, no gold wave. This is a Login-specific CTA variant, not a new default selected-chip recipe. Height ~48–50; maintain contrast including at the lightest stop (adjust if needed). Pressed/loading/disabled states must remain legible and stable.
- Separator: centered “Hoặc tiếp tục với” with faint horizontal lines, not a competing heading.
- Alternative actions: equal-width quiet capsule buttons with Google mark and Face ID icon, preserve actual platform support and existing availability behavior. Do not claim unsupported biometric or social authentication works. Use existing approved assets and labels.
- Demo: full-width pale aqua capsule with thin aqua border and emerald text “Dùng thử ứng dụng · Demo →”. Remains secondary to Login.
- Footer: centered “Bạn mới dùng Budget&Buddy?” then emerald “Đăng ký tài khoản →”. Keep accessible registration target and natural bottom spacing.

## 7. Motion, accessibility and UX

Input focus, button press and visibility-toggle feedback must start promptly. Use short purposeful transitions, shared 220ms motion token where appropriate; focus/press may use 80–150ms. No animation gate before the form becomes interactive, no continuous floating objects, shimmer loops, moving gradients or parallax. Respect reduced motion. Show loading immediately when asynchronous Login starts, prevent duplicate submissions and show actual errors without falsely claiming success. Preserve security, session logic and password recovery. Do not add authentication features or change backend contracts.

Target WCAG AA contrast in the final composited surfaces, visible keyboard focus, logical traversal order and non-overlapping 44–48 logical px interaction targets where practical. Do not shrink text to fit. Test keyboard-open scrolling, autofill, long email, error/helper text, text enlargement and loading. Never use real credentials in automated visual tests.

## 8. Flutter implementation and performance

Use the existing shared design tokens, shell, typography, action controls and material recipes. Implement the atmospheric paint and object art with compatible static `CustomPainter`, gradients and/or bundled vector assets, reusing existing abstractions. Keep decoration separate from editable inputs and authentication state. Use `IgnorePointer` and appropriate semantics exclusion for purely decorative art. Clip rounded panel decoration only where required; external shadow remains outside the clip. Do not use the screenshot as a background, a webview imitation, a new rendering engine, live backdrop blur, excessive offscreen layers or unnecessary dependencies. Static layers can share a drawing pass. Use selective repaint isolation only if profiling supports it; do not repaint full artwork on every keystroke.

Internal P2.5 target: local interaction-to-visible-feedback p95 <50 ms and sample maximum <=100 ms on documented representative devices/builds; animation completion and network time measured separately. No performance claim based solely on screenshot, console status or successful build. Do not perform broad speculative optimization during visual implementation.

## 9. Acceptance and handoff

- Inspect the actual implementation at 360×800, 390×844, 430×932 and 1280×800 at consistent zoom and DPR; compare normalized visible regions with the reference (not full-page image scaling).
- Confirm continuous background above logo, clear reading order, no hard background boundary, optical layering, balanced aqua/lavender tones, visible financial illustration, appropriate form spacing and clear primary CTA.
- Verify input, focus, visibility toggle, remember-me, recovery, registration, Demo and existing alternative actions with safe test states; report unsupported checks. Confirm no clipping, overlap, horizontal overflow or inaccessible content.
- Preserve approved Home, Activity, Profile and navigation baselines. Run relevant static analysis/tests; record screenshots, changes and limitations. Report observed responsiveness concerns for P2.5; do not claim measured latency without evidence.

**Final principle:** A distinctive luminous financial entrance with a quiet, immediately usable authentication form. Richness belongs in the atmosphere and illustration, not in every input.


## P2.4.4a preservation override (2026-11-29)

Login is outside the six-page color migration. Preserve the user-approved restored glass, colors, optical bubbles, original illustration and atmospheric paint extending above the logo. Authentication region (Email label through registration action) targets approximately 35–40% of usable normal viewport where feasible; this is a visual target, not a fixed constraint. Compact related groups; suggested label gap 4–5dp, credential gap 8–10dp, visual input 40–44dp, CTA 46–48dp, alternative buttons 34–38dp with non-overlapping accessible hit regions, demo-to-registration 12–14dp. Allow keyboard, errors, large text and scrolling to expand naturally. Do not reduce readable text or interaction areas to force ratio. Do not modify Login during P3 final migration except to address a verified regression with approval. The exact final Flutter checkpoint/screenshot is not included in this package; inspect it in the repository and preserve it. Earlier LOGIN_REFERENCE.png is historical, not a mandate to revert.
