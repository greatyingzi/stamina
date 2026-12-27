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

## Verification (live on this Mac, macOS 26.7.5, M1 Pro)

- swift build passes; --selftest passes (Awake assertions/defaults, lid journal, charge hysteresis, charge/fan defaults).
- SMC discovery: CH0B, CH0C and CHTE all return keyInfo result 132 (not found); 2181 keys enumerated; bfF0/bfD0/bfE0 and CHIE present. Every SMC call checks its result field. Normal-user bf writes return result 255 (not privileged).
- Charging (firmware-managed): at 100% on AC, the helper wrote bfF0=02, bfD0=85 (55 00 00 00), bfE0=80 (50 00 00 00), readback succeeded, readInhibited=true, charge-limit.pending present. Charge limit off -> bfF0=00, readback 00, pending removed; on again -> bfF0=02. Changing the band while holding at 80/75 rewrote bfD0=80 (50 00 00 00), bfE0=75 (4b 00 00 00); restored 85/80. Helper restart restored the pending charge limit to allowed (bfF0=00), then the app timer/refresh re-inhibited with bfF0=02.
- Fans: manual target 3000 rpm -> helper setFanMode ok; both fans reported target=3000/forced=true, current ramped to ~3000 rpm, macfan status showed forced; fan-manual.pending present. Auto -> target=0/forced=false/current=0, pending removed, macfan status auto. A fan index-lookup bug (comparing F0 with 0) and a target readback lag were found and fixed; manual/Auto then passed.
- Lid/Awake: with the lid lease active pmset SleepDisabled=1 and lid-awake.pending present. Observed UURemote clearing SleepDisabled while the lease was held; helper now re-asserts pmset disablesleep 1 on every acquire; verified SleepDisabled=1 on subsequent refreshes/timers.
- Fail-safe: kill -9 Stamina -> helper invalidated lid/charge/fan -> SleepDisabled=0, bfF0=00, readInhibited=false, fans target=0/forced=false, all pending journals removed. Relaunch -> auto-start session -> lid lease active, charge inhibited (bfF0=02), fans Auto.
- Helper restart: launchctl kickstart -k twice. Helper logged restored pending lid/charge/fan, bfF0=00, fans auto, SleepDisabled=0. With the new in-flight-gate reset + 15s reassertion, the app regained the lid lease and charge inhibit on the next timer (second test, no manual refresh) or immediately on stamina://refresh (first test). No app restart required.
- Migration: new com.greatyingzi.stamina.login LaunchAgent; old decaf login agent removed; old Decaf.app and old helper removed; Awake prefs migrated; new helper installer removes legacy daemon/journal. AlDente was quit and its login item removed; its helper (started for a side test) was killed; stale admin prompt/SecurityAgent killed.
- Asset SHA-256: 53a5985766bfb628ff0cb7e52c092b9191facc383948e44586a3737115213b15

## Known limitations

- Physical lid-close behavior has not been exercised by physically closing the lid; pmset lid protection is live-verified through the helper lease API.
- Low-battery auto-stop and timed-expiry live tests remain unverified (covered by self-tests/code).
- AlDente must not run as a second charge controller; on this firmware its CH0B key is absent.
- Firmware-managed bfF0 mode may use battery power above the upper limit (Apple behavior); percentage can therefore fall.
- No Developer ID/notarisation, auto-update, schedules, notifications or localisation. macOS 13+.

## Links

- Repo: https://github.com/greatyingzi/stamina
- Previous release: Decaf v0.1.1
