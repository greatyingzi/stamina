# Stamina v0.2.3 — quieter idle

A small background-duty-cycle release. The UI and module behavior are unchanged.

## What changed

- **Fans poll only when its UI is visible**: the 3s read timer now runs only while the Fans popover or the Fans Settings page is open (sources: popover / settings). One read remains at launch; with no UI there is no fan timer.
- **Charging poll 15s → 30s**: battery changes slowly; opening the popover/settings or changing a threshold still evaluates immediately.
- **Awake unchanged**: indefinite sessions tick every 15s; timed sessions use a 1s countdown timer while running. The 15s tick still reasserts the lid lease and checks the low-battery guard.
- **Helper stays passive**: no timer; only XPC on demand (startup journal restore + app calls).
- Popover and Settings trees remain lazy and are released on close (v0.2.2).
- Docs: new docs/resource-profile.md records the measured AppKit/SwiftUI floors, idle duty cycle and the "is 5 MB reasonable?" analysis.

## Verification

- swift build debug passes; --selftest passes.
- Release codesign verifies after strip; installed Stamina 0.2.3 runs with helper wire 3.
- Idle after 25 s: app RSS 39.5 MB, own physical footprint 10.6 MB; helper RSS 12.0 MB; idle CPU 0.0%. Charge is holding (bfF0=02, bfD0=85, bfE0=80); SleepDisabled=1.
- Background wakeups: Fans 20/min → 0/min when no UI; Charging 4/min → 2/min. Awake indefinite 4/min unchanged.
- Sizes: zip 548 KB, installed app 1.1 MB, stripped main binary 624 KB, stripped helper 154 KB, app icon 288 KB.
- Asset SHA-256: efde6d6e42ec1b48bc3fa6d8472186d17f9a0b431ca204de6b2ef0032570febd

## Install

~~~sh
brew update
brew upgrade --cask stamina
~~~

Ad-hoc signed, not notarised; first-launch quarantine workaround if needed:
~~~sh
xattr -dr com.apple.quarantine /Applications/Stamina.app
~~~

## Limits

- Actual click-through memory measurements of popover/settings open→close still were not captured because the screen was locked; idle numbers above were measured with UI closed.
- Feature limitations from v0.2.1/v0.2.2 still apply.
- 5 MB is below the AppKit NSStatusItem floor (~9.3 MB own footprint in a bare 20-line Objective-C probe); helper is already 3.5 MB own footprint. Further meaningful app-memory reduction requires dropping the resident AppKit menu-bar process or a C helper rewrite.

## Links

- Repo: https://github.com/greatyingzi/stamina
- Resource profile: docs/resource-profile.md
- Previous release: v0.2.2

## Promo

- 16 s 1920×1080 UI-first promo: Stamina-promo.mp4 (attached to this release; 30 fps, H.264/AAC, −14.7 LUFS) and poster.png.
- Source, stills, storyboard, 3-direction board and the 10-item QA gate: docs/promo/.
- The cut is an ordinary app-launch style piece: real UI screenshots on a light canvas, slow push-ins, card tilts/slides and page flips; clean C–G–Am–F pop score. Not a click recording.
