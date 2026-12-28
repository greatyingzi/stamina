# Stamina

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-macOS%2013%2B-lightgrey.svg)](#requirements)
[![GitHub](https://img.shields.io/badge/GitHub-greatyingzi%2Fstamina-181717?logo=github&logoColor=white)](https://github.com/greatyingzi/stamina)
[![X](https://img.shields.io/badge/X-@greatYiTin-000000?logo=x&logoColor=white)](https://x.com/greatYiTin)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-support-FF5E5B?logo=ko-fi&logoColor=white)](https://ko-fi.com/yingzi62662)

**Keep your Mac going the long haul.**

Stamina is a small open-source macOS menu bar app. Formerly Decaf, it is now a unified toolbox with three core modules:

| Module | Core job |
|---|---|
| **Awake** | Keep the Mac awake (idle and lid closed) while the display can sleep and lock. |
| **Charging** | Hold the battery in a healthy band on AC: discharge to **85%** if enabled above it, stop charging at **85%**, resume below **80%**. |
| **Fans** | Read fan RPM/mode; switch between system Auto and one manual target RPM for all fans. |

Everything else is deliberately left out: each module does only its core job. No telemetry, no accounts, no network access, MIT licensed.

## Promo

https://github.com/user-attachments/assets/0e108734-f6ba-49c5-ab8b-d137ca1acfff

<p align="center"><a href="docs/promo/Stamina-promo.mp4">Download the 16 s promo MP4</a> · <a href="docs/promo/poster.png">poster</a> · <a href="docs/promo/README.md">storyboard, source and QA</a></p>

### Screenshots

<p align="center">
  <img src="https://raw.githubusercontent.com/greatyingzi/stamina/main/docs/promo/stills/00-brand.jpg" width="49%" alt="Stamina promo — brand open">
  <img src="https://raw.githubusercontent.com/greatyingzi/stamina/main/docs/promo/stills/01-awake.jpg" width="49%" alt="Stamina promo — Awake">
</p>
<p align="center">
  <img src="https://raw.githubusercontent.com/greatyingzi/stamina/main/docs/promo/stills/02-charging.jpg" width="49%" alt="Stamina promo — Charging">
  <img src="https://raw.githubusercontent.com/greatyingzi/stamina/main/docs/promo/stills/03-fans.jpg" width="49%" alt="Stamina promo — Fans">
</p>
<p align="center">
  <img src="https://raw.githubusercontent.com/greatyingzi/stamina/main/docs/promo/stills/04-settings.jpg" width="49%" alt="Stamina promo — Settings window">
  <img src="https://raw.githubusercontent.com/greatyingzi/stamina/main/docs/promo/stills/05-final.jpg" width="49%" alt="Stamina promo — landing">
</p>

<p align="center"><sub>Promo stills: brand · Awake · Charging · Fans · Settings · final. Raw SwiftUI renders (no captions): <a href="docs/app-preview-v3/popover-awake-idle.png">Awake idle</a> · <a href="docs/app-preview-v3/popover-awake-timed.png">Awake active</a> · <a href="docs/app-preview-v3/popover-awake-dark.png">Awake dark</a> · <a href="docs/app-preview-v3/popover-charging.png">Charging</a> · <a href="docs/app-preview-v3/popover-fans.png">Fans</a> · <a href="docs/app-preview-v3/settings-about.png">About</a>.</sub></p>

## What it does

### Awake (formerly Decaf)

- Keeps the Mac from idle sleep with a PreventUserIdleSystemSleep IOPMAssertion.
- Lets the display sleep by default — no display assertion is held, so display sleep, screen saver and lock screen follow macOS settings. Turn “Let the display sleep” off for classic Caffeine mode.
- **Lid closed awake** on AC and battery: the root helper holds pmset disablesleep 1 only while the Awake session is active and “Keep awake with the lid closed” is on. It never locks the screen or changes display state.
- Durations 10m / 30m / 1h / 2h / 4h / 8h / ∞; optional countdown in the menu bar.
- Start at login + start a session on launch; low-battery stop (default 20%, only on battery and not charging).
- Right-click menu and URL/CLI automation.

### Charging (core only)

- Limit charging toggle, default **ON**.
- **Stop charging at 85%**, **resume charging below 80%** (5-point hysteresis). Both adjustable as core thresholds; default 85/80. If the limit is enabled while the battery is above 85% on AC, the helper disables the adapter and **discharges down to 85%** first; all later charging stops at 85%.
- Auto-discharge uses the rarer SMC key **CH0I** (0x01 = force battery discharge, 0x00 = restore AC). If the Mac does not expose CH0I, the limit still inhibits charging and clearly reports that it cannot discharge; it does not pretend to be in the band.
- Only applies on AC power while Stamina is running. On battery the limit is inactive and charging is allowed.
- SMC charge control is detected by **key presence**, never by macOS version: newer firmware uses **bfF0/bfD0/bfE0** firmware-managed limits (upper/lower percentages, activation 0x02); Tahoe uses **CHTE** (4-byte: 0x01 disables, 0x00 enables); classic firmware uses **CH0B/CH0C** (0x02 inhibits, 0x00 allows). This Mac's Tahoe firmware exposes bfF0/bfD0/bfE0 and has no CH0B/CHTE, so Stamina uses the firmware-managed path. Every write is read back; on failure charging is restored.
- Quit / crash / helper restart → normal charging is restored (fail-safe); the helper clears CH0I and charge inhibition when its lease is gone. No calibration, health report or sailing-style extras beyond the one-way discharge-to-limit.
- Detects a running AlDente and shows a warning: only one charge controller should run. On this Tahoe firmware AlDente's CH0B key is absent and its limit was not taking effect; AlDente was quit and removed from login for the v0.2 migration.

### Fans (core of macfan)

- Live fan RPM and mode (Auto / Manual) for each fan.
- Auto (system control) and one manual target RPM for all fans, clamped per fan to [min, max], written to SMC and read back.
- Default Auto. Quit/crash/helper restart returns fans to Auto. No temperature charts, presets, curves or restore-last-speed-on-launch — those stay in macfan CLI/legacy macfan app.

### Unified shell

- One menu bar icon with a module switcher: Awake · Charging · Fans.
- One Settings window with a sidebar: General · Awake · Charging · Fans · About.
- One shared root helper (com.greatyingzi.stamina.helper; wire version 3, the v2-generation protocol extended for firmware-managed charging) handles pmset disablesleep, charging (bfF0/bfD0/bfE0 or CHTE/CH0B), and fan SMC keys.
- A single-instance guard keeps one Stamina running.
- URL scheme: stamina://start?duration=30m, stamina://stop, stamina://toggle, stamina://settings?tab=charging, stamina://charge?value=on|off, stamina://charge-stop?value=85, stamina://charge-resume?value=80, stamina://fan?value=auto|3000, stamina://module?value=fans, stamina://install-helper, stamina://refresh, stamina://quit.
- CLI: /Applications/Stamina.app/Contents/MacOS/Stamina --command charge:on (same commands become URLs).
- Diagnostics: --diagnose, --version. --selftest, --render-preview and --render-app-icon are debug-build only; the release bundle omits preview/test code.

## Defaults (v0.2.4)

| Setting | Default |
|---|---|
| Awake: Launch Stamina at login | ON |
| Awake: Start a session when Stamina launches | ON |
| Awake: Default duration | ∞ (Indefinite) |
| Awake: Show remaining time in the menu bar | ON |
| Awake: Let the display sleep | ON |
| Awake: Keep awake with the lid closed | ON |
| Awake: Stop when the battery is low | ON, 20% |
| Charging: Limit charging | ON |
| Charging: Stop charging at | 85% |
| Charging: Resume charging below | 80% |
| Fans | Auto (system control) |

## Size & footprint

- Release zip: ~551 KB. Installed app: ~1.1 MB (stripped main binary 624 KB, stripped helper 154 KB; app icon 288 KB).
- No third-party runtime dependencies, no network access, no telemetry.
- Idle CPU 0.0%; app RSS ~39-42 MB (own physical footprint ~10.8 MB; the rest is shared system frameworks) and helper ~12 MB. See [resource profile](docs/resource-profile.md) for the measured AppKit floor and idle duty cycle.

## Requirements

- macOS 13 Ventura or newer (built/tested on macOS 26.7.5, Apple silicon).
- One administrator approval for the shared helper.
- Ad-hoc signed; no Developer ID/notarisation in v0.2.4.

## Install

### Homebrew

~~~sh
brew tap greatyingzi/tap
brew install --cask stamina
~~~

### Release zip

1. Download Stamina-0.2.4.zip from the [latest release](https://github.com/greatyingzi/stamina/releases/latest).
2. Unzip Stamina.app into /Applications.
3. If Gatekeeper complains (ad-hoc signed, not notarised): xattr -dr com.apple.quarantine /Applications/Stamina.app
4. Open Stamina (menu bar only, no Dock icon).
5. Settings → General → Install helper… (one administrator password). This installs/updates the helper (wire version 3) and removes the old Decaf helper/daemon if present.
6. Turn off AlDente's / BatFi's charge limit (or quit them), Optimized Battery Charging and any macOS 26.4+ native charge limit if you use the Charging module.

### Build from source

~~~sh
git clone https://github.com/greatyingzi/stamina.git
cd stamina
./scripts/bundle.sh
cp -R dist/Stamina.app /Applications/
xattr -dr com.apple.quarantine /Applications/Stamina.app
open -a /Applications/Stamina.app
~~~

The repo requires only the Swift command-line toolchain.

### Helper without the UI

~~~sh
sudo /Applications/Stamina.app/Contents/Resources/install-helper.sh
~~~

The script removes the legacy com.greatyingzi.decaf.helper daemon and old Decaf.app if present, clears a stale SleepDisabled flag, writes /Library/LaunchDaemons/com.greatyingzi.stamina.helper.plist, and bootstraps the new helper. It prints STAMINA_HELPER_INSTALLED on success.

### Uninstall

~~~sh
# quit Stamina first
launchctl bootout gui/$(id -u)/com.greatyingzi.stamina.login 2>/dev/null || true
rm -f ~/Library/LaunchAgents/com.greatyingzi.stamina.login.plist
sudo launchctl bootout system/com.greatyingzi.stamina.helper 2>/dev/null || true
sudo rm -f /Library/LaunchDaemons/com.greatyingzi.stamina.helper.plist
sudo rm -rf "/Library/Application Support/Stamina"
rm -rf /Applications/Stamina.app
~~~

## Migrating from Decaf / macfan

- Stamina's first launch copies the Awake preference keys from the old com.greatyingzi.decaf defaults domain and removes the old com.greatyingzi.decaf.login LaunchAgent.
- The helper installer boots out and removes com.greatyingzi.decaf.helper, its plist, its pending journal, and the old /Applications/Decaf.app.
- macfan's CLI and old app remain available; Stamina's Fans module carries only the core fan RPM / Auto / manual target RPM. Temperature charts, presets, curves and localisation are not in v0.2.4.

## How it works

- **Awake/Charging/Fans modules** are compile-time modules registered in ModuleRegistry (ModuleID: awake, charging, fans); the shell (AppShell) owns one HelperClient and the three @MainActor module models. Adding a module = new model + panel/settings views + registry entry.
- **DecafHelper → StaminaHelper**: one root LaunchDaemon at /Library/LaunchDaemons/com.greatyingzi.stamina.helper.plist, Mach service com.greatyingzi.stamina.helper. The XPC protocol has a version method (wire version 3) and capabilities; older helpers (v1, or the first wire-2 build without configureChargeBand) still satisfy Awake but Charging/Fans show “Helper update needed” until updated.
- **Lid**: Awake holds an IOPM assertion for idle sleep + PreventSystemSleep (AC fallback) + pmset disablesleep via a lid lease. The helper re-runs pmset -a disablesleep 1 on every lid-lease acquire, so another process clearing SleepDisabled (observed: UURemote) cannot leave a held lease unprotected. Lid helper journal: /Library/Application Support/Stamina/lid-awake.pending.
- **Charging**: module reads battery every 30s; AC + enabled → hysteresis decision (allow below resume; inhibit at/above stop; keep state in between). It sends stop/resume to the helper (configureChargeBand). Helper activates the firmware band bfF0=02 + bfD0=upper + bfE0=lower (write order: deactivate, upper, lower, activate) on firmware-managed Macs, or writes CHTE/CH0B in older modes, and verifies readback. Journal: /Library/Application Support/Stamina/charge-limit.pending; restored on helper start / connection loss / quit.
- **Fans**: helper reads FNum, F0Ac/F0Mn/F0Mx/F0Tg/F0Md; manual = FnMd 1 + FnTg float LE target, clamped per fan; auto = FnMd 0; readback verified. The 3s fan poll runs only while the Fans popover or Fans Settings page is visible (one-shot read at launch); with no UI there is no fan timer. Journal: /Library/Application Support/Stamina/fan-manual.pending; helper start / connection loss / quit → Auto.
- **Fail-safe**: lid → allow sleep, charging → allow, fans → Auto when the app quits/crashes or the helper connection is lost. Quitting the app restores the harmless defaults.
- **Helper restart / reconnect**: helper startup restores pending lid/charge/fan journals to harmless defaults; the app's periodic Awake/Charging timers (15s / 30s) re-assert the lid lease, band and desired charge state (stamina://refresh does it immediately), while Fans stay Auto. Live-verified with launchctl kickstart -k twice, including timer-only recovery with no manual refresh.
- **SMC client**: a small Swift AppleSMC IOKit layer in StaminaHelper (ported from macfan-rs). Every read/write checks the SMC result field (not just kern_return). Charge control auto-detects: bfF0/bfD0/bfE0 firmware-managed (bfD0/bfE0 are ui32 percentages stored little-endian), CHTE 4-byte Tahoe, or CH0B/CH0C 1-byte classic. Fan keys use flt/ui8.

## Limitations (v0.2.4)

- Physical lid-close behavior has not been exercised by physically closing the lid; helper pmset control is covered by the live lease tests above.
- Low-battery auto-stop and timed expiry are covered by code/self-tests, not real power-loss/time-lapse tests yet.
- While the helper holds SleepDisabled=1, the Apple menu's Sleep is blocked; stop the Awake session to sleep.
- AlDente must not run as a second charge controller; the UI warns when it is running. On this Tahoe Mac AlDente's CH0B was missing, so it was not limiting charge, but it was quit and removed from login for v0.2.
- Firmware-managed bfF0 mode: if the battery is above the upper limit, Apple firmware may stop drawing wall power and run from the battery, so the percentage can fall (this is Apple's behavior, same as batt describes).
- Charge limit is AC-only; on battery the limit is inactive. Users on a desktop Mac (no battery) see Fan/Charging status accordingly.
- Ad-hoc signed, not notarised; no auto-update, notifications, schedules, triggers or global hotkeys.

## Design & architecture

- [UI redesign v0.3 — Volt & Ink](docs/ui-redesign/design-spec.md)
- [UI reference board](docs/ui-redesign/reference-board.md) · [final QA](docs/ui-redesign/final-qa.md)
- [R4 unified framework](docs/design-r4-unified-app.md)
- [R5 Tray module](docs/ui-redesign/tray/design.md) · [open-source research](docs/ui-redesign/tray/research.md)
- [R3 charge limit](docs/design-r3-charge-limit.md)
- [Competitor battery-control research — AlDente, BatFi, Battery.app, macOS native](docs/research-charge-control.md)
- [R1/R2 design history](docs/design-v0.1.md) and [R2 changes](docs/design-r2.md)
- [Architecture v0.1 history](docs/architecture-v0.1.md)
- [R1 visual mockup (HTML)](docs/ui-mockup.html)
- SwiftUI renders: docs/app-preview-v3/

## Development

~~~sh
swift build
.build/debug/Stamina --selftest
.build/debug/Stamina --render-preview docs/app-preview-v2
./scripts/bundle.sh          # dist/Stamina.app, version 0.2.4
~~~

- CLI self-tests replace XCTest (the CommandLineTools install here has no XCTest module).
- SMC probe: .build/debug/StaminaHelper --smc-probe (read-only; charges/fans).
- The old macfan Rust code in ~/work/macfan-rs remains a reference/parity oracle for fan key tables and semantics.

## Links

- **Repository:** [github.com/greatyingzi/stamina](https://github.com/greatyingzi/stamina)
- **X / Twitter:** [@greatYiTin](https://x.com/greatYiTin)
- **Donate:** [Ko-fi · yingzi62662](https://ko-fi.com/yingzi62662)

## License

MIT. See [LICENSE](LICENSE).
