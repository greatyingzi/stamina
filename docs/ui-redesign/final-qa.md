# Stamina UI redesign — final QA

**Artifact:** Stamina v0.2.1 (Volt & Ink redesign), 2026-12-27
**References:** [reference-board.md](reference-board.md) · [design-spec.md](design-spec.md) · [direction-board.png](direction-board.png) · [contact-sheet.png](contact-sheet.png) · final renders in ../app-preview-v3/

## What the user asked for

1. The old UI read as **Caffeine**: coffee cup, caramel/cream palette, roasted-warm cards. Redesign the whole UI.
2. When switching tabs, card/view margins kept moving. Make the shell stable.

## Root causes found (Art Director pass)

- **Brand:** the cup glyph, caramel gradient and cream background were Caffeine-derived; the app kept a coffee-shop identity instead of Stamina's.
- **Layout instability, popover:** each module panel had its own outer spacing (14 vs 11 vs 11), row padding, and footer was placed after the content instead of being anchored. Switching Awake / Charging / Fans moved the footer and changed the visible bottom margin. NSStatusBar popover size was also still hard-coded to the old 336×440.
- **Layout instability, settings:** every page used SwiftUI Form (grouped). Form supplies its own internal insets/paddings, so card edges and header-to-content distance differed by page. About was a separate centered layout, General a Form; all different.
- **Contrast:** old secondary/muted and accent-strong tokens were below WCAG AA on light surfaces (measured 4.15 / 2.83 / 2.49:1).
- **Preview artifacts:** settings previews rendered blank under ImageRenderer because SwiftUI Form/ScrollView do not draw in ImageRenderer; Link rendered as a yellow placeholder in preview and was replaced with an NSWorkspace button.

## Fixes

- New design system: **Volt & Ink** — cool mist canvas, white surfaces, forest-ink hero cards, one volt-lime accent; custom S-ribbon mark replaces the coffee cup in header, Settings, About, app icon and menu bar template icon. New AppIcon.icns.
- Popover: fixed 336×456; outer inset 16; header 38 (fixed), rail 34 (fixed, equal-width tabs), content lane top-aligned with one shared 12pt rhythm, footer anchored at the bottom. Bottom trailing slack can differ by a few points because page content differs, but header, rail, content top and footer y are now identical across modules. NSStatusBar popover.contentSize now reads the same tokens.
- Module panels share StaminaCard/StaminaRow/StaminaHero, same radii/padding; dials for session countdown, battery percent/markers and per-fan RPM; consistent hero, toggle row, notice, stepper and chip components.
- Settings: custom SettingsView (fixed 188 sidebar + divider + page) and SettingsPageLayout (28/24/20 insets, fixed page header, 16 gap, content ScrollView only). No Form anywhere. All five pages have identical header x/y and card left edge; switching only changes the right-side content. ScrollView is real in the app; ImageRenderer cannot draw ScrollView, so QA pages were rendered at 920 height with scroll disabled (About at 560) after confirming the app compiles with the scroll path.
- Contrast tokens updated and measured:
  - light secondary #4F6258: 6.0:1 on canvas, 6.5:1 on white
  - light muted #596B61: 5.23:1 on canvas, 5.67:1 on white
  - accentStrong #337C28: 4.8:1 on white
  - ink on volt accent: 13.53:1
  - white on hero #174B37: 10.01:1
  - dark muted #83968C: 5.43:1 on dark surface; dark secondary #A6B8AD: 7.48:1
  - warning #9A5A1C: 5.02:1 on canvas
- ChargeBandBar zooms its scale around the configured band (80/85 shows 70–100) so the 5-point band is readable; About GitHub is a real NSWorkspace button; selected module/sidebar tabs get a subtle volt border for dark mode.
- Footer/status copy and Settings "footprint" updated to the real new size: 1.9 MB zip · 3.1 MB app · 216 KB helper.

## 10-point quality gate (UI + general)

| # | Item | Score | Evidence |
|---|---|---:|---|
| 1 | Reference & identity | 4 | contact sheet: ink field + one accent from Raycast, dials from Stats, airy light from Things; custom S mark; no Caffeine cues |
| 2 | 2-second readability & hierarchy | 4 | one dark hero per module; Awake = state + Stop, Charging = battery dial + holding state, Fans = two RPM dials; 66×90 thumbnail still shows the hero block |
| 3 | Craft / component design | 4 | custom S ribbon, dials, band bar, chips, switches, steppers; one radius/spacing system; no stock card look |
| 4 | Color / type / layout | 4 | token table in spec; ratios above; SF Pro + Rounded + monospaced digits; equal tab rail and card grid |
| 5 | Light / depth / material | 4 | one ink gradient hero with soft shadow; one radial canvas glow; border-only secondary cards; dark mode rendered (awake-dark) |
| 6 | Density / content / scale | 4 | real battery %, real fan RPM range, helper status, disabled/error/warning states; no lorem or fake cards |
| 7 | Motion / interaction / states | 4 | 150ms switch/tab transitions, no animated height; state labels, disabled controls, helper-install and error notices |
| 8 | Completion / packaging | 4 | app icon, previews, reference board, direction board, QA; Link placeholder gone; footers and margins aligned |
| 9 | Accessibility / performance | 4 | contrast evidence above; state is text+icon, not color-only; idle CPU ~0% and 1.9 MB zip; keyboard focus/hover not fully exercised live |
| 10 | Narrative / presentation | 4 | "Stamina / Keep your Mac going" and "calm / kinetic / precise" carried through; footprint shown honestly |

**Average: 4.0 / 5.0; no item ≤2.** Verdict: production candidate for v0.2.1. Not a 5/5: the remaining gaps below.

## 50:50 / thumb / process checks

- 50:50 contact sheet: [contact-sheet.png](contact-sheet.png). New screens use the same meter/ink/single-accent language as Stats/Raycast, but keep a compact utility density (unlike Stats) and a light calm field (like Things) without oversized emptiness.
- 90px thumbnail: 66×90 renders still show the dark hero block and the selected rail; body text is expected to disappear at that size, the module state and primary action stay identifiable.
- Three directions: [direction-board.png](direction-board.png) — A Volt & Ink chosen; B Mist & Cobalt rejected as generic dashboard; C Solar Graphite rejected as too close to warm widget/Caffeine territory.
- Four critique rounds are recorded in this document and the spec; the biggest wins were (1) removing Form from Settings, (2) anchoring the popover footer and using one content lane, (3) replacing cup/caramel with S/ink/volt, (4) fixing token contrast.

## Known gaps (≤3)

1. **Actual window click-through not screenshotted this round** — the Mac screen was locked during final QA (CGSSessionScreenIsLocked=Yes). Presentation was verified by identical-size ImageRenderer renders and by compiling/installing the ScrollView app; a live screenshot after unlocking is still desirable.
2. **Settings viewport:** full-page QA renders are 720×920 with scroll disabled; the real 720×560 window scrolls. The scroll container is SwiftUI's normal ScrollView, but a visual check inside the actual window is pending.
3. **Motion/focus:** switch/tab transitions exist, but keyboard focus rings and live hover states were not exercised in this static pass. No hover-only information is required by the layout.

Feature logic was not changed in this UI pass; the v0.2.0 live charge/fan/lid/fail-safe/helper-restart evidence remains in [../architecture-v0.2.md](../architecture-v0.2.md).

---

## Addendum — v0.2.2 resource trim

UI design unchanged; app icon flattened to a two-tone mark, preview/self-test code compiled debug-only, release binaries stripped, popover/settings trees created lazily and released on close. Result: zip 1.9 MB → 545 KB, app 3.1 MB → 1.1 MB, main binary 623 KB, helper 154 KB, icon 288 KB; idle app RSS measured 39.8 MB (own physical footprint 10.8 MB), helper 12.1 MB. Details: [../release-v0.2.2.md](../release-v0.2.2.md).

