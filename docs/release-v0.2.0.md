# Stamina v0.2.0 — unified menu bar app

Stamina is the renamed and unified successor to Decaf: one menu bar app, one settings window, one shared root helper, three core modules.

## Highlights

- **Awake** — idle keep-awake (PreventUserIdleSystemSleep) and lid-closed keep-awake (root helper pmset disablesleep lease), with display sleep left to macOS. Personal defaults: launch-at-login ON, start-on-launch ON, ∞ default, allow display sleep ON, lid awake ON, low-battery stop at 20%.
- **Charging** — limit ON by default, stop at **85%**, resume at **80%**. Detects available AppleSMC charge-control family by key presence: bfF0/bfD0/bfE0 firmware-managed (this Mac's Tahoe firmware), CHTE Tahoe, or CH0B/CH0C classic. Write/readback verified, journal + fail-safe: quit/crash/helper restart restores normal charging.
- **Fans (core of macfan)** — live RPM/mode, system Auto, one manual target RPM for all fans clamped per fan to [min, max]. No temperature charts, presets or curves. Quit/crash/helper restart returns to Auto.
- **Unified shell** — popover module switcher (Awake · Charging · Fans), settings sidebar (General · Awake · Charging · Fans · About), shared HelperClient, one status item.
- **Shared helper (v2-generation protocol, wire version 3)** — one root LaunchDaemon (com.greatyingzi.stamina.helper) handles pmset disablesleep, charge SMC, fan SMC; XPC version/capability handshake; pending journals for lid/charge/fan. Wire 3 adds configureChargeBand and firmware-managed charge detection; older helpers still work for Awake but Charging/Fans ask for an update.
- **Migration** — first launch copies Awake prefs from com.greatyingzi.decaf into com.greatyingzi.stamina and removes the old decaf login agent. The helper installer boots out/removes the old decaf helper/plist/pending dir and old /Applications/Decaf.app.

## Important discovery on this Mac

On macOS 26.7.5 / Tahoe firmware, CH0B, CH0C and CHTE all return SMC keyInfo result 132 (key not found). Enumerating the 2181 SMC keys found bfF0/bfD0/bfE0 and CHIE. Stamina therefore uses the firmware-managed limit path: bfF0=02 activates, bfD0=upper (85), bfE0=lower (80), written in the required order 00 → upper → lower → 02. The earlier CH0B-only implementation would never have worked on this machine (and explained why AlDente's limit was not effective here).

## Install

~~~sh
brew tap greatyingzi/tap
brew install --cask stamina
# or download Stamina-0.2.0.zip from this release
~~~

The app is ad-hoc signed (not notarised); if Gatekeeper complains:
~~~sh
xattr -dr com.apple.quarantine /Applications/Stamina.app
~~~
Then approve the one-time helper install (Settings → General → Install helper…), or run:
~~~sh
sudo /Applications/Stamina.app/Contents/Resources/install-helper.sh
~~~

## Verification

- swift build passes; --selftest passes (Awake assertions/defaults, lid journal, charge hysteresis, charge/fan defaults with preview helper).
- SMC probe verified key presence and results on this Mac (bfF0/bfD0/bfE0; CH0B/CHTE missing).
- Live helper v2 tests will be listed here before the release is published: charging 85/80 readback, fan manual/auto readback, fail-safe on quit/crash.

## Known limitations

- Physical lid-close behavior and low-battery/timed-expiry live tests remain unverified; helper-restart live test requires root.
- AlDente must not run as a second charge controller; on this firmware its CH0B key is absent.
- Firmware-managed bfF0 mode may use battery power above the upper limit (Apple behavior); percentage can therefore fall.
- No Developer ID/notarisation, auto-update, schedules, notifications or localisation. macOS 13+.

## Links

- Repo: https://github.com/greatyingzi/stamina
- Previous release: Decaf v0.1.1
