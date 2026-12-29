# Stamina v0.2.15 — motion system + launch intro

Motion and interaction polish on top of v0.2.14. Helper wire v4 unchanged.

## Added

- **Motion tokens** (`StaminaMotion`) for press, tab, state, page, dial, toggle and entrance, all gated by `accessibilityReduceMotion` through `View.staminaAnimation(_:value:)`.
- **Tab / page continuity**: popover module tabs and settings sidebar tabs now share one selected pill via `matchedGeometryEffect`; the content page crossfades and rises 8pt with a 0.36 s spring. No layout shift.
- **Window entrance**: popover/settings content settles in from its anchor (opacity + 0.97→1 scale + 6/4pt drop, 0.42 s spring).
- **Control feedback**: chip / mode / status selection colour and press-scale animations; switch track + knob spring; dial trim and marker rotation; charge band bar marker/band; notice insert/remove transitions.
- **Launch intro** (`LaunchIntroView` in a transient `--ui-helper intro` borderless panel, top-right): S ribbon draws, wordmark and tagline settle, Awake/Charging/Fans chips arrive staggered, then fades out and exits at ~1.42 s. Nonactivating, ignores mouse, never steals focus; closes when a popover/settings opens. Replay via `stamina://intro`.
  - Reduce Motion: static final frame for 0.9 s, then exit.
- **Preview rendering**: `--render-preview` now also writes five intro keyframes at 0.10/0.36/0.60/0.96/1.30 s.

## Docs

- [Motion design + reference board + QA](motion-design.md)
- Keyframes: [docs/motion](motion/)

## Verification

- `swift build` + `--selftest`: ALL SELF-TESTS PASSED.
- Preview keyframes inspected: intro reads logo → “Stamina” → tagline → three module chips; tab pill stays rendered after moving background to matched geometry.
- Company Mac (M2 Air, macOS 15.6.1): Stamina 0.2.15 running, helper v4 running; launch intro helper appeared and auto-exited, main stayed alive; replay `stamina://intro` also exits cleanly.
- Settings sidebar switches: General → Awake → Fans, page changed each time (AX text); popover tabs Awake → Charging → Fans, content changed each time. No UI helper crashes.
- **Uncovered**: live 60 fps screen recording of the animation was not captured (remote ScreenCaptureKit TCC denied); smoothness judged from keyframes + code. Reduce Motion was not toggled live on the company Mac. The earlier “set state vs working state” report remains unexplained after a Fans-page check.

## Upgrade

Helper v4 unchanged. Replace Stamina.app and relaunch; the launch intro plays on every start and can be replayed with `stamina://intro`.

- Zip: `Stamina-0.2.15.zip` (673710 bytes)
- SHA-256: `24e362175d9315b8c421595404f55141dae23c74a08487d5f93e6413fbc76625`

## Links

- Repo: https://github.com/greatyingzi/stamina
- Previous release: v0.2.14
