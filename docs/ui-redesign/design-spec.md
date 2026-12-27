# Stamina UI redesign — art direction & spec

## 1. Intent & audience

**Who:** Mac users who keep a Mac awake, plugged in, or busy for long stretches (agents, builds, long downloads, remote sessions).
**What they must understand in 2 seconds:** which of the three modules is selected, its current state at a glance, and the one primary action (Start/Stop, limit on/off, Auto/Manual).
**Main task per screen:** one active module state + one primary control. Everything else is supporting.
**Style words:** **calm / kinetic / precise** (沉静 · 有劲 · 精确).
**Non-goals:** no coffee/café imagery, no brown/caramel/cream palette, no cup glyphs, no dashboard of equal-weight cards, no purple gradients, no extra modules.

## 2. Chosen direction (A — Volt & Ink)

Three directions were sketched side by side in [direction-board.png](direction-board.png):

| Direction | Palette | Verdict |
|---|---|---|
| **A — Volt & Ink** | cool mist base, forest-ink focal card, one **volt-lime** accent | **chosen** — distinct from Caffeine, calm but alive, high contrast, works light/dark; one accent can carry dial/switch/selected controls |
| B — Mist & Cobalt | porcelain/navy/cobalt | safe and native but reads like a default dashboard; no Stamina identity |
| C — Solar Graphite | graphite/ember coral | energetic but warm and close to widget-app territory; risks looking like Caffeine's cousin |

**Main references:** Stats popups (dial/telemetry), Raycast press (ink + single accent), Things (light airy surfaces, clear type). See [reference-board.md](reference-board.md).

## 3. Design tokens

### Color (60 / 30 / 10)
| Role | Light | Dark |
|---|---|---|
| canvas / popover base | #F4F6F4 (cool mist) | #0D1210 |
| surface / card | #FFFFFF | #161E1A |
| raised surface / recessed rail | #EEF2EE | #1B2420 |
| border | #E2E9E3 | #26342C |
| primary text | #111A16 | #EEF4EF |
| secondary / muted text | #4F6258 / #596B61 | #A6B8AD / #83968C |
| ink (focal, tab-on, mark) | #0E1A15 | #07110D |
| ink hero gradient | #174B37 → #071713 | #123F30 → #071713 |
| accent (volt) | #B7F26B | #B7F26B |
| accent strong (small marks/rings on light) | #337C28 | #9EE35C |
| warning | #9A5A1C | #F3A64B |
| error | #B44A36 | #FF7A66 |

- Accent fills always use **ink text**; accent on dark uses ink/white as appropriate. Body text ≥4.5:1; verified values in final-qa.md (e.g. light secondary 6.0:1 on canvas, light muted 5.23:1, accentStrong 4.8:1 on white, ink on volt 13.5:1, white on hero 10.0:1).
- Color never alone: state also has text/icon (running/off/warning).
- Background: flat dynamic canvas + one soft radial accent glow at top-left (≤20% alpha); no full-screen gradient.

### Type ladder
| Role | Font |
|---|---|
| brand / page hero | SF Pro Rounded, 20–21 pt, bold |
| hero metric / percent | SF Pro Rounded / semibold, 17–22 pt, tabular digits |
| section title / row title | SF Pro Text semibold 13–13.5 |
| body / detail | SF Pro Text 11.5–12.5 |
| section label / kicker | uppercase 10–10.5 semibold, tracking ~0.9 |
| metadata / footer | 10–11 regular |
| numeric (RPM, %, timers) | monospaced-digit semibold; right-aligned where tabular |

### Spacing, radius, elevation
- 4 / 8 / 12 / 16 / 24 / 32 grid.
- Popover outer inset: **16**; header 38 high; rail 34 high; gaps 10/12; module content top-aligned in a fixed lane; footer anchored at bottom with a Spacer.
- Settings window: **720×560**; sidebar **188**; page inset **28** horizontal, **24** top, **20** bottom; page header fixed height; all pages use the same SettingsPageLayout; no Form.
- Radii: cards 16, rows 12–13, chips/tabs 9, buttons 12/pill, dials full circle.
- Shadows: only the dark hero card gets a soft shadow (ink 18%, blur 22, y 8); other cards border-only. No stacked shadows.

### Brand mark
- Replace coffee cup with a custom **S ribbon** drawn as one thick rounded stroke in volt on an ink-gradient rounded square; optional subtle open ring behind it. Used in header, Settings, About, app icon.
- Module icons: Awake = sun (awake), Charging = battery, Fans = fan. No cup anywhere in app chrome (legacy menu-bar template icon may be replaced by the S mark; brand recognition over coffee).

## 4. Screen architecture

### Popover — fixed 336×456
1. **Header (38):** ink S mark 36, “Stamina” brand, one-line tagline, gear ghost button. No tagline wrap.
2. **Module rail (34):** three equal-width tabs (Awake / Charging / Fans). Selected = ink pill with white label + volt icon; unselected = surface pill, muted label. Fixed width and padding so switching never reflows the rail.
3. **Content lane:** one ModulePanel with VStack(spacing: 12) and same card paddings; top-aligned; all three panels use the same lane. Fixed area so footer does not move.
4. **Footer (anchored):** helper status dot + “Helper v3 · running” + “Quit” ghost text; always at the bottom.

**Awake panel:** dark hero card when active — dial with sun icon + progress ring, “Mac is awake”, countdown, Stop pill; idle = neutral surface hero with moon + Start. Duration label + hint, 7 equal chips (selected volt fill, ink text). Two uniform switch rows: display sleep, lid awake. Footer unchanged.
**Charging panel:** hero card — battery dial (percent arc + stop/resume markers) + big percent + status title/detail. Limit toggle row. “Charge window” card with BandBar (resume→stop band highlighted) and two compact steppers (Stop at 85, Resume at 80). Warning cards (amber) for AlDente/helper update; error detail below. Same top alignment, no extra outer margins.
**Fans panel:** two equal fan tiles (ink dial, volt arc = current/max, RPM readout + Auto/Manual + min–max range). Mode row: Auto / Manual pill buttons. Target card: label + “3,000 rpm” value, custom StaminaSlider, range text, Set RPM primary pill. Helper/error below. Footer unchanged.

### Settings — 720×560, sidebar 188 + divider + page
- Sidebar: brand 22–26 + “Stamina”, 5 items (General, Awake, Charging, Fans, About), selected ink pill/volt icon, bottom helper + version status. Same at every tab.
- Page inset constant; SettingsPageLayout = fixed header (kicker, title 21, subtitle 12) + scroll content with 16 gap; cards 16 radius, 14 padding, surface/border. No Form/native inset differences.
- Pages: General (login, helper card, version), Awake (startup + duration chips, display/lid, battery, good-to-know), Charging (limit, charge window + band bar, status card, helper), Fans (telemetry dials, mode, target, helper), About (brand mark 88, version, tagline, links, footprint line, quit).
- Page switching changes only the right content; header x/y, card x/y and sidebar/status positions are identical.

## 5. Interaction & motion
- Switch: 150 ms ease; selected tab: 160 ms; no animated content height.
- Hover/pressed: subtle surface shift; no bounce; buttons visibly pressed.
- Timer updates only text/dial arc; no layout changes.
- stamina://refresh and timer reassertion unchanged; helper status dot is volt = running, amber = update needed, neutral = not installed.
- No auto-rotate, no motion-only state; reduce-motion friendly (animations are small, nonessential).

## 6. QA plan / gates
- R: reference board + this spec complete; reviewed images.
- S: three directions in direction-board.png, A chosen; rejected B/C reasons recorded.
- H: hero cards/dials/screens rendered at 2×; 50/50 against Stats/Raycast/Things references.
- W: all popover tabs + all five settings pages + idle/active/holding/error/helper-update states; code review of spacing tokens.
- Q: build + selftest + real app smoke; 90px/grayscale check; long-text/edge checks; contrast/accessibility; fix all spacing jumps.
- Record final 0–5 scores and remaining ≤3 gaps in final-qa.md after implementation.
