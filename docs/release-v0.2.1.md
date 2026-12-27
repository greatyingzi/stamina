# Stamina v0.2.1 — Volt & Ink UI redesign

A design-only follow-up to v0.2.0. The three core modules, helper and SMC behavior are unchanged; every screen has been redesigned around a new visual system and a stable shell.

## What changed

- **No more Caffeine:** coffee cup, caramel/cream palette and warm-brown cards are gone. New **Volt & Ink** system: cool mist canvas, ink hero cards, one volt-lime accent, custom **S-ribbon** mark used in the popover, Settings, About, app icon and menu-bar template icon.
- **Stable tabs:** popover is now 336×456 with fixed header (38), fixed equal-width module rail (34), one top-aligned content lane and a bottom-anchored footer. NSStatusBar contentSize uses the same tokens. Switching Awake / Charging / Fans no longer moves the header, rail, card edges or footer.
- **Stable Settings:** replaced every Form page with a custom fixed sidebar (188) + SettingsPageLayout (28/24/20 insets, fixed header, 16 gap, scroll only in the content region). All five pages share exactly the same outer geometry.
- **New instrument language:** radial dials for session countdown, battery percent (with stop/resume markers) and per-fan RPM; zoomed charge-band bar (80/85 band shown on a 70–100 scale); uniform toggle rows, notices, steppers and chips.
- **Contrast and accessibility:** new token values pass WCAG AA for body text; selected tabs get a subtle accent border for dark mode; state is always text+icon, not color alone.
- **New app icon and menu-bar mark**, updated previews and design docs.
- **Footprint:** 1.9 MB zip · 3.1 MB installed app · 1.5 MB main binary · 216 KB helper · 1.4 MB icon bundle. No third-party runtime dependencies, no network, no telemetry; idle CPU still ~0%. The icon upgrade accounts for the zip growth from 1.4 to 1.9 MB.

## Verification

- swift build passes; --selftest passes; release bundle codesign verifies; installed Stamina 0.2.1 runs with helper wire 3.
- 10 UI renders: 5 popover states incl. dark mode, 5 full-page settings views in ../app-preview-v3/.
- Reference board, 3-direction sketch board, 50:50 contact sheet, and 10-point quality gate: all in docs/ui-redesign/. Average 4.0/5.0, no item ≤2, verdict “production candidate”; gaps listed in final-qa.md.
- Contrast measured: light secondary 6.0:1 on canvas, muted 5.23:1, accentStrong 4.8:1 on white, ink on volt 13.5:1, white on hero 10.0:1, dark muted 5.43:1 on dark surface.
- Margin stability: all module renders are the same 672×912 frame; header/rail/content top/footer are anchored by shared layout tokens; all Settings pages use the same page header and outer insets (the only variable region is the right-hand scroll content).
- Feature behavior unchanged from v0.2.0: live firmware charge 85/80 (bfF0=02 / bfD0=85 / bfE0=80), charge off/on, band change, fan manual/auto, kill -9 fail-safe, helper restart recovery, lid pmset lease, all previously verified.
- Asset SHA-256: 5bd5670f336034ba793db8b5059f754560ee3e95a061174df0bd1ce061527121

## Install / upgrade

~~~sh
brew update
brew upgrade --cask stamina   # if already installed from the tap
# or: brew install --cask greatyingzi/tap/stamina
~~~

The app is ad-hoc signed, not notarised. If Gatekeeper blocks the first launch:
~~~sh
xattr -dr com.apple.quarantine /Applications/Stamina.app
~~~

## Known limitations

- Actual window click-through screenshots were not captured during final QA because the screen was locked; design was verified by same-size renders and an installed running app. The settings ScrollView itself is the normal SwiftUI scroll path; full-page QA renders show its content with scrolling disabled.
- Fan dial arcs are intentionally subtle at idle RPM; the numeric RPM is the primary reading.
- Keyboard focus rings and live hover states were not fully exercised in this static pass.
- Feature limitations from v0.2.0 still apply: physical lid-close, low-battery auto-stop and timed-expiry live tests remain unverified; AlDente must not run as a second charge controller; firmware-managed mode can drain above the upper limit; ad-hoc signing/no auto-update.

## Links

- Repo: https://github.com/greatyingzi/stamina
- UI design: ../docs/ui-redesign/design-spec.md · reference board · final QA
- Previous release: v0.2.0
