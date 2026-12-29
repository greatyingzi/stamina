# Stamina motion system — “Volt & Ink in motion”

**Type**｜macOS menu bar utility + settings window  
**Main reference**｜Apple Human Interface Guidelines — Motion  
**2-second read**｜“Stamina keeps the Mac going.” The launch badge (S ribbon) resolves to the wordmark, then the three modules arrive.  
**Constraints**｜SwiftUI + AppKit only, no third-party runtime, transient `--ui-helper` UI process, fixed popover 336×456 / settings 720×560, macOS 13+, reduced-motion must stay usable.

## Reference board (what we borrow / what we leave)

| Reference | Borrow | Don't borrow |
|---|---|---|
| [Apple HIG — Motion](https://developer.apple.com/design/human-interface-guidelines/motion) | Brief, purposeful motion; motion is optional; respect Reduce Motion | Large decorative hero sweeps |
| [Apple HIG — Accessibility: Reduce Motion](https://developer.apple.com/design/human-interface-guidelines/accessibility) | Reduced-motion path keeps state readable without movement | Ignoring the environment setting |
| [Raycast](https://www.raycast.com/) | Fast 150–250 ms control feedback, compact command-palette energy | Palette branding/typography |
| [macOS Control Center](https://support.apple.com/guide/mac-help/use-control-center-mchl46d531d6/mac) | Selected-pill continuity and calm system-level restraint | Large blur/material effects |
| [Things 3](https://culturedcode.com/things/) | Soft spring with weight; a task moves as one object | Playful bounces / confetti |
| [Linear](https://linear.app/) | Crisp micro-feedback and quiet page transitions | Dark neon gradients |
| [Arc](https://arc.net/) | Spatial continuity between tabs / segments (matched geometry) | Theatrical zoom transitions |
| [SwiftUI matchedGeometryEffect](https://developer.apple.com/documentation/swiftui/view/matchedgeometryeffect(id:in:properties:anchor:issource:)) / [TimelineView](https://developer.apple.com/documentation/swiftui/timelineview) | Continuous selected-pill morph; deterministic intro timeline | Unbounded automatic animation loops |
| [SwiftUI accessibilityReduceMotion](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducemotion) | Central switch for every motion token | — |

## Three sketches

- **A — “Quiet hardware”**: only switch knobs and button press feedback. Too little; switches still snap.
- **B — “Volt ledger” (selected)**: selected pill is one shared object sliding between tabs; content crossfades and rises 8pt; panel arrives from its anchor with 0.97 scale + 6pt drop; launch intro draws the S ribbon then resolves the wordmark and three module chips.
- **C — “Cascade”**: 16pt directional slides and staggered module-cascade for every tab change. Reads as a presentation app, not a quiet menu bar utility. Rejected.

## Tokens (`StaminaMotion`)

| Token | Curve | Duration | Used for |
|---|---|---|---|
| `press` | easeOut | 0.10 s | Button press scale/opacity |
| `tab` | easeInOut | 0.22 s | Selected pill, chip, sidebar morph |
| `state` | easeInOut | 0.24 s | Hero state, notice minting, detail colour |
| `page` | spring (response 0.36, damping 0.86) | ~0.36 s | Module + settings page content exchange |
| `dial` | easeInOut | 0.32 s | Dial trim, band bar, thresholds |
| `toggle` | spring (response 0.28, damping 0.82) | ~0.28 s | StaminaSwitch knob + track |
| `enter` | spring (response 0.42, damping 0.86) | ~0.42 s | Popover/settings first frame |
| `exit` | easeIn | 0.18 s | Intro fade before close |

All are applied through `View.staminaAnimation(_:value:)`, which checks `accessibilityReduceMotion` and passes `nil` animation when set. Transitions use `.opacity` only under reduced motion.

## Interaction matrix

| Switch | Motion |
|---|---|
| Popover module tab (Awake/Charging/Fans) | Shared pill via `matchedGeometryEffect`; content `.id(module)` + opacity/offset 8pt transition, `page` spring |
| Settings sidebar page | Shared pill morph; page content same 8pt rise/fade transition |
| Popover / settings opens | `StaminaEntrance`: opacity 0→1, scale 0.97→1 from anchor edge, drop 6/4pt, `enter` spring |
| Duration chips, Fan Auto/Manual | Selected pill is one shared object via `matchedGeometryEffect` (FanModeRow, DurationChipRow); label colour crosses over via `tab`; press scale 0.96–0.97 (`press`) |
| Fan slider seek | Thumb follows the drag locally; main coalesces helper writes to at most one per 0.12 s and always applies the newest target; moving the slider in Auto enters Manual; no Set RPM button |
| Limit charging, display sleep, lid awake, launch at login | `StaminaSwitch` track colour + knob offset on `toggle` spring |
| Awake active / Charge holding | Hero gradient/shadow via `state` animation; dial trim animates via `dial` |
| Dial progress, battery ∘ markers | Trim/rotation `dial`; markers animate with thresholds |
| Fan dial glyph | `StaminaFanBlades` rotates from live RPM: ~0.5 rev/s at 1,200 rpm → 3 rev/s at 7,200 rpm; stands still at 0; Reduce Motion static |
| Charge band bar (battery marker / band) | Width/offset `dial` |
| Helper / AlDente / error notices | Insert/remove `.transition(.opacity + scale 0.96 anchor .top)`, `state` |
| Fan Auto/Manual data refresh | Snapshot poll still drives values; animations only interpolate display, never the business state |
| Launch intro | separate helper panel (see below) |

## Launch intro beat sheet (336×210, top-right, ~1.42 s)

| t (s) | Beat | Screen |
|---|---|---|
| 0.00–0.20 | Card arrives | opacity 0→1, scale 0.96→1, drop 8pt (easeOut) |
| 0.02–0.46 | S ribbon draws | `StaminaLogo.ribbonTrim` 0→1, logo scale 0.80→1.0, soft volt glow blooms |
| 0.24–0.48 | Wordmark | “Stamina” fades up 8pt |
| 0.34–0.58 | Tagline | “Keep your Mac going.” fades up 8pt |
| 0.52 / 0.60 / 0.68 | Three module chips | Awake → Charging → Fans, each 0.22 s, 80 ms apart, up 7pt + scale 0.92→1 |
| 1.20–1.38 | Exit | whole content fades, scale 0.97 |
| 1.42 | Helper exits | independent window; main process untouched |

- The helper panel is borderless/nonactivating, ignores mouse events, joins all spaces, never steals focus. It closes immediately when the user opens the popover/settings.
- Replay: `stamina://intro` (also `--command intro`).
- **Reduced Motion**: all content is shown in its final state for 0.9 s, then the helper exits; no ribbon draw, no scale/drop, no stagger.
- Keyframes rendered by `.build/debug/Stamina --render-preview`: [0.10s](motion/intro-010.png), [0.36s](motion/intro-036.png), [0.60s](motion/intro-060.png), [0.96s](motion/intro-096.png), [1.30s](motion/intro-130.png).

## QA (self review, 0–5)

| Gate | Score | Evidence / gap |
|---|---:|---|
| Reference / identity | 4 | Matched pill + ribbon draw reference Apple/Raycast/Arc; original Volt & Ink identity kept |
| 2-second read | 4 | Intro keyframes: logo → wordmark → 3 modules; 90px thumbnail still reads as Stamina |
| Craft | 4 | Continuous shapes, coherent radii (16 outer / 9 chip), no new assets |
| Colour / type / layout | 4 | Same palette and type ladder as v0.2.14; no layout shift (keyframes) |
| Light / space | 3 | Soft accent glow only; this is a compact utility, no full 3D world expected |
| Density / content | 4 | Real module names, same copy; no filler |
| Motion / interaction | 4 | Tokens, bug fixes, reduce-motion path, button feedback; live 60fps recording not captured |
| Finish / packaging | 4 | Trame-free previews; intro helper exits; main unaffected |
| Accessibility / performance | 4 | Nonactivating ignores-mouse intro; reduce-motion central switch; 1.4 s one-shot |
| Narrative | 4 | “Awake · Charging · Fans” arrives after the S ribbon, telling the product story in one beat |

**Uncovered (honest)**: live motion smoothness was not recorded via screen capture (company Mac screen capture TCC); judged from deterministic keyframes + code. Reduced Motion was verified by code path, not by toggling the system setting live. No per-pixel comparison against the reference beside.
